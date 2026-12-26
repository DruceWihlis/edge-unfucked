import json
import os
import threading
import time

import pytest

import gpxprofile
import main
import store as store_mod
import surface
from test_server import GPXS, ORIGIN, SYN, dev_routes, paired_browser, upload

DEMO = os.path.join(os.path.dirname(SYN), "demo.gpx")


def answer(edges, step_km=0.1112):
    """A Valhalla answer for `edges` [(first point, last point, surface, use)] on a `line`. The edges' shape indices count
    Valhalla's own, denser geometry, as in the real service."""
    n = max(e[1] for e in edges) + 1
    matched = [None] * n
    out = []
    for k, (b, e, s, u) in enumerate(edges):
        out.append({"begin_shape_index": 7 * b, "end_shape_index": 7 * e, "surface": s, "use": u, "length": (e - b) * step_km})
        for i in range(b, e + 1):
            matched[i] = matched[i] or {"type": "matched", "edge_index": k, "distance_along_edge": (i - b) / (e - b)}
    return {"edges": out, "matched_points": [m or {"type": "unmatched"} for m in matched]}


def fake_valhalla(edges):
    """A _send that answers Valhalla with `edges` [(begin, end, surface, use)] and refuses Overpass."""
    def send(url, body, ct, timeout):
        if url == surface.VALHALLA_URL:
            return 200, json.dumps(answer(edges)).encode()
        raise OSError("overpass down")
    return send


def line(n, step_deg=0.001):
    """n points on a straight line, ~111 m apart."""
    return [(45.0 + i * step_deg, 7.0) for i in range(n)], [i * 111.2 for i in range(n)]


# ---- mapping
@pytest.mark.parametrize("surf,use,cat", [
    ("paved_smooth", "road", "A"), ("paved", "footway", "A"), ("paved_rough", "track", "R"),
    ("compacted", "track", "G"), ("compacted", "road", "G"), ("compacted", "path", "T"), ("compacted", "mountain_bike", "T"),
    ("gravel", "track", "G"), ("gravel", "driveway", "G"), ("gravel", "path", "T"), ("dirt", "track", "T"),
    ("path", "path", "T"), ("impassable", "road", "U"), (None, None, "U"), ("weird", "road", "U")])
def test_valhalla_mapping(surf, use, cat):
    assert surface.valhalla_category(surf, use) == cat


@pytest.mark.parametrize("tags,cat", [
    ({"highway": "residential"}, "A"), ({"highway": "residential", "smoothness": "bad"}, "R"),
    ({"surface": "asphalt"}, "A"), ({"surface": "asphalt", "smoothness": "very_bad"}, "R"),
    ({"surface": "cobblestone", "highway": "residential"}, "R"), ({"surface": "paving_stones"}, "R"),
    ({"surface": "concrete"}, "A"), ({"surface": "concrete:plates"}, "R"),
    ({"surface": "gravel", "highway": "track"}, "G"), ({"surface": "compacted"}, "G"),
    ({"highway": "track", "tracktype": "grade1"}, "G"), ({"highway": "track", "tracktype": "grade4"}, "T"),
    ({"highway": "track"}, "G"), ({"highway": "track", "mtb:scale": "1"}, "T"), ({"highway": "track", "bicycle": "no"}, "T"),
    ({"highway": "path"}, "T"), ({"highway": "footway"}, "T"), ({"highway": "footway", "footway": "sidewalk"}, "A"),
    ({"surface": "dirt", "highway": "residential"}, "T"), ({"surface": "sand"}, "T"),
    ({"highway": "cycleway"}, "A"), ({}, "U"), ({"highway": "proposed"}, "U")])
def test_osm_mapping(tags, cat):
    assert surface.osm_category(tags) == cat


# ---- encoding
def test_encode_basic_sum_and_merge():
    s = surface.encode([("A", 1200), ("A", 100), ("R", 300), ("G", 500)], 2100)
    assert s == "s1;A130R30G50"
    assert sum(n for _, n in surface.decode(s)) == 210


