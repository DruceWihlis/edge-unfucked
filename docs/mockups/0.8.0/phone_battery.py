#!/usr/bin/env python3
"""Mockups "phone battery on Daylight": real simulator screenshot + the real bitmap fonts, so every pixel is what the Edge can draw.
Run from the repo root: python3 docs/mockups/0.8.0/phone_battery.py"""
import re
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
OUT = Path(__file__).resolve().parent / "img"
FONTS = ROOT / "app/devices/edge1050/resources/fonts"
LABEL, SUBTLE, FG, PAST = "#e2e2e2", "#8c8c8c", "#ffffff", "#4a4a4a"
CYAN, RED, YELLOW, GREEN = "#33ccff", "#ff3b30", "#ffc21a", "#22e06a"
PINK, TRACK = "#ff2d95", "#2a2a2a"
STATUS_TOP = 735
NOW, FINISH = 14 + 24 / 60, 15 + 51 / 60


class Font:
    def __init__(self, name):
        self.g = {}
        for line in (FONTS / f"{name}.fnt").read_text().splitlines():
            d = {k: int(v) for k, v in re.findall(r"(\w+)=(-?\d+)\b", line)}
            if line.startswith("common"):
                self.base = d["base"]
            elif line.startswith("char "):
                self.g[d["id"]] = d
        self.img = Image.open(FONTS / f"{name}_0.png").convert("L")

    def width(self, s):
        return sum(self.g[ord(c)]["xadvance"] for c in s)

    def draw(self, im, x, baseline, s, col, right=False):
        if right:
            x -= self.width(s)
        for c in s:
            g = self.g[ord(c)]
            box = (g["x"], g["y"], g["x"] + g["width"], g["y"] + g["height"])
            if g["width"]:
                im.paste(col, (x + g["xoffset"], baseline - self.base + 1 + g["yoffset"]), self.img.crop(box))
            x += g["xadvance"]


L23, S22 = Font("l23"), Font("s22")
SRC = Image.open(ROOT / "docs/images/daylight.png").convert("RGB")
# blocks of the screenshot: (first row, height) as in RouteLayout
SPEED, RIDE, SUN = (58, 133), (249, 137), (445, 127)


def hx(t):
    return 24 + int(t * 18 + .5)


def hatch(im, x, y, w, h, bg, fg):
    if w <= 0:
        return
    t = Image.new("RGB", (w, h), bg)
    d = ImageDraw.Draw(t)
    for sx in range((x - h) // 8 * 8, x + w, 8):
        d.line((sx - x, h, sx - x + h, 0), fill=fg, width=3)
    im.paste(t, (x, y))


def bar(im, x, y, w, h, now, fin, dead):
    """now = % now (None: unknown), fin = % at the finish (None: dies before it), dead = colour of "empty"."""
    d = ImageDraw.Draw(im)
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=TRACK)
    if now is None:
        return
    lv = int(w * now / 100)
    if fin is None:
        hatch(im, x, y, lv, h, "#5a1410" if dead == RED else "#5a1036", dead)
        return
    hatch(im, x, y, lv, h, PAST, SUBTLE)
    d.rectangle((x, y, x + int(w * fin / 100) - 1, y + h - 1), fill=YELLOW if fin < 20 else FG)


def text_of(now, fin, left):
    return "not connected" if now is None else (f"~{fin}% at finish" if fin is not None else f"~{left} left")


def color_of(now, fin, dead):
    return SUBTLE if now is None else (dead if fin is None else (YELLOW if fin < 20 else LABEL))


DAWN, RISE, SET, DUSK = 7 + 31 / 60, 8 + 2 / 60, 17 + 18 / 60, 17 + 49 / 60
NEAR = 6      # px between two tick centres: 4 px tick + 2 px black gap, 20 min
# every tick owns one half for good: ride = now over finish, batteries = Edge over phone (the order of the battery rows)
HALF = {"now": "upper", "finish": "lower", "edge": "upper", "phone": "lower"}


def layout(marks):
    """{name: hour} -> {name: (x, part)}. Closer than NEAR = one group. In a group every tick keeps to its own half; if the other
    half is not claimed by anyone in the group, full height. Neighbours in the same half keep NEAR px: the later one moves right."""
    x = {k: hx(marks[k]) for k in HALF if marks.get(k) is not None}
    groups = []
    for k in sorted(x, key=lambda k: x[k]):
        if groups and x[k] - x[groups[-1][-1]] < NEAR:
            groups[-1].append(k)
        else:
            groups.append([k])
    out = {}
    for g in groups:
        both = len({HALF[k] for k in g}) == 2
        for half in ("upper", "lower"):
            last = None
            for k in [k for k in ("now", "edge", "phone", "finish") if k in g and HALF[k] == half]:
                last = x[k] if last is None else max(x[k], last + NEAR)
                out[k] = (last, half if both else "full")
    return out


