"""Expected results for ProfileTest and SurfaceTest, made by the server code itself.

Run from the repo root: python3 android/test/golden.py <outfile>
"""
import glob
import json
import math
import random
import sys
import urllib.parse

sys.path.insert(0, "server")
import gpxprofile  # noqa: E402
import surface  # noqa: E402


def profile(pts):
    """route_from_pts of server/main.py (not imported: it needs FastAPI)."""
    try:
        p, i = gpxprofile.build(pts)
    except ValueError:
        return {"error": True, "noele": all(q[2] is None for q in pts)}
    return {"len": int(round(i["length_m"])), "asc": int(round(i["ascent_m"])), "p": p, "e": i["elevation"],
            "t": i["track"], "hi": i["hi"], "lo": i["lo"], "c": i["climbs"]}


def case(points, **kw):
    shape, cum = surface.prepare(points)
    return dict(kw, shape=shape, cum=cum, **profile(points))


def walk(rnd, length_m, spacing, lat, lon, style):
    """A random track: `style` is flat, rolling, steep or noisy."""
    pts, done, ele, grade, heading = [], 0.0, rnd.uniform(-20, 900), 0.0, rnd.uniform(0, 2 * math.pi)
    while done < length_m:
        pts.append((lat, lon, ele))
        d = spacing * rnd.uniform(0.3, 1.7)
        if rnd.random() < 0.15:
            heading += rnd.uniform(-1.6, 1.6)
        elif rnd.random() < 0.3:
            heading += rnd.uniform(-0.1, 0.1)
        if rnd.random() < 300.0 / max(length_m, 3000) + 0.03:
            grade = {"flat": 0.0, "rolling": rnd.uniform(-0.06, 0.06), "steep": rnd.uniform(-0.12, 0.18),
                     "noisy": rnd.uniform(-0.03, 0.05)}[style]
        lat += d * math.cos(heading) / 110574.0
        lon += d * math.sin(heading) / (111320.0 * math.cos(math.radians(lat)))
        ele += grade * d + (rnd.uniform(-2, 2) if style == "noisy" else 0.0)
        ele = min(3500.0, max(-150.0, ele))
        done += d
    pts.append((lat, lon, ele))
    return pts


def mess(rnd, pts):
    """Duplicates, near duplicates, missing and rounded elevations."""
    out = []
    missing = rnd.choice([0, 0, 0.1, 0.9])
    digits = rnd.choice([0, 1, 6])
    for lat, lon, ele in pts:
        ele = None if rnd.random() < missing else round(ele, digits)
        out.append((round(lat, 7), round(lon, 7), ele))
        if rnd.random() < 0.05:
            out.append(out[-1])
        if rnd.random() < 0.03:
            out.append((out[-1][0] + 1e-6, out[-1][1], ele))
    return out


def tracks():
    rnd = random.Random(20261226)
    places = [(43.26, -2.93), (-33.9, 151.2), (-34.6, -58.4), (64.1, -21.9), (0.001, -0.001), (-0.00002, 0.00003),
              (52.5, 13.4), (-54.8, -68.3)]
    for i in range(205):
        lat, lon = places[i % len(places)]
        if i < 4:
            length, spacing = [230000, 320000, 450000, 620000][i], 250.0
        elif i < 40:
            length, spacing = rnd.uniform(15000, 60000), rnd.uniform(40, 150)
        else:
            length, spacing = rnd.uniform(30, 12000), rnd.uniform(3, 90)
        style = ["flat", "rolling", "steep", "noisy"][i % 4] if i >= 4 else "steep"
        yield mess(rnd, walk(rnd, length, spacing, lat, lon, style))
    a, b = (43.0, -2.0), (43.01, -2.0)
    yield [a + (None,), b + (None,)]                                     # no elevation at all
    yield [a + (5.0,), a + (6.0,)]                                       # no length
    yield [a + (5.0,), b + (6.0,)]
    yield [a + (None,), b + (-0.5,)]
    yield [a + (100.0,), b + (5000.0,)]                                  # elevation out of range for "e1"
    yield [a + (0.0,), (48.0, 3.0, 0.0)]                                 # track deltas out of range
    yield [a + (0.5,), b + (1.5,), a + (2.5,), b + (3.5,), a + (-2.5,)]  # half-even