def test_encode_drops_short_runs_into_neighbour():
    s = surface.encode([("A", 1000), ("T", 30), ("A", 1000), ("G", 40), ("R", 500)], 2570)
    assert "T" not in s and "G" not in s
    assert sum(n for _, n in surface.decode(s)) == 257


def test_encode_last_run_fixes_rounding():
    s = surface.encode([("A", 333), ("G", 333), ("T", 335)], 1001)
    assert sum(n for _, n in surface.decode(s)) == 100


def test_encode_caps_at_400_bytes():
    runs = [("ARGT"[i % 4], 60.0 + (i % 7) * 13) for i in range(300)]
    total = sum(r[1] for r in runs)
    s = surface.encode(runs, total)
    assert len(s) <= 400 and s.startswith("s1;")
    assert sum(n for _, n in surface.decode(s)) == int(round(total / 10))


def test_encode_tiny_route():
    assert surface.encode([("A", 3.0)], 3.0) == "s1;A1"


def test_decode_rejects_garbage():
    with pytest.raises(ValueError):
        surface.decode("x;A1")


# ---- distance mapping and downsampling
def test_prepare_keeps_ends_distance_and_density():
    pts = gpxprofile.parse_gpx(DEMO)
    shape, cum = surface.prepare(pts)
    dist, _ = gpxprofile.distances_and_elevations(pts)
    assert abs(cum[-1] - dist[-1]) < 0.01 and cum[0] == 0 and len(shape) == len(cum) < len(pts)
    assert shape[0] == pts[0][:2] and shape[-1] == pts[-1][:2]
    assert max(b - a for a, b in zip(cum, cum[1:])) < 400       # no huge gaps on a smooth demo track


def test_prepare_keeps_a_turn():
    pts = [(45.0 + i * 0.0002, 7.0, 100.0) for i in range(100)]            # north 2.2 km
    pts += [(45.0198, 7.0 + i * 0.0002, 100.0) for i in range(1, 100)]      # then east
    shape, _ = surface.prepare(pts)
    assert any(abs(a - 45.0198) < 1e-9 and abs(b - 7.0) < 1e-9 for a, b in shape)
    assert len(shape) < 40


def test_chunk_ranges_overlap():
    r = surface.chunk_ranges(2000)
    assert r[0] == (0, 800) and r[1][0] == 800 - surface.CHUNK_OVERLAP and r[-1][1] == 2000
    assert all(b - a <= 800 and b - a >= 4 for a, b in r)
    assert surface.chunk_ranges(10) == [(0, 10)]


def test_edges_map_onto_distance_axis(monkeypatch):
    shape, cum = line(11)
    monkeypatch.setattr(surface, "_send", fake_valhalla([(0, 4, "paved", "road"), (4, 10, "gravel", "track")]))
    s, st = surface.compute(shape, cum)
    assert st == "ok"
    assert surface.decode(s) == [("A", 44), ("G", 67)]    # 444.8 m and 667.2 m in 10 m units, sum 111


def test_chunked_valhalla_covers_overlap(monkeypatch):
    monkeypatch.setattr(surface, "CHUNK", 5)
    monkeypatch.setattr(surface, "CHUNK_OVERLAP", 2)
    shape, cum = line(12)
    seen = []

    def send(url, body, ct, timeout):
        n = len(json.loads(body)["shape"])
        seen.append(n)
        return 200, json.dumps(answer([(0, n - 1, "paved_smooth", "road")])).encode()
    monkeypatch.setattr(surface, "_send", send)
    s, st = surface.compute(shape, cum)
    assert st == "ok" and surface.decode(s) == [("A", 122)] and len(seen) == 4 and max(seen) <= 5


