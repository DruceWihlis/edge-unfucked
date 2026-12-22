#!/usr/bin/env python3
"""Mockups "the phone row must not move the layout": today, variant A (reserved row), variant B (one block, same size).
Frames are composed by phone_battery.py (real screenshot + real bitmap fonts); the ruler numbers on the sheets are
measured from the ink of the rendered frames. Run from the repo root: python3 docs/mockups/0.8.0/phone_no_jump.py"""
from PIL import Image, ImageChops, ImageDraw, ImageFont

from phone_battery import EDGE_OK, OUT, PH_OK, RED, STATUS_TOP, bar, color_of, row, screen, text_of, L23, S22, LABEL

# Same ride in every picture. Neither battery dies before the finish, so the day strip has no battery tick.
EDGE, PHONE = EDGE_OK, PH_OK
BLOCK = 107   # rows of the two-row battery block: label cap top .. bottom row of the PHONE bar
BAR_Y = 29    # bar top below the block top
W, H = 480, 800


def frames():
    today_without, tops_one, _ = screen(EDGE, PHONE, "today")
    both, tops_two, _ = screen(EDGE, PHONE, "rows")
    b = tops_two[3]
    empty = both.copy()
    ImageDraw.Draw(empty).rectangle((0, b, W - 1, b + BLOCK), fill="#000000")
    a = empty.copy()
    row(a, b, "BATTERY", EDGE, RED)
    big = empty.copy()
    now, fin, left = EDGE[:3]
    L23.draw(big, 24, b + 17, f"BATTERY {now}%", LABEL)
    S22.draw(big, 456, b + 17, text_of(now, fin, left), color_of(now, fin, RED), right=True)
    bar(big, 24, b + BAR_Y, 432, BLOCK - BAR_Y, now, fin, RED)
    return {"today-without": (today_without, tops_one, 46), "today-with": (both, tops_two, BLOCK),
            "a-without": (a, tops_two, BLOCK), "b-without": (big, tops_two, BLOCK), "with": (both, tops_two, BLOCK)}


def ink_rows(im):
    lum = im.convert("L").point(lambda v: 255 if v > 30 else 0)
    return [y for y in range(H) if lum.crop((0, y, W, y + 1)).getbbox()]


def measure(im, tops, bat_h):
    """-> blocks [(first ink row, last ink row)], gaps [rows of black: screen top, between blocks, above the status row]."""
    rows = ink_rows(im)
    blocks = []
    for t, h in zip(tops, (133, 137, 127, bat_h)):
        inside = [y for y in rows if t <= y <= t + h]
        blocks.append((inside[0], inside[-1]))
    status = min(y for y in rows if y >= STATUS_TOP - 5)
    stray = [y for y in rows if y < status and not any(a <= y <= z for a, z in blocks)]
    assert not stray, f"ink outside the blocks: {stray}"
    ends = [-1] + [z for _, z in blocks]
    starts = [a for a, _ in blocks] + [status]
    return blocks, [s - e - 1 for e, s in zip(ends, starts)], status


def font(size, bold=False):
    return ImageFont.truetype(f"/usr/share/fonts/truetype/dejavu/DejaVuSans{'-Bold' if bold else ''}.ttf", size)


F13, F15, F18 = font(13), font(15), font(18, True)
MARGIN, SPACE, HEAD, FOOT = 150, 24, 48, 72
X1 = MARGIN
X2 = X1 + W + SPACE
X3 = X2 + W + MARGIN + SPACE
SHEET_W, SHEET_H = X3 + W + SPACE, HEAD + H + FOOT
BG, TEXT, DIM = (38, 38, 42), (235, 235, 235), (150, 150, 155)
ONLY_L, ONLY_R, SAME = (0, 200, 255), (255, 170, 0), (120, 220, 120)
MAGENTA = (255, 0, 255)


def on_black(sheet, box, colour):
    """Paint colour only where the box is pure black: tints and guides never cover content."""
    part = sheet.crop(box)
    r, g, b = part.split()
    mask = ImageChops.lighter(ImageChops.lighter(r, g), b).point(lambda v: 255 if v == 0 else 0)
    part.paste(colour, (0, 0), mask)
    sheet.paste(part, box[:2])


def ruler(d, m, left):
    """Margin beside a screen: a bracket with top / bottom y per block and the height of every gap."""
    blocks, gaps, status = m
    edge = X1 - 6 if left else X2 + W + 5
    sign = -1 if left else 1

    def text(y, s, col, off, f=F13):
        d.text((edge + sign * off, y), s, font=f, fill=col, anchor="rm" if left else "lm")

    for a, z in blocks:
        x = edge + sign * 4
        d.line((x, HEAD + a, x, HEAD + z), fill=TEXT, width=2)
        for y in (a, z):
            d.line((edge, HEAD + y, x, HEAD + y), fill=TEXT)
        text(HEAD + a + 6, f"top {a}", TEXT, 12)
        text(HEAD + z - 6, f"bottom {z}", TEXT, 12)
    starts = [0] + [z + 1 for _, z in blocks]
    for y, g in zip(starts, gaps):
        text(HEAD + y + g / 2, f"gap {g} px", (140, 180, 255), 56, F15)
    text(HEAD + status + 8, f"status {status}", DIM, 12)


