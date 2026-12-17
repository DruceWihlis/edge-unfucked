import glob
import json
import os
import sqlite3
import time

import pytest
from fastapi.testclient import TestClient

import main
import web
import qrhex
import store as store_mod

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
GPXS = sorted(glob.glob(os.path.join(ROOT, "tools", "testdata", "*.gpx")))
SYN = os.path.join(ROOT, "tools", "testdata", "synthetic_40km.gpx")
AUTH = {"Authorization": "Bearer " + "x" * 32}   # a token no device has
ORIGIN = {"Origin": "https://testserver"}


@pytest.fixture(autouse=True)
def env(monkeypatch, tmp_path):
    monkeypatch.setenv("DATA_DIR", str(tmp_path / "data"))
    monkeypatch.delenv("RAILWAY_ENVIRONMENT", raising=False)
    monkeypatch.delenv("CLIENT_IP_HEADER", raising=False)
    monkeypatch.delenv("PUBLIC_URL", raising=False)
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
    assert r2.status_code == 400 and "already been used" in r2.text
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


# ---- isolation
def test_isolation_between_devices():
    d1, c1 = paired_browser()
    d2, c2 = paired_browser()
    assert upload(c1, name="Secret home loop").status_code == 201
    names = [r["name"] for r in dev_routes(d1).json()["routes"]]
    assert names == ["Secret home loop"]
    assert dev_routes(d2).json()["routes"] == []
    assert "Secret home loop" not in c2.get("/").text and "Secret home loop" in c1.get("/").text
    # a route id of device 1 cannot be deleted from device 2's session
    rid = dev_routes(d1).json()["routes"][0]["id"]
    assert c2.post("/routes/%s/delete" % rid, headers=ORIGIN, follow_redirects=False).status_code == 303
    assert len(dev_routes(d1).json()["routes"]) == 1


def test_unknown_token_has_no_web_session():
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
    assert "Add your GPX" in t and "Choose file" in t and "Disconnect" in t and 'href="/delete-all"' not in t   # no routes yet
    upload(c)
    t = c.get("/?uploaded=1").text
    assert "within 5 minutes" in t and "Keep your phone nearby" in t  and "disabled" not in t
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
    import surface
    surface.wait_idle()                                   # the background surface lookup writes to the database too
    for root, _, files in os.walk(str(tmp_path)):
        for f in files:
            try:
                data = open(os.path.join(root, f), "rb").read()
            except FileNotFoundError:                     # a -wal / -shm file closed meanwhile
                continue
            assert b"<trkpt" not in data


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


def test_paired_flag_and_qr_kept(monkeypatch):
    monkeypatch.setenv("PUBLIC_URL", "https://example.org")
    d = new_device()
    c, _ = pair(d["code"])
    j = dev_routes(d).json()
    assert j["paired"] is True and j["qr"] and j["site"] == "example.org" and len(j["code"]) == 6
    c.post("/logout", headers=ORIGIN)
    assert dev_routes(d).json()["paired"] is False and "qr" in dev_routes(d).json()
    c, _ = pair(dev_routes(d).json()["code"])
    upload(c)
    c.post("/logout", headers=ORIGIN)
    assert dev_routes(d).json()["paired"] is True                    # a route exists
    c, _ = pair(dev_routes(d).json()["code"])
    c.post("/delete-all", headers=ORIGIN)
    assert dev_routes(d).json()["paired"] is False


def test_qr_levels_and_sizes():
    short, mid, long_ = "https://" + "a" * 14 + ".org/#ABC234", "x" * 44, "x" * 62
    assert qrhex.encode(short).startswith("29;")          # M still small
    assert qrhex.encode(mid).startswith("33;") and qrhex.encode(long_).startswith("33;")
    assert qrhex.encode("x" * 63).startswith("37;")       # M version 5 = 37 modules, allowed
    assert qrhex.encode("x" * 85) .startswith("37;")      # M too big (41) -> L (37)
    assert qrhex.encode("x" * 107) is None                # nothing fits in 37 modules
    rows = qrhex.decode(qrhex.encode(mid))
    assert len(rows) == 33 and all(len(r) == 33 for r in rows)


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
    assert "Enter the code from your Edge" in t and "Same code on your Edge?" in t and "No account." in t
    assert "Why is this needed?" not in t and "1050" not in t and "Garmin Edge" not in t
    assert t.count('name="code"') == 2 and 'aria-label="Pairing code"' in t and "autofocus" in t and t.count('aria-hidden="true"') == 1
    assert "style=" not in t and "onclick" not in t
    assert "location.hash" in t and "replaceState" in t and ".submit(" not in t and ".click(" not in t
    d, c = paired_browser()
    t = c.get("/?connected=1").text
    assert "Switch to this Edge" in t and "This browser is connected to another Edge." in t and 'id="cancel"' in t
    assert "Now start it on your Edge" not in t
    assert "1050" not in client().get("/privacy").text