def test_edge_shape_indices_are_not_our_points(monkeypatch):
    # the ride of 26 Dec 2026: the indices run far past our points, so the first edges were stretched over the whole route
    shape, cum = line(31)
    monkeypatch.setattr(surface, "_send", fake_valhalla([(0, 10, "paved_smooth", "road"), (10, 20, "dirt", "track"),
                                                         (20, 30, "paved_smooth", "road")]))
    assert surface.decode(surface.compute(shape, cum)[0]) == [("A", 111), ("T", 112), ("A", 111)]


def test_several_edges_between_two_points_longest_wins():
    edges = [{"surface": "paved", "length": 0.02}, {"surface": "gravel", "use": "road", "length": 0.09},
             {"surface": "paved", "length": 0.01}]
    matched = [{"type": "matched", "edge_index": 0, "distance_along_edge": 0.0},
               {"type": "matched", "edge_index": 2, "distance_along_edge": 1.0}, {"type": "unmatched"}]
    assert surface.match_points(3, edges, matched) == ["G", None]
    assert surface.match_points(4, edges, matched) == [None] * 3


# ---- retries and fallback
def test_retries_5xx_then_ok(monkeypatch):
    shape, cum = line(5)
    n = []

    def send(url, body, ct, timeout):
        n.append(1)
        if len(n) < 3:
            return 503, b""
        return 200, json.dumps(answer([(0, 4, "dirt", "track")])).encode()
    monkeypatch.setattr(surface, "_send", send)
    assert surface.compute(shape, cum)[1] == "ok" and len(n) == 3


def test_4xx_is_not_retried_and_falls_back(monkeypatch):
    shape, cum = line(5)
    urls = []
    way = {"type": "way", "tags": {"highway": "track", "surface": "gravel"},
           "geometry": [{"lat": 44.999, "lon": 7.0}, {"lat": 45.005, "lon": 7.0}]}

    def send(url, body, ct, timeout):
        urls.append(url)
        if url == surface.VALHALLA_URL:
            return 400, b""
        return 200, json.dumps({"elements": [way]}).encode()
    monkeypatch.setattr(surface, "_send", send)
    s, st = surface.compute(shape, cum)
    assert st == "ok" and surface.decode(s) == [("G", 44)] and urls == [surface.VALHALLA_URL, surface.OVERPASS_URL]


def test_valhalla_exhausts_retries_then_overpass(monkeypatch):
    shape, cum = line(5)
    urls = []
    way = {"type": "way", "tags": {"highway": "residential"}, "geometry": [{"lat": 44.999, "lon": 7.0}, {"lat": 45.005, "lon": 7.0}]}

    def send(url, body, ct, timeout):
        urls.append(url)
        if url == surface.VALHALLA_URL:
            raise OSError("down")
        return 200, json.dumps({"elements": [way]}).encode()
    monkeypatch.setattr(surface, "_send", send)
    s, st = surface.compute(shape, cum)
    assert st == "ok" and surface.decode(s) == [("A", 44)]
    assert urls.count(surface.VALHALLA_URL) == 1 + surface.RETRIES


def test_both_fail_is_failed():
    assert surface.compute(*line(5)) == (None, "failed")      # conftest blocks the network


def test_overpass_matcher_prefers_parallel_way_by_bearing():
    shape = [(45.0, 7.0), (45.001, 7.0)]
    cross = {"type": "way", "tags": {"highway": "track", "surface": "dirt"},
             "geometry": [{"lat": 45.0005, "lon": 6.9998}, {"lat": 45.0005, "lon": 7.0002}]}     # crosses at the midpoint
    par = {"type": "way", "tags": {"highway": "residential"},
           "geometry": [{"lat": 45.0, "lon": 7.00008}, {"lat": 45.001, "lon": 7.00008}]}        # ~6 m beside the track
    assert surface.match_ways(shape, [cross, par]) == ["A"]
    far = dict(par, geometry=[{"lat": 45.0, "lon": 7.001}, {"lat": 45.001, "lon": 7.001}])
    assert surface.match_ways(shape, [far]) == [None]


