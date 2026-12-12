import base64
import glob
import json
import os
import sqlite3
import time

import httpx
import pytest
from fastapi.testclient import TestClient

import main
import qrhex
import store as store_mod
from komoot import KomootClient, KomootError, parse_ts

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
GPXS = sorted(glob.glob(os.path.join(ROOT, "tools", "testdata", "*.gpx")))
SYN = os.path.join(ROOT, "tools", "testdata", "synthetic_40km.gpx")
KOMOOT06 = SYN
AUTH = {"Authorization": "Bearer secret"}
ORIGIN = {"Origin": "https://testserver"}


@pytest.fixture(autouse=True)
def env(monkeypatch, tmp_path):
    monkeypatch.setenv("API_TOKEN", "secret")
    monkeypatch.setenv("DATA_DIR", str(tmp_path / "data"))
    monkeypatch.delenv("RAILWAY_ENVIRONMENT", raising=False)
    monkeypatch.delenv("CLIENT_IP_HEADER", raising=False)
    monkeypatch.delenv("PUBLIC_URL", raising=False)
    main.app.state.service = None
    main.app.state.store = None
    main.app.state.limiter = None


def gpx(path=SYN):
    with open(path, "rb") as f:
        return f.read()


def client():
    return TestClient(main.app, base_url="https://testserver")


def new_device(c=None):
    r = (c or client()).post("/v1/devices")
    assert r.status_code == 200
    return r.json()


def pair(code, c=None):
    """A browser (own cookie jar) paired with `code`."""
    c = c or client()
    r = c.post("/pair", data={"code": code}, headers=ORIGIN, follow_redirects=False)
    return c, r


def paired_browser():
    d = new_device()
    c, r = pair(d["code"])
    assert r.status_code == 303
    return d, c


def upload(c, data=None, name="Test ride"):
    return c.post("/routes", params={"name": name}, content=gpx() if data is None else data, headers=ORIGIN)


def dev_routes(d, c=None):
    return (c or client()).get("/v1/routes", headers={"Authorization": "Bearer " + d["token"]})


# ---- basics
def test_health_no_auth():
    r = client().get("/health")
    assert r.status_code == 200 and r.text == "ok"


@pytest.mark.parametrize("hdr", [{}, {"Authorization": "Bearer nope"}, {"Authorization": "secret"}, {"Authorization": "Bearer "}])
def test_routes_auth_required(hdr):
    assert client().get("/v1/routes", headers=hdr).status_code == 401


def test_old_gpx_endpoint_removed():
    assert client().post("/v1/gpx", content=gpx(), headers=AUTH).status_code in (404, 405)


@pytest.mark.parametrize("path", GPXS)
def test_all_gpx_files_upload(path):
    d, c = paired_browser()
    assert upload(c, gpx(path)).status_code == 201
    j = dev_routes(d).json()
    assert j["routes"][0]["p"].startswith("v1;") and j["routes"][0]["t"].startswith("t1;")


def test_size_cap_drops_oldest():
    base = main.make_route("a", "a", __import__("io").BytesIO(gpx()), 0)
    rs = [dict(base, id=str(i), changed=1000 + i) for i in range(20)]
    kept = main.fit_routes(rs, 20)
    assert 0 < len(kept) < 20
    assert len(main.dumps({"v": 1, "routes": kept}).encode()) <= main.MAX_RESPONSE
    assert [r["id"] for r in kept] == [str(19 - i) for i in range(len(kept))]  # newest kept
    assert len(main.fit_routes(rs, 3)) == 3


# ---- devices, codes, pairing
def test_device_creation_and_code_format():
    d = new_device()
    assert d["v"] == 1 and len(d["token"]) >= 32 and len(d["code"]) == 6
    assert set(d["code"]) <= set(store_mod.CODE_ALPHABET)
    assert not set("01OIL") & set(store_mod.CODE_ALPHABET)
    r = dev_routes(d)
    assert r.status_code == 200 and r.json() == {"v": 1, "routes": [], "code": d["code"], "paired": False}  # stable code, no PUBLIC_URL -> no qr/site
    assert dev_routes(d).json()["code"] == d["code"]