# ---- surface cases: a fake _send whose answers are stored for the Java test
SURFACES = ["paved_smooth", "paved", "paved_rough", "compacted", "gravel", "dirt", "path", "Gravel", "impassable", None]
USES = ["road", "path", "footway", "cycleway", "mountain_bike", None]
TAGS = [{"highway": h} for h in ("primary", "residential", "track", "path", "footway", "cycleway", "pedestrian",
                                 "bridleway", "proposed", "service")] + [
    {"highway": "track", "surface": s} for s in ("asphalt", "concrete", "sett", "fine_gravel", "mud", "odd")] + [
    {"highway": "track", "tracktype": "grade1"}, {"highway": "track", "tracktype": "grade4"},
    {"highway": "track", "mtb:scale": "1"}, {"highway": "track", "bicycle": "no"}, {"highway": "track", "mtb:scale": ""},
    {"highway": "footway", "footway": "sidewalk"}, {"highway": "primary", "smoothness": "bad"},
    {"highway": "residential", "surface": "asphalt", "smoothness": "horrible"}, {"surface": "concrete"}]


def answer(rnd, n, pieces):
    """Edges and matched_points for n points: `pieces` = [(first point, last point, edge or None)]; None = a gap. An edge
    may cover only a part of its points' stretch, its shape indices count Valhalla's own geometry (not ours)."""
    edges, matched = [], [{"type": "unmatched"} for _ in range(n)]
    for i, j, e in pieces:
        if e is None:
            continue
        k = len(edges)
        e.update(begin_shape_index=7 * i, end_shape_index=7 * j, length=round(0.12 * (j - i) * rnd.uniform(0.5, 1.5), 3))
        edges.append(e)
        for p in range(i, min(j, n - 1) + 1):
            matched[p] = {"type": rnd.choice(["matched", "interpolated"]), "edge_index": k,
                          "distance_along_edge": round((p - i) / float(j - i), 5)}
    return {"edges": edges, "matched_points": matched}


def valhalla_answer(rnd, n, step):
    pieces, i = [], 0
    while i < n - 1:
        j = i + rnd.randint(1, step)
        e = None
        if rnd.random() > 0.08:                                          # some gaps
            e = {}
            s, u = rnd.choice(SURFACES), rnd.choice(USES)
            if s:
                e["surface"] = s
            if u:
                e["use"] = u
        pieces.append((i, j, e))
        i = j
    res = answer(rnd, n, pieces)
    if rnd.random() < 0.3:                                               # short edges inside one stretch of our points
        k = rnd.randrange(len(res["edges"]) or 1)
        res["edges"].insert(k, {"surface": rnd.choice(["gravel", "dirt"]), "length": round(rnd.uniform(0.01, 0.3), 3)})
        for m in res["matched_points"]:
            if m.get("edge_index", -1) >= k:
                m["edge_index"] += 1
    if rnd.random() < 0.1 and res["matched_points"]:
        res["matched_points"][rnd.randrange(n)]["edge_index"] = 18446744073709551615
    return res


def overpass_answer(rnd, shape, box):
    south, west, north, east = box
    near = [p for p in shape if south <= p[0] <= north and west <= p[1] <= east]
    elements, i = [{"type": "node", "lat": south, "lon": west}], 0

    def way(points, off_lat=0.0, off_lon=0.0, tags=None):
        elements.append({"type": "way", "tags": tags if tags is not None else rnd.choice(TAGS),
                         "geometry": [{"lat": round(a + off_lat, 7), "lon": round(b + off_lon, 7)} for a, b in points]})

    while i < len(near) - 1:
        j = i + rnd.randint(1, 12)
        part = near[i:j + 1]
        if len(part) >= 2 and rnd.random() > 0.1:
            way(part, rnd.uniform(-2e-4, 2e-4), rnd.uniform(-2e-4, 2e-4))
            if rnd.random() < 0.3:
                way(part, rnd.uniform(-1e-4, 1e-4), rnd.uniform(-1e-4, 1e-4))
            if rnd.random() < 0.2:
                way(part)
                way(part)                                                # a tie: the first one wins
            a = part[0]
            way([(a[0] - 0.002, a[1] - 0.002), (a[0] + 0.002, a[1] + 0.002)])   # crossing
        i = j
    if near:
        way([near[0], (near[0][0] + 1.0, near[0][1] + 1.0)])             # a very long way
        way(near[:1])                                                    # one point: ignored
    return {"elements": elements}


