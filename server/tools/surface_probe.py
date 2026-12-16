"""Manual probe (not run by the tests): ask the public Valhalla instance about a GPX and print the surface string.

Usage: python3 server/tools/surface_probe.py ../tools/testdata/demo.gpx   (use synthetic routes only, 1 request/s)
"""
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


if __name__ == "__main__":
    main(sys.argv[1])