def test_only_hashes_are_stored(tmp_path):
    d, c = paired_browser()
    raw = open(str(tmp_path / "data" / "app.db"), "rb").read()
    wal = tmp_path / "data" / "app.db-wal"
    raw += wal.read_bytes() if wal.exists() else b""
    assert d["token"].encode() not in raw and c.cookies.get("eu_session").encode() not in raw


def test_code_is_single_use_and_replaced():
    d = new_device()
    c1, r1 = pair(d["code"])
    assert r1.status_code == 303
    c2, r2 = pair(d["code"])
    assert r2.status_code == 400 and "not valid" in r2.text
    new = dev_routes(d).json()["code"]
    assert new != d["code"] and len(new) == 6          # used -> a new one
    assert pair(new)[1].status_code == 303


def test_code_expires(monkeypatch):
    d = new_device()
    st = main.get_store()
    now = [time.time()]
    st.clock = lambda: now[0]
    now[0] += store_mod.CODE_TTL + 5
    assert pair(d["code"])[1].status_code == 400
    assert dev_routes(d).json()["code"] != d["code"]   # expired -> a new one


def test_pair_bad_input_and_lowercase():
    d = new_device()
    for bad in ["", "ABC", "0O1IL!", "ZZZZZZ", "A" * 5000]:
        assert pair(bad)[1].status_code in (400, 413)
    c, r = pair(d["code"].lower())
    assert r.status_code == 303


def test_session_cookie_flags():
    d = new_device()
    r = pair(d["code"])[1]
    ck = r.headers["set-cookie"].lower()
    assert "httponly" in ck and "samesite=strict" in ck and "max-age=2592000" in ck
    r = TestClient(main.app, base_url="https://example.org").post(
        "/pair", data={"code": new_device()["code"]}, headers={"Origin": "https://example.org"}, follow_redirects=False)
    assert "secure" in r.headers["set-cookie"].lower()


def test_unknown_device_token_401():
    assert client().get("/v1/routes", headers={"Authorization": "Bearer " + "x" * 32}).status_code == 401


# ---- isolation
def test_isolation_between_devices_and_owner(monkeypatch):
    monkeypatch.setattr(main, "build_service", lambda: main.RouteService(client_for(FakeKomoot())))
    d1, c1 = paired_browser()
    d2, c2 = paired_browser()
    assert upload(c1, name="Secret home loop").status_code == 201
    names = [r["name"] for r in dev_routes(d1).json()["routes"]]
    assert names == ["Secret home loop"]
    assert dev_routes(d2).json()["routes"] == []
    assert "Secret home loop" not in c2.get("/").text and "Secret home loop" in c1.get("/").text
    owner = client().get("/v1/routes", headers=AUTH).json()
    assert "code" not in owner and [r["name"] for r in owner["routes"]][0].startswith("Tour")
    assert "Secret home loop" not in json.dumps(owner)
    # a device token never reaches the Komoot routes
    assert all(r["name"] != "Tour 222" for r in dev_routes(d1).json()["routes"])
    # a route id of device 1 cannot be deleted from device 2's session
    rid = dev_routes(d1).json()["routes"][0]["id"]
    assert c2.post("/routes/%s/delete" % rid, headers=ORIGIN, follow_redirects=False).status_code == 303
    assert len(dev_routes(d1).json()["routes"]) == 1
    # without the owner token env nothing is served as owner
    monkeypatch.delenv("API_TOKEN")
    assert client().get("/v1/routes", headers=AUTH).status_code == 401
    assert client().get("/v1/routes", headers={"Authorization": "Bearer "}).status_code == 401


