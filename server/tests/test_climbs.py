import os

import pytest

import gpxprofile as gp
import main
import store as store_mod
from test_server import SYN, dev_routes, paired_browser, upload

GOLDEN = "c1;50;BAAqCMJNOPRQPOM;EABQEEKLOGQSP"
GOLDEN_CLIMBS = [
    {"start_m": 3200, "len_m": 2100, "gain_m": 140, "max_pct": 9, "bins": [5, 6, 7, 9, 8, 7, 6, 4]},
    {"start_m": 12800, "len_m": 4000, "gain_m": 260, "max_pct": 10, "bins": [3, 6, -2, 8, 10, 7]},
]


def profile(segments, step=20.0):
    """Synthetic profile from (length_m, rise_m) segments, linear inside each; returns (xs, ys)."""
    xs, ys = [0.0], [100.0]
    for length, rise in segments:
        n = max(1, int(round(length / step)))
        for k in range(1, n + 1):
            xs.append(xs[-1] + length / n)
            ys.append(ys[-1] + rise / n)
    return xs, ys


def test_golden_decode_and_encode():
    assert gp.decode_climbs(GOLDEN) == GOLDEN_CLIMBS
    assert gp.encode_climbs(GOLDEN_CLIMBS, 30000) == GOLDEN


def test_empty_list_and_bad_version():
    assert gp.encode_climbs([], 30000) == "c1;50;"
    assert gp.decode_climbs("c1;50;") == []
    with pytest.raises(ValueError):
        gp.decode_climbs("c2;50;")


def test_unit_by_route_length():
    c = [GOLDEN_CLIMBS[0]]
    assert gp.encode_climbs(c, 204000).startswith("c1;50;")
    assert gp.encode_climbs(c, 204001).startswith("c1;100;")
    assert gp.encode_climbs(c, 409000).startswith("c1;100;")
    assert gp.encode_climbs(c, 409001).startswith("c1;200;")


def test_one_clean_climb():
    xs, ys = profile([(2000, 0), (2000, 160), (2000, -160)])
    cl = gp.find_climbs(xs, ys)
    assert len(cl) == 1
    c = cl[0]
    assert c["start_m"] == pytest.approx(2000, abs=20) and c["len_m"] == pytest.approx(2000, abs=20)
    assert c["gain_m"] == pytest.approx(160, abs=2) and c["max_pct"] == 8
    assert len(c["bins"]) == 8 and all(b == 8 for b in c["bins"])


def test_small_dip_stays_one_climb():
    xs, ys = profile([(1000, 80), (200, -8), (1000, 80)])    # 152 m net, dip 8 m
    cl = gp.find_climbs(xs, ys)
    assert len(cl) == 1 and cl[0]["gain_m"] == pytest.approx(152, abs=2)


def test_big_dip_splits():
    xs, ys = profile([(1500, 120), (400, -40), (1500, 120)])
    cl = gp.find_climbs(xs, ys)
    assert len(cl) == 2
    assert cl[0]["gain_m"] == pytest.approx(120, abs=2) and cl[1]["gain_m"] == pytest.approx(120, abs=2)


@pytest.mark.parametrize("length,rise", [(1500, 60), (400, 80), (3000, 75), (2000, 79)])
def test_too_small_climbs_dropped(length, rise):
    # 60 m of gain; 400 m long; 2.5 % average; 79 m of gain
    xs, ys = profile([(1000, 0), (length, rise), (1000, 0)])
    assert gp.find_climbs(xs, ys) == []


def test_flat_route():
    xs, ys = profile([(10000, 0)])
    assert gp.find_climbs(xs, ys) == []
    assert gp.encode_climbs(gp.find_climbs(xs, ys), xs[-1]) == "c1;50;"


def test_encoded_climbs_roundtrip_from_profile():
    xs, ys = profile([(3000, 0), (2100, 140), (500, -30), (4000, 260)])
    cl = gp.find_climbs(xs, ys)
    back = gp.decode_climbs(gp.encode_climbs(cl, xs[-1]))
    assert len(back) == len(cl) == 2
    for a, b in zip(cl, back):
        assert b["start_m"] == pytest.approx(a["start_m"], abs=25) and b["len_m"] == pytest.approx(a["len_m"], abs=25)
        assert b["bins"] == a["bins"] and b["max_pct"] == a["max_pct"]


