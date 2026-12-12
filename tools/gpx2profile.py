#!/usr/bin/env python3
"""Turn a route GPX (e.g. a Komoot or other planner export) into a compact ascent profile string for the Edge Unfucked fields.

Format (v1, ASCII): v1;<L metres>;<step metres>;<data>
  data = one value per step, N = ceil(L/step) values: the ascent (whole metres) gained inside that step.
  Value 0..62 -> one char of the alphabet A-Za-z0-9-_ (index = value).
  Value >= 63 -> '_' followed by two chars (value = hi*64 + lo, 0..4095).
Per-step values are differences of the rounded cumulative ascent, so rounding never accumulates drift.
The last step may be shorter than `step` (it ends at L).

Also builds the elevation shape (resource RouteElevation, "e1;<count>;<data>", 2 chars per sample) for the profile graphic.

Usage: python3 tools/gpx2profile.py route.gpx [--step 200] [--max-len 2000] [-o profile.txt] [--resource-xml f.xml]
Profile string goes to stdout, summary to stderr.
"""
import argparse
import os
import sys
import xml.etree.ElementTree as ET

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "server"))
from gpxprofile import *  # noqa: F401,F403,E402  (core lives in server/gpxprofile.py, shared with the server)
from gpxprofile import ASCENT_SCALE, DEFAULT_MAX_LEN, DEFAULT_STEP, build, parse_gpx  # noqa: E402


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("gpx")
    ap.add_argument("--step", type=int, default=DEFAULT_STEP, help="initial step in metres (auto-increased to fit)")
    ap.add_argument("--max-len", type=int, default=DEFAULT_MAX_LEN, help="max profile string length")
    ap.add_argument("--ascent-scale", type=float, default=ASCENT_SCALE, help="ascent calibration factor (default %(default)s)")
    ap.add_argument("-o", "--output", help="write profile string to this file")
    ap.add_argument("--resource-xml", help="write a Connect IQ strings resource (id RouteProfile) to this file")
    a = ap.parse_args(argv)
    try:
        profile, info = build(parse_gpx(a.gpx), a.step, a.max_len, a.ascent_scale)
    except (ValueError, ET.ParseError, OSError) as e:
        print("error: %s" % e, file=sys.stderr)
        return 1
    if a.output:
        with open(a.output, "w") as f:
            f.write(profile + "\n")
    if a.resource_xml:
        with open(a.resource_xml, "w") as f:
            f.write('<resources>\n    <string id="RouteProfile">%s</string>\n    <string id="RouteElevation">%s</string>\n'
                    '</resources>\n' % (profile, info["elevation"]))
    print(profile)
    print("length: %.2f km | total ascent: %d m | step: %d m | string length: %d chars"
          % (info["length_m"] / 1000, round(info["ascent_m"]), info["step"], info["string_len"]), file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