def test_owner_token_has_no_web_session():
    assert client().post("/routes", content=gpx(), headers=dict(ORIGIN, **AUTH)).status_code == 401
    assert client().post("/routes", content=gpx(), headers=dict(ORIGIN, Cookie="eu_session=secret")).status_code == 401


def test_delete_route_and_delete_everything():
    d, c = paired_browser()
    upload(c, name="a")
    upload(c, name="b")
    rid = dev_routes(d).json()["routes"][0]["id"]
    assert c.post("/routes/%s/delete" % rid, headers=ORIGIN, follow_redirects=False).status_code == 303
    assert len(dev_routes(d).json()["routes"]) == 1
    assert c.post("/delete-all", headers=ORIGIN, follow_redirects=False).status_code == 303
    j = dev_routes(d).json()
    assert j["routes"] == [] and j["code"] != d["code"]    # device still works, fresh code
    assert c.post("/routes", content=gpx(), headers=ORIGIN).status_code == 401   # sessions gone
    con = sqlite3.connect(str(os.path.join(os.environ["DATA_DIR"], "app.db")))
    assert con.execute("select count(*) from routes").fetchone()[0] == 0
    assert con.execute("select count(*) from sessions").fetchone()[0] == 0


# ---- web security
def test_origin_required_for_changes():
    d, c = paired_browser()
    assert c.post("/routes", content=gpx()).status_code == 403
    assert c.post("/routes", content=gpx(), headers={"Origin": "https://evil.example"}).status_code == 403
    assert c.post("/delete-all").status_code == 403
    assert c.post("/pair", data={"code": d["code"]}).status_code == 403
    assert len(c.get("/").text) > 0


def test_upload_needs_session():
    assert client().post("/routes", content=gpx(), headers=ORIGIN).status_code == 401


def test_headers_and_escaping():
    d, c = paired_browser()
    evil = '<script>alert(1)</script>"><img src=x onerror=alert(2)>'
    assert upload(c, name=evil).status_code == 201
    r = c.get("/")
    assert "<script>alert(1)" not in r.text and "&lt;script&gt;alert(1)" in r.text and "<img src=x" not in r.text
    assert r.headers["cache-control"] == "no-store"
    csp = r.headers["content-security-policy"]
    assert "default-src 'none'" in csp and "unsafe-inline" not in csp and "http" not in csp
    assert "Edge" in r.text and "Unfucked" in r.text and "<title>Edge Unfucked</title>" in r.text
    assert "https://" not in r.text.replace("https://www.w3.org", "")
    p = client().get("/privacy")
    assert p.status_code == 200 and p.headers["cache-control"] == "no-store"
    j = client().get("/v1/routes", headers=AUTH)
    assert j.headers["cache-control"] == "no-store"


def test_name_cleaning():
    assert main.clean_name("  a\x00b\n\tc  ") == "ab c"
    assert main.clean_name("x" * 200) == "x" * 60
    assert main.clean_name("") == "Route" and main.clean_name("\x07") == "Route"


def test_pages_states_and_upload_message():
    c = client()
    assert "Pairing code" in c.get("/").text
    d, c = paired_browser()
    t = c.get("/?connected=1").text
    assert "Connected" in t and "Choose GPX file" in t and "Delete everything" in t
    t = c.get("/?uploaded=1").text
    assert "within 15 minutes" in t and "Keep your phone nearby" in t and "Komoot" not in t and "disabled" not in t
    bad = TestClient(main.app)
    bad.cookies.set("eu_session", "garbage")
    assert "Pairing code" in bad.get("/").text


# ---- GPX handling
def test_bad_gpx_and_empty():
    d, c = paired_browser()
    assert upload(c, b"<gpx>").status_code == 422
    assert upload(c, b"not xml at all").status_code == 422
    assert c.post("/routes", content=b"", headers=ORIGIN).status_code == 400
    nan = b'<gpx><trk><trkseg><trkpt lat="nan" lon="1"><ele>1</ele></trkpt><trkpt lat="1" lon="1"><ele>2</ele></trkpt></trkseg></trk></gpx>'
    assert upload(c, nan).status_code == 422
    assert dev_routes(d).json()["routes"] == []