def sheet(name, title, left, right):
    (im_l, tops_l, bh_l), (im_r, tops_r, bh_r) = left, right
    ml, mr = measure(im_l, tops_l, bh_l), measure(im_r, tops_r, bh_r)
    out = Image.new("RGB", (SHEET_W, SHEET_H), BG)
    d = ImageDraw.Draw(out)
    for x, im, m in ((X1, im_l, ml), (X2, im_r, mr)):
        out.paste(im, (x, HEAD))
        blocks, gaps, _ = m
        for y, g in zip([0] + [z + 1 for _, z in blocks], gaps):
            on_black(out, (x, HEAD + y, x + W, HEAD + y + g), (20, 28, 52))
    # guides: the row above every block top, of both frames, across both screens
    tl, tr = {a - 1 for a, _ in ml[0]}, {a - 1 for a, _ in mr[0]}
    for y in sorted(tl | tr):
        col = SAME if y in tl and y in tr else ONLY_L if y in tl else ONLY_R
        for x0, x1 in ((X1, X1 + W), (X2, X2 + W)):
            part = out.crop((x0, HEAD + y, x1, HEAD + y + 1))
            for i, p in enumerate(part.getdata()):
                if p in ((0, 0, 0), (20, 28, 52)):
                    out.putpixel((x0 + i, HEAD + y), col)
        d.line((X1 + W, HEAD + y, X2 - 1, HEAD + y), fill=col)
    ruler(d, ml, True)
    ruler(d, mr, False)
    # difference
    diff = ImageChops.difference(im_l, im_r).split()
    mask = ImageChops.lighter(ImageChops.lighter(diff[0], diff[1]), diff[2]).point(lambda v: 255 if v else 0)
    dimmed = im_r.point(lambda v: v * 3 // 10)
    dimmed.paste(MAGENTA, (0, 0), mask)
    out.paste(dimmed, (X3, HEAD))
    # battery block = the rows the battery takes in either frame
    y0 = min(ml[0][3][0], mr[0][3][0])
    y1 = max(ml[0][3][1], mr[0][3][1]) + 1
    total = mask.histogram()[255]
    inside = mask.crop((0, y0, W, y1)).histogram()[255]
    for x, s in ((X1, "WITHOUT PHONE"), (X2, "WITH PHONE"), (X3, "DIFFERENCE")):
        d.text((x + W / 2, 30), s, font=F18, fill=TEXT, anchor="mm")
        d.rectangle((x - 1, HEAD - 1, x + W, HEAD + H), outline=(110, 110, 118))
    d.text((8, 12), title, font=F18, fill=TEXT, anchor="lm")
    y = HEAD + H + 18
    d.text((X3, y), f"changed pixels inside the battery block (y {y0}..{y1 - 1}): {inside}", font=F15, fill=TEXT, anchor="lm")
    d.text((X3, y + 24), f"changed pixels outside it: {total - inside}", font=F15,
           fill=SAME if total == inside else MAGENTA, anchor="lm")
    for i, (col, s) in enumerate(((SAME, "block top in both frames"), (ONLY_L, "block top only without phone"),
                                  (ONLY_R, "block top only with phone"))):
        x = X1 + i * 270
        d.line((x, y, x + 28, y), fill=col, width=2)
        d.text((x + 36, y), s, font=F13, fill=TEXT, anchor="lm")
    d.text((X1, y + 24), "y = pixel row from the screen top; top / bottom = first / last row with ink; gap = black rows between.",
           font=F13, fill=DIM, anchor="lm")
    out.save(OUT / f"nojump-sheet-{name}.png", optimize=True)
    print(f"sheet {name}: inside {inside}, outside {total - inside}")


if __name__ == "__main__":
    fr = frames()
    for name, (im, tops, bh) in fr.items():
        im.save(OUT / f"nojump-{name}.png", optimize=True)
        blocks, gaps, status = measure(im, tops, bh)
        print(name, "layout tops", tops, "ink", blocks, "gaps", gaps, "status", status)
    sheet("today", "TODAY (as built)", fr["today-without"], fr["today-with"])
    sheet("a", "A: reserved row", fr["a-without"], fr["with"])
    sheet("b", "B: one block, same size", fr["b-without"], fr["with"])
