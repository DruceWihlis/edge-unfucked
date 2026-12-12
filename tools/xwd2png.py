#!/usr/bin/env python3
"""Convert an `xwd` screenshot (32 bpp BGRX or 16 bpp RGB565, as from Xvfb) to PNG, optionally cropped.
Usage: xwd2png.py in.xwd out.png [x y w h]   (needs Pillow)"""
import struct
import sys
from PIL import Image


def main(a):
    data = open(a[1], "rb").read()
    hdr = struct.unpack(">25I", data[:100])
    hsize, w, h, bpp, bpl, ncol = hdr[0], hdr[4], hdr[5], hdr[11], hdr[12], hdr[19]
    pix = data[hsize + ncol * 12:hsize + ncol * 12 + bpl * h]
    if bpp == 32:
        img = Image.frombuffer("RGB", (w, h), pix, "raw", "BGRX", bpl, 1)
    elif bpp == 24:
        img = Image.frombuffer("RGB", (w, h), pix, "raw", "BGR", bpl, 1)
    elif bpp == 16:  # RGB565 little-endian (Xvfb depth 16)
        img = Image.frombuffer("RGB", (w, h), pix, "raw", "BGR;16", bpl, 1)
    else:
        raise SystemExit("unsupported bits per pixel: %d" % bpp)
    if len(a) >= 7:
        x, y, cw, ch = map(int, a[3:7])
        img = img.crop((x, y, x + cw, y + ch))
    img.save(a[2])


if __name__ == "__main__":
    main(sys.argv)