def test_entity_bomb_rejected():
    bomb = (b'<?xml version="1.0"?><!DOCTYPE lolz [<!ENTITY a "aaaaaaaaaa"><!ENTITY b "&a;&a;&a;&a;&a;&a;&a;&a;&a;&a;">'
            b'<!ENTITY c "&b;&b;&b;&b;&b;&b;&b;&b;&b;&b;">]><gpx><trk><trkseg><trkpt lat="1" lon="1"><ele>&c;</ele></trkpt>'
            b'</trkseg></trk></gpx>')
    d, c = paired_browser()
    t0 = time.time()
    assert upload(c, bomb).status_code == 422
    assert time.time() - t0 < 2
    xxe = b'<?xml version="1.0"?><!DOCTYPE x [<!ENTITY e SYSTEM "file:///etc/passwd">]><gpx><name>&e;</name></gpx>'
    assert upload(c, xxe).status_code == 422


def test_upload_size_cap_enforced_while_streaming(monkeypatch):
    monkeypatch.setattr(main, "MAX_BODY", 10000)
    d, c = paired_browser()
    assert upload(c, b"x" * 10001).status_code == 413
    # no content-length (chunked): still cut off
    def gen():
        for _ in range(20):
            yield b"x" * 1000
    assert c.post("/routes", content=gen(), headers=ORIGIN).status_code == 413


def test_route_limit_per_device():
    d, c = paired_browser()
    for i in range(store_mod.MAX_ROUTES_PER_DEVICE):
        main.get_store().add_route(main.get_store().device_by_token(d["token"]),
                                   dict(main.make_route("", "r%d" % i, SYN, 1000 + i)))
    r = upload(c)
    assert r.status_code == 409 and "Delete one first" in r.text
    # another device is not affected
    d2, c2 = paired_browser()
    assert upload(c2).status_code == 201


def test_reply_size_cap_for_device():
    d, c = paired_browser()
    st = main.get_store()
    dev = st.device_by_token(d["token"])
    for i in range(store_mod.MAX_ROUTES_PER_DEVICE):
        st.add_route(dev, main.make_route("", "N" * 60, SYN, 1000 + i))
    r = client().get("/v1/routes?limit=20", headers={"Authorization": "Bearer " + d["token"]})
    j = r.json()
    assert len(r.content) <= main.MAX_RESPONSE and 0 < len(j["routes"]) < 20 and len(j["code"]) == 6
    assert j["routes"][0]["changed"] > j["routes"][-1]["changed"]


# ---- limits
def test_rate_limits():
    c = client()
    for _ in range(10):
        assert c.post("/v1/devices").status_code == 200
    r = c.post("/v1/devices")
    assert r.status_code == 429 and "retry-after" in r.headers


def test_pairing_rate_limit():
    c = client()
    for _ in range(10):
        assert c.post("/pair", data={"code": "ZZZZZZ"}, headers=ORIGIN).status_code == 400
    r = c.post("/pair", data={"code": "ZZZZZZ"}, headers=ORIGIN)
    assert r.status_code == 429


def test_upload_rate_limit():
    main.app.state.limiter = main.Limiter()
    d = new_device()
    c, _ = pair(d["code"])
    for _ in range(30):
        assert upload(c, b"junk").status_code == 422
    assert upload(c, b"junk").status_code == 429


