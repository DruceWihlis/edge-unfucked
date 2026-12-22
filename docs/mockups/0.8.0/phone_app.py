#!/usr/bin/env python3
"""Mockups of the Android app: icon, name, screens. Writes img/app-icon.png and img/app-screens.png (headless Chrome).
Needs fonttools. Run from the repo root: python3 docs/mockups/0.8.0/phone_app.py"""
import re
import subprocess
import tempfile
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.boundsPen import BoundsPen

ROOT = Path(__file__).resolve().parents[3]
OUT = Path(__file__).resolve().parent / "img"
FONT = ROOT / "app/fonts-src/BarlowCondensed-Bold.ttf"
FONT2 = ROOT / "app/fonts-src/Barlow-Bold.ttf"
ORANGE, CYAN, INK = "#ff8f1f", "#33ccff", "#07090c"
F = TTFont(FONT)


def glyphs(s):
    """One path of the string in font units and its ink bounds."""
    gs, cmap, x, d = F.getGlyphSet(), F.getBestCmap(), 0, []
    box = None
    for ch in s:
        g = gs[cmap[ord(ch)]]
        p, b = SVGPathPen(gs), BoundsPen(gs)
        g.draw(p)
        g.draw(b)
        d.append(f'<path transform="translate({x} 0)" d="{p.getCommands()}"/>')
        q = (b.bounds[0] + x, b.bounds[1], b.bounds[2] + x, b.bounds[3])
        box = q if box is None else (min(box[0], q[0]), min(box[1], q[1]), max(box[2], q[2]), max(box[3], q[3]))
        x += g.width
    return "".join(d), box


def put(s, x, y, w, h, fill):
    """The string's ink stretched to the box x, y, w, h."""
    d, (x0, y0, x1, y1) = glyphs(s)
    sx, sy = w / (x1 - x0), h / (y1 - y0)
    return f'<g fill="{fill}" transform="translate({x - x0 * sx} {y + y1 * sy}) scale({sx} {-sy})">{d}</g>'


def svg(inner, size, shape="square"):
    r = {"square": 0, "circle": 250, "squircle": 130}[shape]
    return (f'<svg width="{size}" height="{size}" viewBox="0 0 500 500" style="border-radius:{r / 5}%">'
            f'<rect width="500" height="500" fill="{INK}"/>{inner}</svg>')


BLEED = put("1%", -12, 30, 530, 500, ORANGE)     # like the other three: the digits run off the edges
SAFE = put("1%", 72, 102, 356, 296, ORANGE)      # inside Android's round mask


# The 1 leads, the % is small: (box of the 1, box of the %) on the 500 px square, then the same inside the round mask
ONES = {
    "1. % on top": (((35, 30, 215, 500), (285, 30, 185, 200)), ((112, 90, 125, 320), (262, 90, 130, 141))),
    "2. % at the bottom": (((35, 30, 215, 500), (285, 270, 185, 200)), ((112, 90, 125, 320), (262, 269, 130, 141))),
    "3. equal halves": (((-15, 30, 245, 500), (262, 30, 250, 500)), ((95, 105, 145, 290), (260, 105, 150, 290))),
    "4. 1 in the middle": (((120, 30, 215, 500), (372, 30, 175, 190)), ((140, 80, 140, 340), (302, 95, 115, 125))),
}


def one(boxes, fill=ORANGE):
    return put("1", *boxes[0], fill) + put("%", *boxes[1], fill)


JOKES = ("3310", "99", "404", "69", "99%", "20%")


def old(name, size):
    s = (ROOT / f"app/icons/{name}.svg").read_text()
    return re.sub(r"<svg ", f'<svg width="{size}" height="{size}" ', s, count=1)


CSS = f"""
@font-face{{font-family:BC;src:url(file://{FONT})}} @font-face{{font-family:B;src:url(file://{FONT2})}}
*{{box-sizing:border-box;margin:0}} body{{background:#3a3c42;color:#fff;font-family:B;padding:36px}}
.row{{display:flex;gap:36px;align-items:flex-start}} .c{{text-align:center;font-size:17px;color:#cfd1d6}} .c svg{{display:block;margin:0 auto 10px}}
h2{{font-size:22px;margin:0 0 18px}} section{{margin-bottom:40px}}
.ph{{width:300px;height:640px;background:#000;border-radius:34px;position:relative;overflow:hidden;border:3px solid #777}}
.ph .in{{position:absolute;left:26px;right:26px}} .big{{font:145px/1 BC}} .lab{{font-size:21px;color:#e2e2e2;line-height:1.35}}
.sub{{font-size:17px;color:#9a9a9a;line-height:1.4}} .btn{{background:{ORANGE};color:{INK};font-size:22px;height:64px;border-radius:14px;
display:flex;align-items:center;justify-content:center}} .bar{{height:22px;background:#2a2a2a;margin-top:14px}} .bar i{{display:block;height:100%;background:#fff}}
.cap{{width:300px;font-size:17px;color:#cfd1d6;margin-top:12px;line-height:1.35}}
"""


def cap(phone, text):
    return f'<div>{phone}<div class="cap">{text}</div></div>'