def test_rate_limit_spacing(monkeypatch):
    monkeypatch.setattr(surface, "MIN_INTERVAL", 1.1)
    slept = []
    monkeypatch.setattr(surface, "_sleep", slept.append)
    monkeypatch.setattr(surface, "_send", fake_valhalla([(0, 4, "paved", "road")]))
    surface._last_request[0] = time.monotonic()
    surface.compute(*line(5))
    assert slept and 0.5 < slept[0] <= 1.1


# ---- store
def test_store_pending_timeout_and_columns(tmp_path):
    clock = [1000.0]
    st = store_mod.Store(str(tmp_path / "d"), clock=lambda: clock[0])
    _, dev = st.create_device()
    rid = st.add_route(dev, dict(main.make_route("", "r", SYN, 1000), surface_status="pending"))
    r = st.routes(dev, status=True)[0]
    assert r["surface_status"] == "pending" and "s" not in r
    assert st.routes(dev)[0]["sp"] == 1                         # the Edge is told the surface is on its way
    clock[0] += store_mod.PENDING_TIMEOUT + 1
    assert st.routes(dev, status=True)[0]["surface_status"] == "failed"
    assert "sp" not in st.routes(dev)[0]                        # timed out: no more polling
    st.set_surface(rid, "s1;A5", "ok")
    r = st.routes(dev, status=True)[0]
    assert r["s"] == "s1;A5" and r["surface_status"] == "ok" and "sp" not in r
    assert "surface_status" not in st.routes(dev)[0]
    st.set_surface(rid, "s1;A5", "failed")
    assert "s" not in st.routes(dev)[0]


def test_old_database_gets_surface_columns(tmp_path):
    import sqlite3
    d = tmp_path / "old"
    d.mkdir()
    db = sqlite3.connect(str(d / "app.db"))
    db.executescript(store_mod.SCHEMA)
    db.execute("INSERT INTO devices(id,token_hash,created,last_seen) VALUES(1,'h',1,%d)" % int(time.time()))
    db.execute("INSERT INTO routes VALUES('r1',1,'n',1,1,'p','e','t',%d)" % int(time.time()))
    db.commit()
    db.close()
    st = store_mod.Store(str(d))
    st2 = store_mod.Store(str(d))      # idempotent
    r = st2.routes(1, status=True)[0]
    assert r["id"] == "r1" and "s" not in r and "surface_status" not in r


# ---- background flow through the API
def test_upload_ok_sets_s_and_does_not_wait(monkeypatch):
    gate = threading.Event()
    inner = fake_valhalla([(0, 3, "paved_smooth", "road"), (3, 6, "gravel", "track")])

    def slow(url, body, ct, timeout):
        gate.wait(5)
        n = len(json.loads(body)["shape"])
        return 200, json.dumps(answer([(0, n - 1, "paved", "road")])).encode()
    monkeypatch.setattr(surface, "_send", slow)
    d, c = paired_browser()
    t0 = time.time()
    r = upload(c, open(DEMO, "rb").read())
    assert r.status_code == 201 and time.time() - t0 < 4          # returned while the task still waits on the "network"
    j = dev_routes(d).json()["routes"][0]
    assert "s" not in j and j["p"] and j["sp"] == 1                 # pending: the profile is there, the surface not yet
    assert surf_status(d) == "pending"
    gate.set()
    surface.wait_idle()
    j = dev_routes(d).json()["routes"][0]
    assert "sp" not in j
    assert j["s"].startswith("s1;A") and sum(n for _, n in surface.decode(j["s"])) == int(round(j["len"] / 10.0))
    assert surf_status(d) == "ok"