def test_limiter_window_and_ip_header(monkeypatch):
    now = [0.0]
    lim = main.Limiter(clock=lambda: now[0])
    assert all(lim.allow("b", "1.1.1.1", 3, 60) for _ in range(3)) and not lim.allow("b", "1.1.1.1", 3, 60)
    assert lim.allow("b", "2.2.2.2", 3, 60)
    now[0] += 61
    assert lim.allow("b", "1.1.1.1", 3, 60)

    class Req:
        headers = {"x-real-ip": "9.9.9.9"}
        client = type("C", (), {"host": "10.0.0.1"})()
    assert main.client_ip(Req) == "10.0.0.1"                    # header ignored off Railway
    monkeypatch.setenv("RAILWAY_ENVIRONMENT", "production")
    assert main.client_ip(Req) == "9.9.9.9"
    Req.headers = {"x-real-ip": "not an ip"}
    assert main.client_ip(Req) == "10.0.0.1"


def test_limit_is_per_ip(monkeypatch):
    monkeypatch.setenv("CLIENT_IP_HEADER", "x-real-ip")
    c = client()
    for _ in range(10):
        assert c.post("/v1/devices", headers={"x-real-ip": "1.2.3.4"}).status_code == 200
    assert c.post("/v1/devices", headers={"x-real-ip": "1.2.3.4"}).status_code == 429
    assert c.post("/v1/devices", headers={"x-real-ip": "5.6.7.8"}).status_code == 200


# ---- expiry and persistence
def test_expiry_of_routes_and_devices():
    d, c = paired_browser()
    upload(c)
    d2 = new_device()
    st = main.get_store()
    now = [time.time()]
    st.clock = lambda: now[0]
    dev1 = st.device_by_token(d["token"])
    now[0] += store_mod.ROUTE_TTL + 10
    st.cleanup(force=True)
    assert st.routes(dev1) == []                                       # routes gone after 30 days
    assert dev_routes(d).status_code == 200                            # device itself still there
    now[0] += store_mod.DEVICE_TTL + 10
    st.cleanup(force=True)
    assert dev_routes(d).status_code == 401 and dev_routes(d2).status_code == 401  # unseen 90 days
    assert c.post("/delete-all", headers=ORIGIN).status_code == 401    # session went with the device


def test_persistence_across_restart():
    d, c = paired_browser()
    upload(c, name="keep me")
    main.app.state.store = None                                        # "restart": new Store on the same DATA_DIR
    r = dev_routes(d)
    assert [x["name"] for x in r.json()["routes"]] == ["keep me"]
    assert "keep me" in c.get("/").text                                # browser session survives too


def test_no_raw_gpx_stored(tmp_path):
    d, c = paired_browser()
    upload(c)
    for root, _, files in os.walk(str(tmp_path)):
        for f in files:
            assert b"<trkpt" not in open(os.path.join(root, f), "rb").read()


# ---- Komoot client with mocked HTTP
def basic(user, pw):
    return "Basic " + base64.b64encode(("%s:%s" % (user, pw)).encode()).decode()


class FakeKomoot:
    def __init__(self):
        self.calls = []
        self.changed = {"111": "2026-12-01T10:00:00.000+00:00", "222": "2026-12-05T08:30:00.000Z",
                        "333": "2026-11-20T08:30:00.000Z"}

    def __call__(self, req):
        self.calls.append(req.url.path)
        p = req.url.path
        if p == "/v006/account/email/me@x.com/":
            assert req.headers["authorization"] == basic("me@x.com", "pw")
            return httpx.Response(200, json={"username": "42", "password": "tok", "user": {"displayname": "Me"}})
        assert req.headers["authorization"] == basic("42", "tok")
        if p == "/v007/users/42/tours/":
            assert req.url.params["type"] == "tour_planned"
            tours = [{"id": int(i), "name": "Tour " + i, "type": "tour_planned", "distance": 1, "changed_at": c}
                     for i, c in self.changed.items()]
            return httpx.Response(200, json={"_embedded": {"tours": tours}, "_links": {}})
        if p.startswith("/v007/tours/") and p.endswith(".gpx"):
            return httpx.Response(200, content=gpx())
        return httpx.Response(404)


