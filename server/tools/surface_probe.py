"""Manual probe (not run by the tests): ask the public Valhalla instance about a GPX and print the surface string.

Usage: python3 server/tools/surface_probe.py ../tools/testdata/demo.gpx   (1 request/s)
       python3 server/tools/surface_probe.py ride.gpx 21.5 23      why is km 21.5 to 23 what it is? Per road: what Valhalla
                                                                   says, and the raw OSM tags (Overpass). "ASSUMED" = the road
                                                                   has no surface tag, asphalt is only a guess.
Real rides stay on your computer: never commit the GPX or this output (it holds positions).
"""
import json
import os
import sys
import time

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import gpxprofile  # noqa: E402
import surface  # noqa: E402


def main(path):
    pts = gpxprofile.parse_gpx(path)
    shape, cum = surface.prepare(pts)
    print("points: %d -> %d, length %.1f km, chunks %s" % (len(pts), len(shape), cum[-1] / 1000, surface.chunk_ranges(len(shape))))
    t0 = time.time()
    s, status = surface.compute(shape, cum)
    print("status: %s, time: %.1f s" % (status, time.time() - t0))
    if s:
        print("string (%d bytes): %s" % (len(s), s))
        tot = {}
        for c, n in surface.decode(s):
            tot[c] = tot.get(c, 0) + n
        print("share:", {c: "%.0f%%" % (100.0 * n / sum(tot.values())) for c, n in sorted(tot.items())})


def why(path, km_a, km_b):
    """One line per road between the two km: length, our letter, Valhalla's view, the OSM way and its tags."""
    shape, cum = surface.prepare(gpxprofile.parse_gpx(path))
    idx = [i for i, d in enumerate(cum) if km_a * 1000 - 150 <= d <= km_b * 1000 + 150]
    part = shape[idx[0]:idx[-1] + 1]
    req = {"shape": [{"lat": round(a, 6), "lon": round(b, 6)} for a, b in part], "costing": "bicycle", "shape_match": "map_snap",
           "filters": {"action": "include", "attributes": ["edge.surface", "edge.use", "edge.road_class", "edge.length", "edge.way_id"]}}
    edges = surface.request_json(surface.VALHALLA_URL, json.dumps(req).encode(), "application/json").get("edges") or []
    runs = []
    for e in edges:
        k = (e.get("way_id"), e.get("surface"), e.get("use"), e.get("road_class"))
        if runs and runs[-1][0] == k:
            runs[-1][1] += e.get("length") or 0
        else:
            runs.append([k, e.get("length") or 0])
    ids = sorted({k[0] for k, _ in runs if k[0]})
    tags = {}
    if ids:
        q = "[out:json][timeout:60];way(id:%s);out tags;" % ",".join(map(str, ids))
        body = ("data=" + surface.urllib.parse.quote(q)).encode()
        for el in surface.request_json(surface.OVERPASS_URL, body, "application/x-www-form-urlencoded").get("elements") or []:
            tags[el["id"]] = el.get("tags") or {}
    for (way, s, u, rc), km in runs:
        t = tags.get(way, {})
        c = surface.valhalla_category(s, u)
        flag = "  ASSUMED" if c == "A" and "surface" not in t else ""
        raw = " ".join("%s=%s" % (n, t[n]) for n in ("highway", "surface", "tracktype", "smoothness") if n in t)
        print("%5.2f km  %s (OSM tags: %s)  valhalla %s/%s/%s  way %s  %s%s" % (km, c, surface.osm_category(t) if t else "?", s, u, rc, way, raw, flag))


if __name__ == "__main__":
    if len(sys.argv) > 3:
        why(sys.argv[1], float(sys.argv[2]), float(sys.argv[3]))
    else:
        main(sys.argv[1])
