#!/usr/bin/env python3
"""Generate deterministic synthetic GPX routes into tools/testdata/ (no real route data is kept in the repo).

synthetic_40km.gpx: ~40 km winding gravel loop, two big climbs, rolling bumps, noisy elevation (+-1.5 m, like a
barometer/DEM export) and uneven point spacing. The noise-free ("true") ascent is written into the GPX metadata.
demo.gpx: ~47 km / ~900 m fictional ride starting in central Girona, several climbs and one main climb. It is the
default route of demo builds (make demo-*). flat_70km.gpx: a river-valley road with 40 m between its lowest and highest point, no climb. Deterministic: same file on every run.
"""
import math
import os
import random

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "testdata")


def true_elevation(km):
    e = 180.0
    e += 230 * smoothstep(km, 7, 13) - 230 * smoothstep(km, 15, 19)      # climb 1 (+230), descent
    e += 150 * smoothstep(km, 24, 28.5) - 90 * smoothstep(km, 31, 34)    # climb 2 (+150), partial descent
    e += 6 * math.sin(km * 2.1) + 4 * math.sin(km * 5.3)                  # rolling bumps
    return e


def smoothstep(x, a, b):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def demo_elevation(km):
    e = 100.0
    e += 110 * smoothstep(km, 3.5, 6.5) - 60 * smoothstep(km, 7.5, 10)       # warm-up climb
    e += 80 * smoothstep(km, 11.5, 14) - 70 * smoothstep(km, 15, 17)          # second climb
    e += 400 * smoothstep(km, 19, 28.5) - 330 * smoothstep(km, 30, 35)        # main climb (+400 m in 9.5 km)
    e += 120 * smoothstep(km, 36, 39) - 100 * smoothstep(km, 40, 42.5)        # late climb
    e += 70 * smoothstep(km, 43, 45) - 80 * smoothstep(km, 45.5, 47)          # last bump, drop to the finish
    e += 3 * math.sin(km * 2.3) + 2 * math.sin(km * 6.1)                      # rolling bumps
    return e


def valley_elevation(km):
    t = 2 * math.pi * km / 70
    e = 24 + 13 * math.sin(t * 1.1 - 1.26) + 5 * math.sin(t * 6.3 + 1) + 2.2 * math.sin(t * 17 + 2) + math.sin(t * 41)
    for at, h in ((9.2, 6), (22.6, 7), (41.5, -5), (58.3, 7)):                # bridges and an underpass
        e += h * math.exp(-((km - at) / 0.17) ** 2)
    return e


def write(name, points, comment):
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, name), "w") as f:
        f.write('<?xml version="1.0" encoding="UTF-8"?>\n')
        f.write('<gpx version="1.1" creator="gen_test_gpx.py" xmlns="http://www.topografix.com/GPX/1/1">\n')
        f.write("  <metadata><name>%s</name><desc>%s</desc></metadata>\n  <trk><name>%s</name><trkseg>\n" % (name, comment, name))
        for lat, lon, ele in points:
            f.write('    <trkpt lat="%.6f" lon="%.6f"><ele>%.1f</ele></trkpt>\n' % (lat, lon, ele))
        f.write("  </trkseg></trk>\n</gpx>\n")


def route(total_km, elev_fn, noise, seed, start=(52.0, 13.0)):
    rnd = random.Random(seed)
    lat, lon = start
    heading, dist, pts = 0.3, 0.0, []
    truth, clean = 0.0, []
    while dist <= total_km * 1000:
        heading += rnd.gauss(0, 0.04) + 0.012 * math.sin(dist / 3000)
        step = rnd.uniform(8, 35)
        dist += step
        lat += step * math.cos(heading) / 111195.0
        lon += step * math.sin(heading) / (111195.0 * math.cos(math.radians(lat)))
        e = elev_fn(dist / 1000)
        clean.append(e)
        pts.append((lat, lon, e + rnd.gauss(0, noise)))
    return pts, clean


def clean_ascent(clean, thr=1.0):
    ref, asc = clean[0], 0.0
    for e in clean[1:]:
        if e > ref:
            asc += e - ref
        ref = e
    return asc


def main():
    pts, clean = route(40, true_elevation, 1.5, 42)
    write("synthetic_40km.gpx", pts,
          "Synthetic route, noise-free ascent approx %d m (two climbs + rolling bumps)" % round(clean_ascent(clean)))
    pts, clean = route(20, lambda km: 100.0, 0.0, 1)
    write("flat_20km.gpx", pts, "Synthetic perfectly flat route, ascent 0 m")
    pts, clean = route(25, lambda km: 100 + 8 * km, 0.0, 2)
    write("single_climb_25km.gpx", pts, "Synthetic steady climb: +200 m over 25 km")
    pts, clean = route(47, demo_elevation, 0.5, 7, start=(41.98, 2.82))
    write("demo.gpx", pts,
          "Synthetic demo ride, noise-free ascent approx %d m (fictional line, not a real route)" % round(clean_ascent(clean)))
    pts, clean = route(70, valley_elevation, 0.0, 3)
    write("flat_70km.gpx", pts[::3], "Synthetic valley road, 40 m between the lowest and the highest point, no climb")
    print("done")


if __name__ == "__main__":
    main()