def client_for(fake):
    http = httpx.Client(transport=httpx.MockTransport(fake))
    return KomootClient("me@x.com", "pw", client=http)


def test_parse_ts():
    assert parse_ts("2026-12-05T08:30:00.000Z") == 1796459400
    assert parse_ts("2026-12-05T10:30:00.123+02:00") == 1796459400
    assert parse_ts(None) == 0 and parse_ts("garbage") == 0


def test_client_list_and_download():
    fake = FakeKomoot()
    k = client_for(fake)
    tours = k.list_planned(2)
    assert [t["id"] for t in tours] == ["222", "111"]  # newest changed first
    assert k.download_gpx("222").startswith(b"<?xml") or b"<gpx" in k.download_gpx("222")


def test_client_errors_do_not_leak_credentials():
    def bad(req):
        return httpx.Response(401, json={"error": "x"})
    k = KomootClient("me@x.com", "pw-secret", client=httpx.Client(transport=httpx.MockTransport(bad)))
    with pytest.raises(KomootError) as e:
        k.login()
    assert "pw-secret" not in str(e.value) and "me@x.com" not in str(e.value)
    with pytest.raises(KomootError):
        KomootClient("", "").login()


def test_service_caches_by_changed_at(tmp_path):
    fake = FakeKomoot()
    now = [1000.0]
    svc = main.RouteService(client_for(fake), str(tmp_path), refresh_s=300, clock=lambda: now[0])
    main.app.state.service = svc
    c = TestClient(main.app)
    r = c.get("/v1/routes?limit=2", headers=AUTH)
    assert r.status_code == 200
    j = r.json()
    assert j["v"] == 1 and [x["id"] for x in j["routes"]] == ["222", "111"]
    assert j["routes"][0]["name"] == "Tour 222" and j["routes"][0]["changed"] == 1796459400
    assert len(r.content) < 6000
    n = len(fake.calls)
    c.get("/v1/routes?limit=2", headers=AUTH)
    assert len(fake.calls) == n                      # within 5 min: no Komoot traffic
    now[0] += 301
    c.get("/v1/routes?limit=2", headers=AUTH)
    gpx_calls = [p for p in fake.calls if p.endswith(".gpx")]
    assert len(gpx_calls) == 2                       # list re-fetched, GPX not (unchanged)
    fake.changed["222"] = "2026-12-06T09:00:00.000Z"
    now[0] += 301
    r = c.get("/v1/routes?limit=2", headers=AUTH)
    assert len([p for p in fake.calls if p.endswith(".gpx")]) == 3  # only the changed tour recomputed
    assert r.json()["routes"][0]["changed"] == 1796547600
    assert os.path.exists(tmp_path / "profiles.json")
    # restart: file cache is loaded, no GPX downloads needed
    fake2 = FakeKomoot()
    fake2.changed["222"] = "2026-12-06T09:00:00.000Z"
    svc2 = main.RouteService(client_for(fake2), str(tmp_path), clock=lambda: 1.0)
    assert len(svc2.routes(2)) == 2
    assert not [p for p in fake2.calls if p.endswith(".gpx")]


def test_routes_without_credentials():
    main.app.state.service = main.RouteService(None)
    assert TestClient(main.app).get("/v1/routes", headers=AUTH).status_code == 503


def test_komoot_down_gives_502():
    def down(req):
        return httpx.Response(500)
    k = KomootClient("a@b.c", "p", client=httpx.Client(transport=httpx.MockTransport(down)))
    main.app.state.service = main.RouteService(k)
    assert TestClient(main.app).get("/v1/routes", headers=AUTH).status_code == 502


# --- route track ("t") ---
import gpxprofile as gp


def _line(n=300):
    pts = [(43.2 + 0.0005 * i, -2.9 + 0.0007 * i, 100.0) for i in range(n)]
    dist = [0.0]
    for a, b in zip(pts, pts[1:]):
        dist.append(dist[-1] + gp.haversine(a[0], a[1], b[0], b[1]))
    return pts, dist