def test_upload_valhalla_down_uses_overpass(monkeypatch):
    def send(url, body, ct, timeout):
        if url == surface.VALHALLA_URL:
            return 500, b""
        q = urllib_unquote(body)
        assert "way[highway]" in q
        return 200, json.dumps({"elements": [{"type": "way", "tags": {"highway": "path"}, "geometry": [
            {"lat": 30.0, "lon": 0.0}, {"lat": 60.0, "lon": 20.0}]}]}).encode()
    monkeypatch.setattr(surface, "_send", send)
    d, c = paired_browser()
    upload(c, open(DEMO, "rb").read())
    surface.wait_idle()
    j = dev_routes(d).json()["routes"][0]
    assert j.get("s", "").startswith("s1;") or surf_status(d) == "failed"    # the fake way is far away: all U -> failed


def surf_status(d):
    st = main.get_store()
    return st.routes(st.device_by_token(d["token"]), status=True)[0]["surface_status"]


def urllib_unquote(body):
    import urllib.parse
    return urllib.parse.unquote(body.decode())


def test_upload_both_fail_marks_failed_and_keeps_profile():
    d, c = paired_browser()
    assert upload(c).status_code == 201
    surface.wait_idle()
    j = dev_routes(d).json()["routes"][0]
    assert "s" not in j and j["p"] and "sp" not in j
    assert surf_status(d) == "failed"


def test_pending_old_route_is_failed_in_page(monkeypatch):
    gate = threading.Event()
    monkeypatch.setattr(surface, "_send", lambda *a: (gate.wait(5), (500, b""))[1])
    d, c = paired_browser()
    upload(c)
    st = main.get_store()
    real = st.clock
    st.clock = lambda: real() + store_mod.PENDING_TIMEOUT + 5
    try:
        assert surf_status(d) == "failed"
    finally:
        st.clock = real
        gate.set()


def test_privacy_mentions_public_services():
    from test_server import client
    t = client().get("/privacy").text
    assert "FOSSGIS" in t and "Overpass" in t


# ---- reply budget with s
def _routes_with_s(n, slen):
    base = main.make_route("a", "N" * 60, SYN, 0)
    base.pop("c")   # these budget tests are about `s`; `c` is shed before `s` (see test_climbs.py)
    return [dict(base, id=str(i), changed=i, s="s1;" + ("A9R9" * 100)[:slen - 3]) for i in range(n)]


def test_budget_drops_s_of_older_routes_before_routes():
    rs = _routes_with_s(8, 300)
    kept = main.fit_routes(rs, 8, extra={"code": "ABC234"})
    assert len(main.dumps({"v": 1, "routes": kept, "code": "ABC234"}).encode()) <= main.MAX_RESPONSE
    base = main.fit_routes([{k: v for k, v in r.items() if k != "s"} for r in rs], 8, extra={"code": "ABC234"})
    assert len(kept) == len(base)                              # no route was lost because of s
    assert "s" in kept[0]                                       # the newest keeps it
    have = [("s" in r) for r in kept]
    assert have == sorted(have, reverse=True)                  # s is lost from the oldest backwards


def test_budget_keeps_s_when_it_fits():
    kept = main.fit_routes(_routes_with_s(2, 300), 8)
    assert len(kept) == 2 and all("s" in r for r in kept)


def test_budget_drops_newest_s_last():
    r = _routes_with_s(1, 300)
    kept = main.fit_routes(r, 8, cap=len(main.dumps({"v": 1, "routes": r}).encode()) - 1)
    assert len(kept) == 1 and "s" not in kept[0]
    assert "s" in r[0]                                          # the input is not modified


def test_budget_keeps_pending_mark_when_s_is_not_there():
    base = main.make_route("a", "N" * 60, SYN, 0)
    rs = [dict(base, id=str(i), changed=i, sp=1) for i in range(3)]
    kept = main.fit_routes(rs, 8, extra={"code": "ABC234"})
    assert len(kept) == 3 and all(r["sp"] == 1 for r in kept)