# --- highest / lowest point ("hi" / "lo") ---
OLD_SCHEMA = store_mod.SCHEMA      # hi / lo are not part of it: added by the migration only


def _spike_gpx(peak=406.0):
    pts = "".join('<trkpt lat="%.5f" lon="13.0"><ele>%s</ele></trkpt>' % (52 + 0.0005 * i, peak if i == 150 else 100 + i % 7)
                  for i in range(300))
    return ('<gpx xmlns="http://www.topografix.com/GPX/1/1"><trk><trkseg>%s</trkseg></trk></gpx>' % pts).encode()


def test_make_route_hi_lo_exact_not_cut_by_the_shape():
    import io
    r = main.make_route("1", "spike", io.BytesIO(_spike_gpx()), 1)
    assert (r["hi"], r["lo"]) == (406, 100)
    assert max(gp.decode_elevation(r["e"])) < 406            # the 121-sample shape smooths the peak away


def test_reply_has_hi_lo_and_leaves_them_out_for_old_routes():
    d, c = paired_browser()
    upload(c, _spike_gpx(), name="new")
    st = main.get_store()
    dev = st.device_by_token(d["token"])
    old = dict(main.make_route("", "old", SYN, 1))
    del old["hi"], old["lo"]
    st.add_route(dev, old)
    by = {x["name"]: x for x in dev_routes(d).json()["routes"]}
    assert by["new"]["hi"] == 406 and by["new"]["lo"] == 100
    assert "hi" not in by["old"] and "lo" not in by["old"]


def test_old_database_is_migrated_and_keeps_every_row(tmp_path):
    folder = tmp_path / "old"
    folder.mkdir()
    db = sqlite3.connect(str(folder / "app.db"))
    db.executescript(OLD_SCHEMA)
    db.execute("INSERT INTO devices(id,token_hash,created,last_seen) VALUES(1,'h',1,%d)" % time.time())
    for i in range(3):
        db.execute("INSERT INTO routes VALUES('r%d',1,'n%d',1000,50,'p','e','t',%d)" % (i, i, int(time.time()) - i))
    db.commit()
    assert "hi" not in [r[1] for r in db.execute("PRAGMA table_info(routes)")]
    db.close()
    for _ in range(2):                                        # second start: idempotent
        st = store_mod.Store(str(folder))
        rows = st.routes(1)
        assert [r["id"] for r in rows] == ["r0", "r1", "r2"]
        assert all("hi" not in r and "lo" not in r and r["asc"] == 50 for r in rows)
    st.add_route(1, dict(main.make_route("", "x", SYN, int(time.time()) + 5)))
    assert st.routes(1)[0]["hi"] > st.routes(1)[0]["lo"]
    assert len(st.routes(1)) == 4


# --- used codes are remembered until they expire
USED = "This code has already been used, so your Edge is connected."


def sessions():
    con = sqlite3.connect(os.path.join(os.environ["DATA_DIR"], "app.db"))
    return con.execute("select count(*) from sessions").fetchone()[0]


def test_used_code_from_the_connected_browser_redirects_home():
    d, c = paired_browser()
    n = sessions()
    r = c.post("/pair", data={"code": d["code"]}, headers=ORIGIN, follow_redirects=False)
    assert r.status_code == 303 and r.headers["location"] == "/" and "set-cookie" not in r.headers
    assert sessions() == n and "Your routes" not in r.text


def test_used_code_from_another_browser_says_so_and_pairs_nothing():
    d, c = paired_browser()
    other, r = pair(d["code"])
    assert r.status_code == 400 and "already been used" in r.text and "set-cookie" not in r.headers
    assert "It updates by itself within 5 minutes." in r.text and "the browser you used before" in r.text
    assert sessions() == 1 and "eu_session" not in other.cookies
    d2, c2 = paired_browser()                      # a browser of another Edge is "another browser" too
    r = c2.post("/pair", data={"code": d["code"]}, headers=ORIGIN, follow_redirects=False)
    assert r.status_code == 400 and "already been used" in r.text
    assert c2.get("/").text.count("Your routes") == 0 and sessions() == 2


def test_unknown_and_expired_codes_keep_the_old_text():
    d, c = paired_browser()
    now = [time.time()]
    main.get_store().clock = lambda: now[0]
    for code in ("ZZZZZZ", "abc", "A" * 7):
        r = c.post("/pair", data={"code": code}, headers=ORIGIN, follow_redirects=False)
        assert r.status_code == 400 and "not valid or has expired" in r.text and "already been used" not in r.text
    now[0] += store_mod.CODE_TTL + 5               # the used code is forgotten with its expiry
    r = c.post("/pair", data={"code": d["code"]}, headers=ORIGIN, follow_redirects=False)
    assert r.status_code == 400 and "not valid or has expired" in r.text