def test_track_roundtrip():
    pts, dist = _line()
    shape = gp.track_shape(pts, dist)
    assert len(shape) == gp.TRACK_POINTS
    assert shape[0] == pts[0][:2] and shape[-1] == pytest.approx(pts[-1][:2])
    back = gp.decode_track(gp.encode_track(shape))
    assert len(back) == len(shape)
    for (a, b), (c, d) in zip(shape, back):
        assert abs(a - c) <= 1e-4 and abs(b - d) <= 1e-4


def test_track_even_spacing():
    pts, dist = _line()
    back = gp.decode_track(gp.encode_track(gp.track_shape(pts, dist)))
    want = dist[-1] / (len(back) - 1)
    for a, b in zip(back, back[1:]):
        assert gp.haversine(a[0], a[1], b[0], b[1]) == pytest.approx(want, rel=0.05)


def test_track_delta_out_of_range():
    with pytest.raises(ValueError):
        gp.encode_track([(43.0, -2.9), (43.5, -2.9)])  # 0.5 deg = 5000 units


def test_make_route_has_track_and_response_fits():
    r = main.make_route("1", "N" * 60, KOMOOT06, 1)
    assert gp.decode_track(r["t"])[0] == pytest.approx((52.0, 13.0), abs=0.2)
    routes = [dict(r, id=str(i), changed=i) for i in range(5)]
    assert len(main.fit_routes(routes, 5)) == 5
    assert len(main.dumps({"v": 1, "routes": routes}).encode()) <= main.MAX_RESPONSE


def test_referrer_policy_keeps_origin_on_form_posts():
    # With "no-referrer" browsers send "Origin: null" on form POSTs and check_origin would reject every pairing.
    assert client().get("/").headers["referrer-policy"] == "same-origin"


# ---- pairing extras: site, paired, qr
def decode_qr_rows(s):
    return qrhex.decode(s)


def test_no_qr_without_public_url():
    d = new_device()
    assert "qr" not in d and "site" not in d and d["paired"] is False
    for bad in ["", "example.org", "ftp://x.org", "https://", "javascript:alert(1)", "https://u:p@x.org"]:
        assert qrhex.public_url(bad) is None