def surface_case(name, mode, pts, seed):
    rnd, calls = random.Random(seed), []
    shape, _ = surface.prepare(pts)

    def send(url, body, content_type, timeout):
        valhalla = url == surface.VALHALLA_URL
        status, data = 200, None
        how = mode
        if mode == "mixed":
            how = rnd.choice(["ok", "ok", "fail400", "fail500", "network", "429", "badjson", "noedges", "overpass"])
        if how == "down" or (how == "network" and rnd.random() < 0.8):
            status = 0
        elif how in ("fail400",) and valhalla:
            status = 400
        elif how in ("fail500", "429", "overpass") and valhalla:
            status = 429 if how == "429" else 503
        elif how == "badjson" and valhalla:
            data = "<html>"
        elif how == "noedges" and valhalla:
            data = json.dumps({"edges": []})
        elif how == "nothing":
            data = json.dumps({"elements": []} if not valhalla else {})
        elif valhalla:
            n = len(json.loads(body)["shape"])
            data = json.dumps(valhalla_answer(rnd, n, 1 if how in ("short", "allu") else 6))
            if how == "short":
                data = json.dumps(answer(rnd, n, [(i, i + 1, {"surface": ["paved", "gravel", "dirt"][i % 3]}) for i in range(n - 1)]))
            if how == "allu":
                data = json.dumps(answer(rnd, n, [(0, n - 1, {})]))
        else:
            q = urllib.parse.unquote(body.decode()[5:])
            box = [float(v) for v in q.split("way[highway](")[1].split(")")[0].split(",")]
            data = json.dumps(overpass_answer(rnd, shape, box))
        calls.append({"url": url, "type": content_type, "body": body.decode(), "status": status, "resp": data or ""})
        if status == 0:
            raise OSError("down")
        return status, (data or "").encode()

    sleeps = []
    surface._send, surface._sleep = send, sleeps.append
    result = surface.compute(*surface.prepare(pts))[0]
    return {"name": name, "pts": pts, "calls": calls, "result": result, "backoff": [s for s in sleeps if s >= 2]}


def surface_cases():
    rnd = random.Random(7)

    def track(km, lat=43.26, lon=-2.93, spacing=60.0):
        return walk(rnd, km * 1000, spacing, lat, lon, "rolling")

    out = []
    for mode in ("ok", "fail400", "fail500", "429", "network", "badjson", "noedges", "down", "nothing", "allu"):
        out.append(surface_case(mode, mode, track(6), len(out)))
    for k, place in enumerate([(-33.9, 151.2), (0.0, 0.0), (-0.00001, -0.00002), (64.1, -21.9)]):
        out.append(surface_case("ok-place%d" % k, "ok", track(8, *place), 100 + k))
        out.append(surface_case("overpass-place%d" % k, "fail400", track(8, *place), 200 + k))
    out.append(surface_case("short runs", "short", track(30, spacing=130.0), 1))
    out.append(surface_case("long valhalla", "ok", track(130), 2))
    out.append(surface_case("long overpass", "fail400", track(45), 3))
    out.append(surface_case("long mixed", "mixed", track(260, spacing=130.0), 4))
    for k in range(20):
        out.append(surface_case("mixed%d" % k, "mixed", track(rnd.uniform(0.2, 30)), 300 + k))
    out.append(surface_case("one point", "ok", [(43.0, -2.0, 1.0), (43.0, -2.0, 1.0)], 5))
    return out


def main(path):
    gpx = []
    for f in sorted(glob.glob("tools/testdata/*.gpx")):
        gpx.append(case(gpxprofile.parse_gpx(f), path=f))
    data = {"gpx": gpx, "tracks": [case(p, pts=p) for p in tracks()], "surface": surface_cases()}
    with open(path, "w") as out:
        json.dump(data, out)


if __name__ == "__main__":
    main(sys.argv[1])