def shot(body, name, w, h):
    with tempfile.NamedTemporaryFile("w", suffix=".html", dir=ROOT / "tmp", delete=False) as f:
        f.write(f"<!doctype html><meta charset=utf-8><style>{CSS}</style>{body}")
    try:
        subprocess.run(["google-chrome", "--headless=new", "--allow-file-access-from-files", "--hide-scrollbars", "--virtual-time-budget=2000",
                        f"--window-size={w},{h}", f"--screenshot={OUT / name}", f"file://{f.name}"],
                       check=True, capture_output=True, timeout=50)
    finally:
        Path(f.name).unlink()


if __name__ == "__main__":
    c = lambda s, t: f'<div class="c">{s}{t}</div>'
    home = lambda s, t: f'<div class="c" style="width:130px;color:#fff">{s}{t}</div>'
    shot("<section><h2>The set: every pair of colours once</h2><div class=row>"
         + c(old("route", 210), "Route") + c(old("heart", 210), "Heart") + c(old("daylight", 210), "Daylight") + c(svg(BLEED, 210), "Battery (new)")
         + "</div></section><section><h2>On the phone: Android cuts icons round</h2><div class=row>"
         + c(svg(BLEED, 150, "circle"), "1. off the edges") + c(svg(BLEED, 150, "squircle"), "1. off the edges")
         + c(svg(SAFE, 150, "circle"), "2. fits inside") + c(svg(SAFE, 150, "squircle"), "2. fits inside")
         + "</div></section><section><h2>Name under the icon</h2><div class=row>"
         + home(svg(SAFE, 76, "circle"), "Unf*cked: B…") + home(svg(SAFE, 76, "circle"), "Unf*cked") + home(svg(SAFE, 76, "circle"), "Battery")
         + "</div></section>", "app-icon.png", 1040, 860)
    rows = "".join(
        f"<section><h2>{n}</h2><div class=row>" + "".join(old(k, 170) for k in ("route", "heart", "daylight")) + svg(one(sq), 170)
        + '<div style="width:20px"></div>' + svg(one(rd), 170, "circle") + svg(one(rd), 60, "circle") + "</div></section>"
        for n, (sq, rd) in ONES.items())
    shot(rows, "app-icon-one.png", 1230, 1130)
    rows = "".join(
        f"<section style='margin-bottom:26px'><h2>{n}</h2><div class=row>" + "".join(old(k, 150) for k in ("route", "heart", "daylight"))
        + svg(put(n, -12, 30, 524, 500, ORANGE), 150) + '<div style="width:20px"></div>'
        + "".join(svg(put(n, 85, 105, 330, 290, ORANGE), z, "circle") for z in (150, 60)) + "</div></section>" for n in JOKES)
    shot(rows, "app-icon-jokes.png", 1130, 1450)
    def plain(title, line="", button="", size=60):
        b = f'<div class="in btn" style="bottom:36px">{button}</div>' if button else ""
        return (f'<div class="ph"><div class="in" style="top:120px"><div style="font:{size}px/1.02 BC">{title}</div>'
                f'<div class="sub" style="margin-top:18px">{line}</div></div>{b}</div>')
    # the pictures of the field guide (docs/images)
    guide = [("Unf*cked: Battery", "Your phone's charge, on your Edge.", "Connect Edge", 60), ("Nothing to do here.<br>Go ride.", "Edge 1050 is connected", "", 35),
             ("Android may stop me mid ride.", "", "Let me run", 60)]
    shot("<style>body{background:#000;padding:0}.ph{border:0;border-radius:0}.row{gap:0}.ph+.ph{border-left:2px solid #333}</style><div class=row>"
         + "".join(plain(*g) for g in guide) + "</div>", "../../../images/phone-app.png", 900, 640)
    shot("<section><h2>First start</h2><div class=row>"
         + cap(plain("Unf*cked: Battery", "", "Connect Edge"), "1. Only the name")
         + cap(plain("Unf*cked: Battery", "Your phone's charge, on your Edge.", "Connect Edge"), "2. The name and one small line")
         + cap(plain("Your phone dies first. Know when.", "", "Connect Edge"), "3. A line with attitude")
         + "</div></section><section><h2>Every day: nothing to press</h2><div class=row>"
         + cap(plain("Nothing to do here.<br>Go ride.", "Edge 1050 is connected"), "4. Edge connected")
         + cap(plain("Nothing to do here.<br>Go ride.", "Waiting for Edge 1050"), "5. Edge is off or far away")
         + cap(plain("All set. Go ride.", "Edge 1050 is connected"), "6. The same, calmer")
         + "</div></section><section><h2>Trouble: one problem, one button</h2><div class=row>"
         + cap(plain("Android may stop me mid ride.", "", "Let me run"), "7. Background not allowed")
         + cap(plain("Bluetooth is off.", "", "Turn it on"), "8. Bluetooth off")
         + cap(plain("I can't see your Edge.", "Pair it in Garmin Connect first.", "Open Garmin Connect"), "9. No paired Edge")
         + "</div></section>", "app-screens.png", 1050, 2370)
