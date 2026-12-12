#!/usr/bin/env python3
"""Check a release build: no owner token, no baked route, no demo code. Prints only OK / what is wrong, never a value.

Usage: release_check.py <ServerConfig.mc> <route_profile.xml> <prg>...
The owner token is looked up in the personal config files (~/.garmin/*-server.json); the .prg files must not contain it.
"""
import glob
import json
import os
import re
import sys


def owner_tokens():
    out = []
    for path in glob.glob(os.path.expanduser("~/.garmin/*-server.json")):
        try:
            with open(path, encoding="utf-8") as f:
                t = str(json.load(f).get("token", "")).strip()
        except (OSError, ValueError, AttributeError):
            continue
        if t:
            out.append(t.encode("utf-8"))
    return out


def main(argv):
    cfg, res, prgs = argv[1], argv[2], argv[3:]
    problems = []
    src = open(cfg, encoding="utf-8").read()
    if not re.search(r'const TOKEN = "";', src):
        problems.append("ServerConfig has a token")
    if not re.search(r'const URL = "https://[^"]+";', src):
        problems.append("ServerConfig has no https URL")
    r = open(res, encoding="utf-8").read()
    if '<string id="RouteProfile">none</string>' not in r or '<string id="RouteElevation">none</string>' not in r:
        problems.append("a route is baked in")
    toks = owner_tokens()
    if not prgs:
        problems.append("no .prg files")
    for p in prgs:
        data = open(p, "rb").read()
        if any(t in data for t in toks):
            problems.append("%s contains the owner token" % os.path.basename(p))
        if b"DemoRide" in data or b"DemoSetup" in data:
            problems.append("%s contains demo code" % os.path.basename(p))
    if problems:
        print("release check FAILED: " + "; ".join(problems), file=sys.stderr)
        return 1
    print("release check OK: %d files, %d owner token(s) searched, none found; no baked route; no demo code"
          % (len(prgs), len(toks)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
