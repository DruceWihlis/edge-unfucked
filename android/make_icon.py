#!/usr/bin/env python3
"""The "99%" icon out of Barlow Condensed Bold: res/drawable/icon_99.xml (launcher) and app/icons/battery.svg (the set of the store
icons). Both are committed; run again only to change them. Needs fonttools: python3 android/make_icon.py"""
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen

ROOT = Path(__file__).resolve().parents[1]
FONT = TTFont(ROOT / "app/fonts-src/BarlowCondensed-Bold.ttf")
ORANGE, INK = "#ff8f1f", "#07090c"


def draw(s, pen_for):
    """Draws the string in font units into the pen that pen_for(x offset) returns."""
    glyphs, cmap, x = FONT.getGlyphSet(), FONT.getBestCmap(), 0
    for ch in s:
        g = glyphs[cmap[ord(ch)]]
        g.draw(pen_for(x))
        x += g.width


def path(s, left, top, width, height):
    """SVG path data of the string with its ink stretched to the box."""
    glyphs = FONT.getGlyphSet()
    bounds = BoundsPen(glyphs)
    draw(s, lambda x: TransformPen(bounds, (1, 0, 0, 1, x, 0)))
    x0, y0, x1, y1 = bounds.bounds
    sx, sy = width / (x1 - x0), height / (y1 - y0)
    out = SVGPathPen(glyphs, ntos=lambda v: f"{v:.2f}".rstrip("0").rstrip("."))
    draw(s, lambda x: TransformPen(out, (sx, 0, 0, -sy, left + (x - x0) * sx, top + y1 * sy)))
    return out.getCommands()


# Adaptive icon: the canvas is 108, the launcher shows the middle 72 and masks it. The 99% fills it and
# runs a little off the sides and the bottom, like the other icons of the set (box on the 500 px visible square).
SHOWN = 72 / 500
(ROOT / "android/res/drawable/icon_99.xml").write_text(f"""<?xml version="1.0" encoding="utf-8"?>
<!-- made by android/make_icon.py -->
<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <path android:fillColor="{ORANGE}" android:pathData="{path('99%', 18 + 2 * SHOWN, 18 + 28 * SHOWN, 496 * SHOWN, 490 * SHOWN)}" />
</vector>
""")
# Square, like the other icons of the set: the digits run off the edges
(ROOT / "app/icons/battery.svg").write_text(
    f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 500 500"><rect width="500" height="500" fill="{INK}"/>'
    f'<path fill="{ORANGE}" d="{path("99%", -12, 30, 524, 500)}"/></svg>\n')