def test_size_cap_drops_smallest_gain_first():
    many = [{"start_m": 1000 * i, "len_m": 2000, "gain_m": 100 + i, "max_pct": 6, "bins": [5] * 20} for i in range(1, 30)]
    s = gp.encode_climbs(many, 100000)
    assert len(s) <= gp.CLIMB_MAX_CHARS
    kept = gp.decode_climbs(s)
    assert 0 < len(kept) < 29
    assert [c["start_m"] for c in kept] == sorted(c["start_m"] for c in kept)          # route order kept
    assert min(c["gain_m"] for c in kept) > 100 + (29 - len(kept)) - 1                  # the weakest went first


def test_build_returns_climbs_string():
    _, info = gp.build(gp.parse_gpx(SYN))
    assert info["climbs"].startswith("c1;") and len(info["climbs"]) <= gp.CLIMB_MAX_CHARS
    gp.decode_climbs(info["climbs"])


# ---- server
def climbs_route(i, with_c=True):
    r = dict(main.make_route("", "N" * 60, SYN, 1000 + i))
    r["c"] = "c1;50;" + "BAAqCMJNOPRQPOM;" * 25 if with_c else None
    if not with_c:
        del r["c"]
    return dict(r, id=str(i))


def test_fit_routes_sheds_old_c_first_and_newest_keeps_c():
    rs = [climbs_route(i) for i in range(20)]
    for r in rs:
        r["s"] = "S" * 20
    kept = main.fit_routes(rs, 20)
    assert len(main.dumps({"v": 1, "routes": kept}).encode()) <= main.MAX_RESPONSE
    assert "c" in kept[0] and "s" in kept[0]
    # while a route still has `s`, no route may have lost `s` unless all older ones lost `c`
    lost_c = [i for i, r in enumerate(kept) if i and "c" not in r]
    assert lost_c
    for i, r in enumerate(kept):
        if i and "s" not in r:
            assert all("c" not in x for x in kept[1:])
    # sheds from the oldest side: any route with c is newer than every route without c (except the newest)
    flags = ["c" in r for r in kept[1:]]
    assert flags == sorted(flags, reverse=True)


def test_reply_contains_c_after_upload_and_old_routes_have_none():
    d, c = paired_browser()
    assert upload(c).status_code == 201
    st = main.get_store()
    dev = st.device_by_token(d["token"])
    old = main.make_route("", "old", SYN, 1)
    del old["c"]
    st.add_route(dev, old)
    by = {x["name"]: x for x in dev_routes(d).json()["routes"]}
    new = [r for n, r in by.items() if n != "old"][0]
    assert new["c"].startswith("c1;") and gp.decode_climbs(new["c"]) is not None
    assert "c" not in by["old"]


def test_climbs_column_is_added_to_an_existing_database(tmp_path):
    import sqlite3
    db = sqlite3.connect(str(tmp_path / "app.db"))
    db.executescript("CREATE TABLE routes(id TEXT PRIMARY KEY, device_id INTEGER, name TEXT, len INTEGER, asc INTEGER,"
                     " p TEXT, e TEXT, t TEXT, created INTEGER);")
    db.commit()
    db.close()
    store_mod.Store(str(tmp_path))
    db = sqlite3.connect(str(tmp_path / "app.db"))
    assert "climbs" in [r[1] for r in db.execute("PRAGMA table_info(routes)")]


def test_flat_lead_in_is_trimmed():
    xs, ys = profile([(1000, 0), (2000, 10), (3000, 180), (1000, -50)])    # 0.5 % approach, then 6 %
    (c,) = gp.find_climbs(xs, ys)
    assert c["start_m"] == pytest.approx(3000, abs=150) and c["len_m"] == pytest.approx(3000, abs=150)
    assert c["gain_m"] / c["len_m"] * 100 == pytest.approx(6, abs=0.3)


def test_flat_summit_plateau_is_trimmed():
    xs, ys = profile([(1000, 0), (3000, 180), (2000, 10), (1000, -50)])
    (c,) = gp.find_climbs(xs, ys)
    assert c["start_m"] == pytest.approx(1000, abs=150) and c["len_m"] == pytest.approx(3000, abs=150)
    assert c["gain_m"] / c["len_m"] * 100 == pytest.approx(6, abs=0.3)


def test_trim_then_keep_rule():
    # a real 400 m ramp hidden behind a long gentle approach is dropped once trimmed (too short)
    xs, ys = profile([(1000, 0), (3000, 12), (400, 40), (1000, -50)])
    assert gp.find_climbs(xs, ys) == []