def strip(im, st, marks, pcol=PINK, style="outline"):
    """style: outline = 2 px of black around every tick (as the marks of the speed bar), plain = none, past = plain + the ridden
    part of the day dimmed, today = full height without the layout rule."""
    d = ImageDraw.Draw(im)
    d.rectangle((0, st, 479, st + 31), fill="#000000")
    ts = (0, DAWN, RISE, RISE + 1, SET - 1, SET, DUSK, 24)
    cols = ("#2c4fb8", "#4d94ff", "#ff8f1f", "#fff3b0", "#ff8f1f", "#4d94ff", "#2c4fb8")
    for a, b, c in zip(ts, ts[1:], cols):
        d.rectangle((hx(a), st + 8, hx(b) - 1, st + 23), fill=c)
    if style == "past":
        box = (24, st + 8, hx(marks["now"]), st + 24)
        im.paste(im.crop(box).point(lambda v: v * 2 // 5), box)
    if style == "today":
        lay = {k: (hx(marks[k]), "full") for k in ("now", "edge", "phone", "finish") if marks.get(k) is not None}
    else:
        lay = layout(marks)
    if style == "outline":   # all black first: neighbours share one 2 px gap
        for x, part in lay.values():
            y1, y2 = {"full": (0, 31), "upper": (0, 16), "lower": (15, 31)}[part]
            d.rectangle((x - 4, st + y1, x + 3, st + y2), fill="#000000")
    col = {"now": FG, "finish": CYAN, "edge": RED, "phone": pcol}
    for k, (x, part) in lay.items():
        y1, y2 = {"full": (0, 31), "upper": (0, 14), "lower": (17, 31)}[part]
        d.rectangle((x - 2, st + y1, x + 1, st + y2), fill=col[k])


def row(im, top, name, dev, dead):
    now, fin, left = dev[:3]
    L23.draw(im, 24, top + 17, f"{name} " + ("--" if now is None else f"{now}%"), LABEL)
    S22.draw(im, 456, top + 17, text_of(now, fin, left), color_of(now, fin, dead), right=True)
    bar(im, 24, top + 29, 432, 18, now, fin, dead)


def screen(edge, phone, layout="rows", pcol=PINK):
    """edge / phone = (now %, % at finish or None, time left text, clock time it dies)"""
    bat_h = {"today": 46, "rows": 106, "halves": 74, "thin": 46}[layout]
    hs = [SPEED[1], RIDE[1], SUN[1], bat_h]
    free, tops, acc = STATUS_TOP - sum(hs), [], 0
    for i, h in enumerate(hs):
        tops.append(acc + (i + 1) * free // 5)
        acc += h
    im = Image.new("RGB", (480, 800))
    for (y, h), t in zip((SPEED, RIDE, SUN), tops):
        im.paste(SRC.crop((0, y - 1, 480, y + h + 1)), (0, t - 1))
    im.paste(SRC.crop((0, 730, 480, 800)), (0, 730))
    strip(im, tops[2] + 28, {
        "now": NOW, "finish": FINISH, "edge": edge[3] if edge[1] is None else None,
        "phone": phone[3] if phone and phone[0] is not None and phone[1] is None else None}, pcol)
    b = tops[3]
    if layout == "today":
        row(im, b, "BATTERY", edge, RED)
    elif layout == "rows":   # one block, two identical rows, 60 px apart
        row(im, b, "EDGE", edge, RED)
        row(im, b + 60, "PHONE", phone, pcol)
    elif layout == "halves":
        for x, name, dev, dead in ((24, "EDGE", edge, RED), (252, "PHONE", phone, pcol)):
            L23.draw(im, x, b + 17, f"{name} {dev[0]}%", LABEL)
            bar(im, x, b + 29, 204, 18, dev[0], dev[1], dead)
            S22.draw(im, x, b + 73, text_of(*dev[:3]), color_of(dev[0], dev[1], dead))
    else:
        L23.draw(im, 24, b + 17, f"EDGE {edge[0]}%", LABEL)
        L23.draw(im, 24 + L23.width(f"EDGE {edge[0]}%") + 16, b + 17, f"PHONE {phone[0]}%", LABEL)
        S22.draw(im, 456, b + 17, text_of(*phone[:3]), color_of(phone[0], phone[1], pcol), right=True)
        bar(im, 24, b + 29, 432, 8, edge[0], edge[1], RED)
        bar(im, 24, b + 39, 432, 8, phone[0], phone[1], pcol)
    return im, tops, free // 5


EDGE_OK, EDGE_DEAD = (71, 34, None, None), (38, None, "56 min", NOW + 56 / 60)
PH_OK, PH_DEAD = (64, 41, None, None), (22, None, "38 min", NOW + 38 / 60)
PH_SAME, PH_GONE = (24, None, "50 min", NOW + 50 / 60), (None, None, None, None)
PH_LEFT65 = (31, None, "1h 5m", NOW + 65 / 60)

if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    shots = {
        "a-ok": (EDGE_OK, PH_OK, "rows"), "a-phone-empty": (EDGE_OK, PH_DEAD, "rows"),
        "a-both-empty": (EDGE_DEAD, PH_DEAD, "rows"), "a-same-time": (EDGE_DEAD, PH_SAME, "rows"),
        "a-no-phone": (EDGE_OK, PH_GONE, "rows"),
        "b-halves": (EDGE_OK, PH_DEAD, "halves"), "c-thin": (EDGE_OK, PH_DEAD, "thin"),
    }
    for name, a in shots.items():
        im, tops, gap = screen(*a)
        im.save(OUT / f"{name}.png", optimize=True)
        print(name, tops, "gap", gap)
        if name in ("a-phone-empty", "a-both-empty", "a-same-time"):
            t = tops[2] + 22
            im.crop((230, t, 370, t + 44)).resize((1120, 352), 0).save(OUT / f"strip-{name[2:]}.png", optimize=True)
    for name, col in (("yellow", YELLOW), ("violet", "#b47cff"), ("pink", PINK)):
        im, tops, _ = screen(EDGE_DEAD, PH_DEAD, "rows", col)
        t = tops[2] + 22
        im.crop((230, t, 370, t + 44)).resize((1120, 352), 0).save(OUT / f"colour-{name}.png", optimize=True)
