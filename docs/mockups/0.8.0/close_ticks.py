#!/usr/bin/env python3
"""Mockups "ticks close to each other on the day strip" (rule: phone_battery.layout). Run from the repo root."""
import sys
sys.dont_write_bytecode = True
from PIL import Image, ImageDraw
import phone_battery as p


def m(n):
    return p.NOW + n / 60


CASES = {
    "1-far": dict(now=p.NOW, finish=p.FINISH),
    "2-end": dict(now=p.NOW, finish=m(10)),
    "3-battery-finish": dict(now=p.NOW, edge=m(75), finish=m(87)),
    "4-both-batteries": dict(now=p.NOW, phone=m(38), edge=m(50), finish=m(87)),
    "5-phone-finish": dict(now=p.NOW, phone=m(75), finish=m(87)),
    "6-all": dict(now=p.NOW, edge=m(5), phone=m(8), finish=m(12)),
}


def zoom(marks, style, name):
    im = Image.new("RGB", (480, 44))
    p.strip(im, 6, marks, style=style)
    im.crop((255, 0, 345, 44)).resize((900, 440), 0).save(p.OUT / f"ticks-{name}.png", optimize=True)


if __name__ == "__main__":
    for name, marks in CASES.items():
        zoom(marks, "today", name + "-old")
        zoom(marks, "outline", name + "-new")
        print(name, p.layout(marks))
    for style in ("plain", "outline", "past"):   # how to see half a white tick on the day colour
        zoom(CASES["2-end"], style, "white-" + style)
    for name, edge, phone, marks in (
            ("end", (71, 65, None, None), (64, 59, None, None), CASES["2-end"]),
            ("all", (2, None, "5 min", m(5)), (3, None, "8 min", m(8)), CASES["6-all"])):
        im, tops, _ = p.screen(edge, phone, "rows")
        d, r, s = ImageDraw.Draw(im), tops[1], tops[2]
        fin = round((marks["finish"]) * 60)
        d.rectangle((330, r + 34, 479, r + 82), fill="#000000")
        p.Font("t60").draw(im, 456, r + 4 + 75, f"{fin // 60}:{fin % 60:02d}", p.CYAN, right=True)
        d.rectangle((230, s - 2, 479, s + 24), fill="#000000")
        left = round(p.SET * 60) - fin
        p.S22.draw(im, 456, s + 16, f"{left // 60}h {left % 60}m before sunset", p.CYAN, right=True)
        p.strip(im, s + 28, marks)
        im.save(p.OUT / f"ticks-screen-{name}.png", optimize=True)
