#!/usr/bin/env python3
"""Mockups of every state of the PHONE row (Daylight). Writes img/states-screens.png and img/states-rows.png.
Run from the repo root: python3 docs/mockups/0.8.0/phone_states.py"""
import sys
sys.dont_write_bytecode = True
from PIL import Image, ImageDraw, ImageFont
import phone_battery as p

BG, DIM = "#3a3c42", "#cfd1d6"
TTF = str(p.ROOT / "app/fonts-src/Barlow-Bold.ttf")
H1, H2, T = (ImageFont.truetype(TTF, n) for n in (30, 23, 19))
missing = set()


def say(im, x, y, s, col, right=False, font=None):
    """Bitmap font text; characters the Edge font does not have yet are collected in `missing`."""
    f = font or p.S22
    missing.update(c for c in s if ord(c) not in f.g)
    f.draw(im, x, y, "".join(c for c in s if ord(c) in f.g), col, right)


def phone_row(im, top, pct, text, tc=p.LABEL, lc=p.LABEL, fill=None, fin=None, dead=False):
    """fill = colour of the bar up to pct; fin = forecast at the finish; dead = dies before it."""
    d = ImageDraw.Draw(im)
    d.rectangle((0, top - 4, 479, top + 52), fill="#000000")
    say(im, 24, top + 17, "PHONE " + ("--" if pct is None else f"{pct}%"), lc, font=p.L23)
    say(im, 456, top + 17, text, tc, right=True)
    if pct is None or fill:
        d.rectangle((24, top + 29, 455, top + 46), fill=p.TRACK)
        if pct is not None:
            d.rectangle((24, top + 29, 24 + 432 * pct // 100 - 1, top + 46), fill=fill)
    else:
        p.bar(im, 24, top + 29, 432, 18, pct, None if dead else fin, p.PINK)


DEAD = (22, None, "38 min", p.NOW + 38 / 60)
# name: (what happens, arguments of phone_row, phone for the day strip)
STATES = {
    "1. Connecting": ("Field just opened, no answer yet. Up to 1.5 min", dict(pct=None, text="connecting…", tc=p.SUBTLE), None),
    "2. Measuring": ("First answers, too early for a forecast", dict(pct=64, text="~10 min to forecast", tc=p.LABEL, fill=p.FG), None),
    "3. Lasts to the finish": ("The normal state", dict(pct=64, text="~41% at finish", fin=41), None),
    "4. Tight": ("Less than 20% left at the finish", dict(pct=40, text="~12% at finish", tc=p.YELLOW, fin=12), None),
    "5. Dies before the finish": ("Pink row, pink tick on the day strip", dict(pct=22, text="~38 min left", tc=p.PINK, dead=True), DEAD),
    "6. Charging": ("Power bank", dict(pct=64, text="~50 min to full", tc=p.GREEN, fill=p.GREEN), None),
    "7. Connection lost": ("No Bluetooth for 10 min: last known level, grey",
                           dict(pct=64, text="not connected", tc=p.SUBTLE, lc=p.SUBTLE, fill=p.PAST), None),
    "8. App is silent": ("Bluetooth is there, no answer for 10 min", dict(pct=64, text="open the phone app", tc=p.SUBTLE, lc=p.SUBTLE, fill=p.PAST), None),
    "9. Never connected this ride": ("Phone left at home or Bluetooth off", dict(pct=None, text="not connected", tc=p.SUBTLE), None),
    "10. Silent since the start": ("Bluetooth is there, no answer for 1.5 min", dict(pct=None, text="open the phone app", tc=p.SUBTLE), None),
}


def screen(state):
    _, a, ph = STATES[state]
    im, tops, _ = p.screen(p.EDGE_OK, ph or p.PH_OK, "rows")
    phone_row(im, tops[3] + 60, **a)
    return im, tops


if __name__ == "__main__":
    big = [("Phone not in use", "Never had the app, or 5 rides without it. Equal gaps", p.screen(p.EDGE_OK, None, "today")[0])]
    ref = None
    for n, (why, _, ph) in STATES.items():
        im, tops = screen(n)
        big.append((n, why, im))
        if ph is None:                    # nothing but the PHONE row may differ between the states
            y = tops[3] + 56
            rest = im.crop((0, 0, 480, y)).tobytes() + im.crop((0, y + 57, 480, 800)).tobytes()
            assert ref in (None, rest), n
            ref = rest
    print("same pixels outside the PHONE row in every state (5 also adds its tick)")
    pick = [0, 1, 3, 5, 7]
    W = 480 + 36
    s = Image.new("RGB", (36 + W * len(pick), 940), BG)
    d = ImageDraw.Draw(s)
    for i, k in enumerate(pick):
        n, why, im = big[k]
        d.text((36 + i * W, 24), n, font=H1, fill="#ffffff")
        d.text((36 + i * W, 66), why, font=T, fill=DIM)
        s.paste(im, (36 + i * W, 110))
    s.save(p.OUT / "states-screens.png", optimize=True)
    r = Image.new("RGB", (36 * 3 + 480 * 2, 30 + 5 * 215), BG)
    d = ImageDraw.Draw(r)
    for i, (n, why, im) in enumerate(big[1:]):
        x, y = 36 + (i // 5) * 516, 24 + (i % 5) * 215
        d.text((x, y), n, font=H2, fill="#ffffff")
        d.text((x, y + 30), why, font=T, fill=DIM)
        r.paste(im.crop((0, 570, 480, 700)), (x, y + 60))
    r.save(p.OUT / "states-rows.png", optimize=True)
    print("characters to add to the Edge font:", sorted(missing))