def test_valid_code_of_the_connected_device_still_opens_a_new_session():
    d, c = paired_browser()
    new = dev_routes(d).json()["code"]
    assert new != d["code"]
    r = c.post("/pair", data={"code": new}, headers=ORIGIN, follow_redirects=False)
    assert r.status_code == 303 and r.headers["location"] == "/?connected=1" and "eu_session" in r.headers["set-cookie"]
    assert sessions() == 1                         # the old session of this browser is dropped
    assert dev_routes(d).json()["code"] not in (d["code"], new)


def test_used_codes_are_never_handed_out_and_never_pair_again():
    d = new_device()
    st = main.get_store()
    dev = st.device_by_token(d["token"])
    seen = set()
    for _ in range(3):
        code = st.current_code(dev)
        assert code not in seen and st.current_code(dev) == code
        status, cookie = st.pair(code)
        assert status == store_mod.PAIR_OK and cookie
        assert st.pair(code) == (store_mod.PAIR_USED, None) and st.pair(code, cookie) == (store_mod.PAIR_SAME, None)
        seen.add(code)
    assert st.pair("ZZZZZZ") == (store_mod.PAIR_NONE, None)


def test_used_answers_use_the_pair_rate_limit():
    d, c = paired_browser()
    codes = [r.status_code for r in (c.post("/pair", data={"code": d["code"]}, headers=ORIGIN, follow_redirects=False)
                                     for _ in range(12))]
    assert codes[:9] == [303] * 9 and 429 in codes[9:]


def test_routes_page_knows_the_codes_of_its_own_device_only():
    d, c = paired_browser()
    cur = dev_routes(d).json()["code"]
    t = c.get("/").text
    assert ("const OWN=%s;" % json.dumps(sorted([d["code"], cur]))) in t       # used and valid, only for the owner
    other, c2 = paired_browser()
    t2 = c2.get("/").text
    assert d["code"] not in t2 and cur not in t2 and other["code"] in t2
    anon = client().get("/").text
    assert "const OWN=[];" in anon and d["code"] not in anon
    assert "!OWN.includes(H)" in t and "location.hash" in t and "replaceState" in t   # the fragment stays in the browser


def test_old_database_without_the_used_column_is_migrated(tmp_path):
    folder = tmp_path / "old2"
    folder.mkdir()
    db = sqlite3.connect(str(folder / "app.db"))
    db.executescript(OLD_SCHEMA)
    n = int(time.time())
    db.execute("INSERT INTO devices(id,token_hash,created,last_seen) VALUES(1,'h',1,%d)" % n)
    db.execute("INSERT INTO codes VALUES('ABC234',1,%d)" % (n + 1000))
    db.execute("INSERT INTO sessions VALUES('s',1,%d)" % (n + 1000))
    db.commit()
    assert "used" not in [r[1] for r in db.execute("PRAGMA table_info(codes)")]
    db.close()
    for _ in range(2):                                        # second start: idempotent
        st = store_mod.Store(str(folder))
        assert st.device_codes(1) == ["ABC234"] and st.current_code(1) == "ABC234"
        assert st.is_paired(1)
    assert st.pair("ABC234")[0] == store_mod.PAIR_OK
    assert st.pair("ABC234")[0] == store_mod.PAIR_USED and st.current_code(1) != "ABC234"
    cols = [r[1] for r in sqlite3.connect(str(folder / "app.db")).execute("PRAGMA table_info(codes)")]
    assert cols.count("used") == 1


def test_paired_edge_gets_a_fresh_code_and_qr_for_the_next_upload(monkeypatch):
    # A paired rider taps the checklist: the QR is /#<current code> (unused). The browser already connected to this Edge
    # lands on its upload page without the "switch Edge" note (the code is in OWN); another browser can still pair with it.
    monkeypatch.setenv("PUBLIC_URL", "https://example.org")
    d, c = paired_browser()
    j = dev_routes(d).json()
    assert j["paired"] is True and j["code"] != d["code"]
    import segno
    ref = segno.make("https://example.org/#" + j["code"], mode="byte", error="M", micro=False, boost_error=False)
    assert decode_qr_rows(j["qr"]) == ["".join(str(int(b)) for b in row) for row in ref.matrix]
    assert ("const OWN=%s;" % json.dumps(sorted([d["code"], j["code"]]))) in c.get("/").text
    other, r = pair(j["code"])
    assert r.status_code == 303 and r.headers["location"] == "/?connected=1"
    assert dev_routes(d).json()["code"] != j["code"]                  # used: the Edge gets another one next time


