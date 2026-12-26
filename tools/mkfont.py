#!/usr/bin/env python3
"""Render Barlow / Barlow Condensed (OFL, app/fonts-src/) into Connect IQ BMFont files (.fnt text + 8-bit .png)
in app/devices/edge1050/resources/fonts/. Minimal charset per font (graphics pool is small). Anti-aliased (antialias="true" in fonts.xml).

Metrics follow the TTF (ascent/descent), so the drawing code can place text by baseline:
  drawText y = baseline - ascent, ascent = Dc.getFontAscent(font).
Usage: python3 tools/mkfont.py [name ...]   (needs Pillow; with names only those fonts are rendered)
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "app", "fonts-src")
OUT = os.path.join(HERE, "..", "app", "devices", "edge1050", "resources", "fonts")
COND = "BarlowCondensed-Bold.ttf"
BARL = "Barlow-Bold.ttf"
NUM = "0123456789:.-"
ASCII = "".join(chr(c) for c in range(32, 127)) + "·~—…"

# name, ttf, size px , charset, tracking (px added to every advance)
FONTS = [
    ("n128", COND, 128, NUM, -1),
    ("n108", COND, 108, NUM, -1),
    ("n120", COND, 120, NUM, -1),   # Daylight full screen: sun left
    ("n88", COND, 88, NUM + "%", -1),   # Daylight: finish / battery values
    ("n40", COND, 40, NUM, 0),          # Daylight: the four sun times
    ("n84", COND, 84, NUM + "%", -1),   # "%" for the battery level on Daylight
    ("n72", COND, 72, NUM, -1),
    ("n60", COND, 60, "".join(sorted(set("PunchyThresholdTempoRecoveryEnduranceride —"))), 0),
    ("n52", COND, 52, "Z" + NUM, 0),   # Heart zone code + Daylight avg / max
    ("t60", COND, 60, NUM, -1),
    ("t52", COND, 52, NUM, 0),
    ("n32", COND, 32, NUM, 0),
    ("n36", COND, 36, "0123456789hm—: °%–·-.", 0),   # "." for the climbs list
    ("n28", COND, 28, NUM + "–°", 0),   # status row: today's low-high (minus = "-" as formatted by the code)
    ("t20", COND, 20, "0123456789-°", 0),   # status row: low / high as a small column when the row is too wide
    ("u44", COND, 44, "kmbp~hin", 0),
    ("l23", BARL, 23, ASCII, 0),
    ("l17", BARL, 17, ASCII, 0),   # Daylight: sun-time labels
    ("l19", BARL, 19, ASCII, 0),   # Daylight halves: "ESTIMATED FINISH" next to the battery block
    ("s22", BARL, 22, ASCII, 0),
    ("q84", COND, 84, "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", 3),   # setup screen: pairing code (letters + digits)
    ("b32", BARL, 32, "".join(sorted(set("Scan and add your GPX Enter this code on the site"))), 0),   # setup screen: the title
    ("b40", BARL, 40, "SkipDone", 1),                                   # setup screen: the Skip and Done buttons
    ("b40r", BARL, 40, "0123456789~<> " + "".join(sorted(set("lightheavyrainnowtodrynoforecast"))), 0),   # RAIN screen: the headline
]


def render(name, ttf, size, chars, tracking):
    font = ImageFont.truetype(os.path.join(SRC, ttf), size)
    ascent, descent = font.getmetrics()
    glyphs = []
    for ch in chars:
        l, t, r, b = font.getbbox(ch, anchor="ls")
        w, h = max(0, r - l), max(0, b - t)
        if ch not in " " and (w == 0 or h == 0):
            raise SystemExit("%s: glyph %r missing in %s" % (name, ch, ttf))
        img = Image.new("L", (max(w, 1), max(h, 1)), 0)
        if w and h:
            ImageDraw.Draw(img).text((-l, -t), ch, font=font, fill=255, anchor="ls")
        glyphs.append((ch, img, l, ascent + t, int(round(font.getlength(ch))) + tracking))
    atlas_w = 512 if size < 100 else 1024
    x = y = rowh = 0
    pos = []
    for ch, img, *_ in glyphs:
        if x + img.width + 2 > atlas_w:
            x, y, rowh = 0, y + rowh + 2, 0
        pos.append((x, y))
        x += img.width + 2
        rowh = max(rowh, img.height)
    atlas_h = 1
    while atlas_h < y + rowh + 1:
        atlas_h *= 2
    atlas = Image.new("L", (atlas_w, atlas_h), 0)
    lines = ['info face="%s" size=-%d bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 '
             'padding=0,0,0,0 spacing=1,1 outline=0' % (ttf.split(".")[0], size),
             "common lineHeight=%d base=%d scaleW=%d scaleH=%d pages=1 packed=0 alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0"
             % (ascent + descent, ascent, atlas_w, atlas_h),
             'page id=0 file="%s_0.png"' % name, "chars count=%d" % len(glyphs)]
    for (ch, img, xo, yo, adv), (px, py) in zip(glyphs, pos):
        atlas.paste(img, (px, py))
        w, h = (0, 0) if ch == " " else img.size
        lines.append("char id=%d   x=%d     y=%d     width=%d    height=%d    xoffset=%d     yoffset=%d    xadvance=%d    page=0  chnl=15"
                     % (ord(ch), px, py, w, h, xo, yo, adv))
    os.makedirs(OUT, exist_ok=True)
    atlas.save(os.path.join(OUT, name + "_0.png"))
    with open(os.path.join(OUT, name + ".fnt"), "w") as f:
        f.write("\n".join(lines) + "\n")
    print("%-5s %3dpx ascent=%d descent=%d glyphs=%d atlas=%dx%d" % (name, size, ascent, descent, len(glyphs), atlas_w, atlas_h))


if __name__ == "__main__":
    only = sys.argv[1:]
    for spec in FONTS:
        if not only or spec[0] in only:
            render(*spec)