def test_site_and_qr_while_unpaired(monkeypatch):
    monkeypatch.setenv("PUBLIC_URL", "https://www.example.org/")
    d = new_device()
    assert d["site"] == "example.org" and d["paired"] is False
    n, rest = d["qr"].split(";")
    n = int(n)
    assert n in (25, 29, 33, 37) and len(rest) == n * ((n + 3) // 4)
    assert dev_routes(d).json()["qr"] == d["qr"]                     # same code -> same qr
    # the QR carries PUBLIC_URL/#CODE; the Host header is never used
    import segno
    ref = segno.make("https://www.example.org/#" + d["code"], mode="byte", error="M", micro=False, boost_error=False)
    assert decode_qr_rows(d["qr"]) == ["".join(str(int(b)) for b in row) for row in ref.matrix]
    r = client().get("/v1/routes", headers={"Authorization": "Bearer " + d["token"], "Host": "evil.test"})
    assert r.json()["qr"] == d["qr"]


def test_paired_flag_and_qr_dropped(monkeypatch):
    monkeypatch.setenv("PUBLIC_URL", "https://example.org")
    d = new_device()
    c, _ = pair(d["code"])
    j = dev_routes(d).json()
    assert j["paired"] is True and "qr" not in j and j["site"] == "example.org" and len(j["code"]) == 6
    c.post("/logout", headers=ORIGIN)
    assert dev_routes(d).json()["paired"] is False and "qr" in dev_routes(d).json()
    c, _ = pair(dev_routes(d).json()["code"])
    upload(c)
    c.post("/logout", headers=ORIGIN)
    assert dev_routes(d).json()["paired"] is True                    # a route exists
    c, _ = pair(dev_routes(d).json()["code"])
    c.post("/delete-all", headers=ORIGIN)
    assert dev_routes(d).json()["paired"] is False


def test_owner_reply_only_adds_paired(monkeypatch):
    monkeypatch.setenv("PUBLIC_URL", "https://example.org")
    monkeypatch.setattr(main, "build_service", lambda: main.RouteService(client_for(FakeKomoot())))
    j = client().get("/v1/routes", headers=AUTH).json()
    assert set(j) == {"v", "routes", "paired"} and j["paired"] is True


def test_qr_levels_and_sizes():
    short, mid, long_ = "https://" + "a" * 14 + ".org/#ABC234", "x" * 44, "x" * 62
    assert qrhex.encode(short).startswith("29;")          # M still small
    assert qrhex.encode(mid).startswith("33;") and qrhex.encode(long_).startswith("33;")
    assert qrhex.encode("x" * 63).startswith("37;")       # M version 5 = 37 modules, allowed
    assert qrhex.encode("x" * 85) .startswith("37;")      # M too big (41) -> L (37)
    assert qrhex.encode("x" * 107) is None                # nothing fits in 37 modules
    rows = qrhex.decode(qrhex.encode(mid))
    assert len(rows) == 33 and all(len(r) == 33 for r in rows)


def test_max_reply_size_with_8_routes_and_extras(monkeypatch):
    monkeypatch.setenv("PUBLIC_URL", "https://" + "w" * 40 + ".example.org")
    d, c = paired_browser()
    c.post("/logout", headers=ORIGIN)                     # unpaired but with routes? routes make it paired; test both
    st = main.get_store()
    dev = st.device_by_token(d["token"])
    for i in range(8):
        st.add_route(dev, main.make_route("", "N" * 60, SYN, 1000 + i))
    r = dev_routes(d)
    assert r.status_code == 200 and len(r.content) <= main.MAX_RESPONSE and len(r.json()["routes"]) >= 4
    st.delete_everything(dev)
    d2 = new_device()
    assert len(json.dumps(d2).encode()) < 600


def test_fit_routes_counts_extras():
    base = main.make_route("a", "a", SYN, 0)
    rs = [dict(base, id=str(i), changed=i) for i in range(20)]
    ex = {"code": "ABC234", "site": "x" * 200, "paired": False, "qr": "z" * 500}
    kept = main.fit_routes(rs, 20, extra=ex)
    assert len(main.dumps(dict({"v": 1, "routes": kept}, **ex)).encode()) <= main.MAX_RESPONSE


def test_switching_ends_old_session():
    d1, c = paired_browser()
    d2 = new_device()
    r = c.post("/pair", data={"code": d2["code"]}, headers=ORIGIN, follow_redirects=False)
    assert r.status_code == 303
    upload(c, name="goes to d2")
    assert [x["name"] for x in dev_routes(d2).json()["routes"]] == ["goes to d2"] and dev_routes(d1).json()["routes"] == []
    con = sqlite3.connect(os.path.join(os.environ["DATA_DIR"], "app.db"))
    assert con.execute("select count(*) from sessions").fetchone()[0] == 1


def test_page_copy_and_fragment_script():
    t = client().get("/").text
    assert "Why is this needed?" in t and "No account needed" in t and "Enter the code shown on your Edge" in t
    assert "1050" not in t and "Garmin Edge" not in t
    assert t.index('name="code"') < t.index("Why is this needed?")           # form first
    assert "location.hash" in t and "replaceState" in t and ".submit(" not in t and ".click(" not in t
    d, c = paired_browser()
    t = c.get("/?connected=1").text
    assert "Connected. If your Edge still shows the QR code, just tap Skip." in t and "Switch to this Edge" in t
    assert "Start the same route on your Edge." in c.get("/?uploaded=1").text
    assert "1050" not in client().get("/privacy").text
