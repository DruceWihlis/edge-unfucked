#!/usr/bin/env python3
"""Mockups "ticks close to each other on the day strip". Run from the repo root: python3 docs/mockups/0.8.0/close_ticks.py"""
import sys
sys.dont_write_bytecode = True
from PIL import Image, ImageDraw
import phone_battery as p

DAWN, RISE, SET, DUSK = 7 + 31 / 60, 8 + 2 / 60, 17 + 18 / 60, 17 + 49 / 60
NIGHT, TWI, GOLD, DAY = "#2c4fb8", "#4d94ff", "#ff8f1f", "#fff3b0"
NEAR = 6      # px between two tick centres: 4 px tick + 2 px gap, 20 min
ORDER = ("now", "finish", "edge", "phone")
COL = {"now": p.FG, "finish": p.CYAN, "edge": p.RED, "phone": p.PINK}


def layout(marks):
    """{name: hour} -> {name: (x, part)}. One rule for all ticks:
    alone = full height; two close = halves, in ORDER from the top; three or four = ride on top, batteries below, and neighbours
    in the same half keep NEAR px (the later one moves right, never more than NEAR)."""
    x = {k: p.hx(marks[k]) for k in ORDER if marks.get(k) is not None}
    names, groups = sorted(x, key=lambda k: (x[k], ORDER.index(k))), []
    for k in names:
        if groups and x[k] - x[groups[-1][-1]] < NEAR:
            groups[-1].append(k)
        else:
            groups.append([k])
    out = {}
    for g in groups:
        if len(g) == 1:
            out[g[0]] = (x[g[0]], "full")
        elif len(g) == 2:
            a, b = sorted(g, key=ORDER.index)
            out[a], out[b] = (x[a], "upper"), (x[b], "lower")
        else:
            for part, half in (("upper", ("now", "finish")), ("lower", ("edge", "phone"))):
                last = None
                for k in [k for k in g if k in half]:
                    last = x[k] if last is None else max(x[k], last + NEAR)
                    out[k] = (last, part)
    return out


def strip(im, st, marks, new=True):
    d = ImageDraw.Draw(im)
    d.rectangle((0, st, 479, st + 31), fill="#000000")
    ts = (0, DAWN, RISE, RISE + 1, SET - 1, SET, DUSK, 24)
    for i, c in enumerate((NIGHT, TWI, GOLD, DAY, GOLD, TWI, NIGHT)):
        d.rectangle((p.hx(ts[i]), st + 8, p.hx(ts[i + 1]) - 1, st + 23), fill=c)
    if new:
        lay = layout(marks)
    else:   # today: full height, drawn in this order, the last one on top
        lay = {k: (p.hx(marks[k]), "full") for k in ("now", "edge", "phone", "finish") if marks.get(k) is not None}
    for k, (x, part) in lay.items():
        y1, y2 = {"full": (0, 31), "upper": (0, 14), "lower": (17, 31)}[part]
        d.rectangle((x - 2, st + y1, x + 1, st + y2), fill=COL[k])


def m(n):
    return p.NOW + n / 60


CASES = {
    "1-far": dict(now=p.NOW, finish=p.FINISH),
    "2-end": dict(now=p.NOW, finish=m(10)),
    "3-battery-finish": dict(now=p.NOW, edge=m(75), finish=m(87)),
    "4-both-batteries": dict(now=p.NOW, phone=m(38), edge=m(50), finish=m(87)),
    "5-three": dict(now=p.NOW, edge=m(6), finish=m(13)),
    "6-all": dict(now=p.NOW, edge=m(5), phone=m(8), finish=m(12)),
}

if __name__ == "__main__":
    for name, marks in CASES.items():
        for new in (False, True):
            im = Image.new("RGB", (480, 44))
            strip(im, 6, marks, new)
            im.crop((255, 0, 345, 44)).resize((900, 440), 0).save(p.OUT / f"ticks-{name}-{'new' if new else 'old'}.png", optimize=True)
        print(name, layout(marks))
    # the hardest case on the whole screen
    im, tops, _ = p.screen((2, None, "5 min", m(5)), (3, None, "8 min", m(8)), "rows")
    d = ImageDraw.Draw(im)
    r, s = tops[1], tops[2]
    d.rectangle((330, r + 34, 479, r + 82), fill="#000000")
    p.Font("t60").draw(im, 456, r + 4 + 75, "14:36", p.CYAN, right=True)
    d.rectangle((230, s - 2, 479, s + 24), fill="#000000")
    p.S22.draw(im, 456, s + 16, "2h 42m before sunset", p.CYAN, right=True)
    strip(im, s + 28, CASES["6-all"])
    im.save(p.OUT / "ticks-screen-all.png", optimize=True)