def test_reply_with_qr_still_fits_when_paired_with_many_routes(monkeypatch):
    monkeypatch.setenv("PUBLIC_URL", "https://" + "w" * 40 + ".example.org")
    d, c = paired_browser()
    st = main.get_store()
    dev = st.device_by_token(d["token"])
    for i in range(8):
        st.add_route(dev, main.make_route("", "N" * 60, SYN, 1000 + i))
    r = dev_routes(d)
    j = r.json()
    assert j["paired"] is True and "qr" in j and len(r.content) <= main.MAX_RESPONSE and len(j["routes"]) >= 3, (len(r.content), len(j["routes"]))


# ---- the pages in the device style
def test_screens():
    t = client().get("/").text                       # 2 (and 1, switched by the hash script)
    assert "Connect" in t and "Privacy" in t and "Disconnect" not in t and "Delete all" not in t and "0.5.0" not in t
    t = client().post("/pair", data={"code": "ZZZZZZ"}, headers=ORIGIN).text
    assert 'class="err" role="alert">' + web.BAD_MSG in t
    assert t.index(web.BAD_MSG) > t.index('id="go"')   # under the Connect button
    d, c = paired_browser()
    t = c.get("/").text                              # 3
    assert "Add your GPX" in t and "The same route you ride on the Edge" in t and ">Choose file<" in t
    assert "Privacy" in t and "Disconnect" in t and "Delete all" not in t
    upload(c, name="Sunday <b>loop</b>")
    t = c.get("/").text                              # 5
    assert "Sunday &lt;b&gt;loop&lt;/b&gt;" in t and ">Add GPX<" in t and "surface:" not in t
    assert 'aria-label="Delete Sunday &lt;b&gt;loop&lt;/b&gt;"' in t and "km<i>" in t and "Now start it" not in t
    assert all(x in t for x in ("Privacy", "Disconnect", 'href="/delete-all"', "Delete all"))
    t = c.get("/?uploaded=1").text                   # 4
    assert "Now start it on your Edge" in t and "It shows up within 5 minutes." in t and "Keep your phone nearby." in t
    assert 'method="post" action="/logout"' in t


def test_list_newest_first_and_name_cut_by_css():
    d, c = paired_browser()
    for n in ("first", "second", "\u0414\u043e\u0440\u043e\u0433\u0430 " + "x" * 50):
        upload(c, name=n)
        time.sleep(1.1)
    t = c.get("/").text
    assert t.index("first") > t.index("second") > t.index("\u0414\u043e\u0440\u043e\u0433\u0430")
    assert "text-overflow:ellipsis" in t


def test_delete_all_page_and_plural():
    anon = client().get("/delete-all", follow_redirects=False)
    assert anon.status_code == 303 and anon.headers["location"] == "/"
    d, c = paired_browser()
    t = c.get("/delete-all").text
    assert "Delete everything?" in t and "This Edge" in t and "route" not in t.split("Delete everything?")[1].split("<form")[0]
    upload(c)
    t = c.get("/delete-all").text
    assert "1 route will be gone and this Edge" in t and "routes will" not in t
    upload(c)
    t = c.get("/delete-all").text
    assert "2 routes will be gone and this Edge" in t and "No undo." in t
    assert 'href="/"' in t and ">Keep<" in t and 'action="/delete-all"' in t and "Disconnect" in t and "Privacy" in t
    assert len(dev_routes(d).json()["routes"]) == 2        # GET never deletes
    assert c.get("/delete-all").status_code == 200 and len(dev_routes(d).json()["routes"]) == 2
    c.post("/delete-all", headers=ORIGIN, follow_redirects=False)
    assert dev_routes(d).json()["routes"] == []


def test_privacy_page_has_version_and_back():
    t = client().get("/privacy").text
    assert "Version " + web.VERSION in t and ">Back<" in t and "<h1>" in t


def test_fonts_served_from_a_fixed_list():
    for name, typ in (("Barlow-Bold.woff2", "font/woff2"), ("BarlowCondensed-Bold.woff2", "font/woff2")):
        r = client().get("/fonts/" + name)
        assert r.status_code == 200 and r.headers["content-type"] == typ and r.content[:4] == b"wOF2"
        assert "public" in r.headers["cache-control"] and "max-age=31536000" in r.headers["cache-control"]
        assert "no-store" not in r.headers["cache-control"]
    for bad in ("nope.woff2", "..%2Fmain.py", "main.py"):
        assert client().get("/fonts/" + bad).status_code == 404


def test_csp_allows_only_own_fonts():
    csp = client().get("/").headers["content-security-policy"]
    assert "font-src 'self'" in csp and "default-src 'none'" in csp and "unsafe-inline" not in csp and "http" not in csp
    assert "img-src" not in csp and "frame-ancestors 'none'" in csp
