#!/usr/bin/env python3
"""Check a release build: expected https server URL, no baked route, no demo code, no local paths. Prints only OK / what is wrong.

Usage: release_check.py <ServerConfig.mc> <route_profile.xml> <prg>...
"""
import re
import sys


def main(argv):
    cfg, res, prgs = argv[1], argv[2], argv[3:]
    problems = []
    src = open(cfg, encoding="utf-8").read()
    if not re.search(r'const URL = "https://[^"]+";', src):
        problems.append("ServerConfig has no https URL")
    r = open(res, encoding="utf-8").read()
    if '<string id="RouteProfile">none</string>' not in r or '<string id="RouteElevation">none</string>' not in r:
        problems.append("a route is baked in")
    if not prgs:
        problems.append("no .prg files")
    for p in prgs:
        data = open(p, "rb").read()
        if b"DemoRide" in data or b"DemoSetup" in data:
            problems.append("%s contains demo code" % p.rsplit("/", 1)[-1])
        if b"/home/" in data or b"/Users/" in data:
            problems.append("%s contains local file paths (build with -r)" % p.rsplit("/", 1)[-1])
    if problems:
        print("release check FAILED: " + "; ".join(problems), file=sys.stderr)
        return 1
    print("release check OK: %d files, https URL set, no baked route, no demo code" % len(prgs))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
