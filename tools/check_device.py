#!/usr/bin/env python3
"""Which build of our apps is installed on the Edge?

Reads Garmin/Apps/OUT.BIN (protobuf-like list of the installed apps; copy it from the mounted Edge or pass a path) and
compares the installed size of our three apps with the local builds in bin/ and release/. The Edge rewrites the file
when USB is connected, so it shows the state after the last restart / unplug, not the live one.

Usage: check_device.py [OUT.BIN] [--root DIR]
Without a path the file is looked up on the MTP mount (gvfs). Exit code 0 even for an old build (it is information).
"""
import argparse
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APPS = ["route", "heart", "daylight"]  # file names: EdgeUnfucked-<Name>.prg


def varint(buf, pos):
    """(value, new_pos) of a varint at pos; ValueError when truncated or longer than 10 bytes."""
    val = 0
    for i in range(10):
        if pos >= len(buf):
            raise ValueError("truncated varint")
        b = buf[pos]
        pos += 1
        val |= (b & 0x7F) << (7 * i)
        if not b & 0x80:
            return val, pos
    raise ValueError("varint too long")


def fields(buf):
    """Fields of one protobuf-like message as [(number, value)]: bytes for length-delimited, int for varints;
    fixed-size fields are skipped. Raises ValueError on malformed input."""
    out, pos = [], 0
    while pos < len(buf):
        tag, pos = varint(buf, pos)
        num, wt = tag >> 3, tag & 7
        if num == 0:
            raise ValueError("field number 0")
        if wt == 0:
            v, pos = varint(buf, pos)
            out.append((num, v))
        elif wt == 2:
            n, pos = varint(buf, pos)
            if pos + n > len(buf):
                raise ValueError("length beyond the data")
            out.append((num, bytes(buf[pos:pos + n])))
            pos += n
        elif wt == 1 or wt == 5:
            pos += 8 if wt == 1 else 4
            if pos > len(buf):
                raise ValueError("truncated fixed field")
        else:
            raise ValueError("unsupported wire type %d" % wt)
    return out


def parse_apps(data):
    """{uuid hex: {"title", "file", "size"}} from OUT.BIN bytes. An app entry is a message that holds a 16-byte field 1
    (the UUID); size is field 7 (varint), title field 3, file name field 6. Malformed parts are skipped, never raised."""
    apps = {}

    def walk(buf, depth):
        try:
            fs = fields(buf)
        except ValueError:
            return
        ids = [v for n, v in fs if n == 1 and isinstance(v, bytes) and len(v) == 16]
        if ids:
            def text(num):
                for n, v in fs:
                    if n == num and isinstance(v, bytes):
                        return v.decode("utf-8", "replace")
                return None
            size = next((v for n, v in fs if n == 7 and isinstance(v, int)), None)
            apps[ids[0].hex()] = {"title": text(3), "file": text(6), "size": size}
            return
        if depth < 3:
            for n, v in fs:
                if isinstance(v, bytes) and len(v) > 16:
                    walk(v, depth + 1)

    walk(bytes(data), 0)
    return apps


def manifest_ids(root):
    """{name: uuid hex} of our apps from the manifests."""
    ids = {}
    for name in APPS:
        path = os.path.join(root, "app", "devices", "edge1050", "manifest-%s.xml" % name)
        try:
            with open(path, encoding="utf-8") as f:
                m = re.search(r'<iq:application[^>]*\sid="([0-9a-fA-F-]{36})"', f.read())
        except OSError:
            m = None
        if m:
            ids[name] = m.group(1).replace("-", "").lower()
    return ids


def local_sizes(root):
    """[(label, size)] of the local builds: bin/*.prg (not demo, not test) and release/*.prg."""
    out = []
    for folder in ("bin", "release"):
        for p in sorted(glob.glob(os.path.join(root, folder, "EdgeUnfucked-*.prg"))):
            out.append(("%s/%s" % (folder, os.path.basename(p)), os.path.getsize(p)))
    return out


def report(apps, ids, builds):
    """Lines of the report: per app installed size and which local build it equals."""
    lines = []
    for name in APPS:
        uid = ids.get(name)
        info = apps.get(uid) if uid else None
        label = name.capitalize()
        if info is None or info["size"] is None:
            lines.append("%-9s not installed (or not in the list)" % label)
            continue
        size = info["size"]
        same = [b for b, s in builds if s == size and os.path.basename(b).lower() == "edgeunfucked-%s.prg" % name]
        if same:
            lines.append("%-9s %8d bytes  = %s" % (label, size, ", ".join(same)))
        else:
            lines.append("%-9s %8d bytes  OLD / unknown build (matches no local build)" % (label, size))
    return lines


def find_default():
    hits = glob.glob("/run/user/%d/gvfs/mtp:host=*/*/Garmin/Apps/OUT.BIN" % os.getuid())
    return hits[0] if hits else None


def main(argv):
    ap = argparse.ArgumentParser(description="Which build of our apps is installed on the Edge?")
    ap.add_argument("out_bin", nargs="?", help="path of OUT.BIN (default: the mounted Edge)")
    ap.add_argument("--root", default=ROOT, help="repository root (default: this checkout)")
    a = ap.parse_args(argv)
    root = a.root
    path = a.out_bin or find_default()
    if not path:
        print("No OUT.BIN given and the Edge is not mounted (open it once in the file manager).", file=sys.stderr)
        return 1
    try:
        with open(path, "rb") as f:
            data = f.read()
    except OSError as e:
        print("Cannot read %s: %s" % (path, e), file=sys.stderr)
        return 1
    apps = parse_apps(data)
    if not apps:
        print("No apps found in %s (not an OUT.BIN?)" % path, file=sys.stderr)
        return 1
    print("Installed size per app, from OUT.BIN. The Edge rewrites it when USB is connected, so this is the state after")
    print("the last restart / unplug, not the live one.")
    for line in report(apps, manifest_ids(root), local_sizes(root)):
        print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
