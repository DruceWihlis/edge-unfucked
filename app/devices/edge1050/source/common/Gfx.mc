import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Colours, text placement by baseline, icons and the Off route curtain and label.
// All layout coordinates are device pixels (480x800).
module Gfx {
    const BG = 0x000000;
    const FG = 0xffffff;
    const LABEL = 0xe2e2e2;
    const SUBTLE = 0x8c8c8c;   // the one secondary grey (two-tone rule, design-principles #8)
    const DIST = 0x33ccff;
    const CLIMB = 0xff8f1f;
    const OFF = 0xffc21a;
    const NIGHT = 0x2c4fb8;
    const TWILIGHT = 0x4d94ff;
    const GOLDEN = 0xff8f1f;
    const DAY = 0xfff3b0;
    const PAST = 0x4a4a4a;
    const MOON = 0xa8c4ff;
    const HEART = 0xff3355;
    const SUNNY = 0xffdd00;
    const RAIN = [0x1d86b0, 0x33ccff, 0xff2d95] as Array<Number>;   // light, rain, heavy (Rain.level)
    const HEADWIND = 0xff3b30;   // wind arrow against the rider (tailwind: GRADE[0])
    // Road surface (docs/design-principles.md, Route): five clearly different colours; unknown is hatched.
    const SURF = [0x3d5cff, 0xb47cff, 0xe8a58a, 0xc0612b] as Array<Number>;   // asphalt, cobbles, gravel, trail
    const SURF_UNKNOWN_BG = 0x2a2a2a;
    const SURF_UNKNOWN_HATCH = 0x6a6a6a;
    const SEP = 0x262626;           // thin separators of the climbs list
    const OFF_LINE = 0x333333;      // a pager pill with nothing more that way: outline / text
    const OFF_TEXT = 0x444444;
    const GRADE = [0x22e06a, 0xc8f032, 0xffdd00, 0xff8f1f, 0xff3b30, 0xff2d95] as Array<Number>;

    // Safe area (docs/design-principles.md "Garmin overlays"): Garmin's pause frame (red / amber) eats the screen edges
    // and the page-swipe indicator covers the bottom. No text or markers outside these bounds; layout never moves.
    const SAFE_L = 24;
    const SAFE_R = 456;
    const SAFE_BOTTOM = 768;   // nothing below this y (bottom 32 px: page indicator / pause frame; seen on the device)
    const CLOCK_BASE = 764;    // status row (clock left, weather right), same on every screen; screens end above y 728

    const ICON_FLAG = 0;
    const ICON_MOUNTAIN = 1;
    const ICON_HEART = 2;
    const ICON_SUN = 3;
    const ICON_MOON = 4;
    const ICON_SIZE = 28;
    const ICON_GAP = 8;

    // Draw text whose baseline is at `baseline` (CSS-like placement, see tools/mkfont.py).
    function text(dc as Dc, x as Number, baseline as Number, font as Graphics.FontType, s as String, color as Number,
                  just as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT); // font cells would otherwise paint a background box
        dc.drawText(x, baseline - Graphics.getFontAscent(font), font, s, just);
    }

    function textW(dc as Dc, s as String, font as Graphics.FontType) as Number {
        return dc.getTextWidthInPixels(s, font);
    }

    // Number with optional unit and "~" (estimate) in one centred / left / right group, all on one baseline.
    // just: Graphics.TEXT_JUSTIFY_LEFT / CENTER / RIGHT relative to x.
    function value(dc as Dc, x as Number, baseline as Number, font as Graphics.FontType, num as String,
                   unitFont as Graphics.FontType or Null, unit as String or Null, color as Number, unitColor as Number, approx as Boolean,
                   tildeRaise as Number, just as Number) as Void {
        var tw = 0;
        var uw = 0;
        var nw = textW(dc, num, font);
        if (approx && unitFont != null) {
            tw = textW(dc, "~", unitFont) + 2;
        }
        if (unit != null && unitFont != null) {
            uw = textW(dc, unit, unitFont) + 4;
        }
        var total = tw + nw + uw;
        var x0 = x;
        if (just == Graphics.TEXT_JUSTIFY_CENTER) {
            x0 = x - total / 2;
        } else if (just == Graphics.TEXT_JUSTIFY_RIGHT) {
            x0 = x - total;
        }
        if (tw > 0 && unitFont != null) {
            text(dc, x0, baseline - tildeRaise, unitFont, "~", color, Graphics.TEXT_JUSTIFY_LEFT);
        }
        text(dc, x0 + tw, baseline, font, num, color, Graphics.TEXT_JUSTIFY_LEFT);
        if (uw > 0 && unitFont != null && unit != null) {
            text(dc, x0 + tw + nw + 4, baseline, unitFont, unit, unitColor, Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    // Index into `fonts` (largest first) of the numeral that makes the value group ("~" + number + unit) fit the column
    // box [boxL, boxR]. Two blocks side by side take the larger index of both, so they step down together (rule 11b).
    function fitK(dc as Dc, boxL as Number, boxR as Number, fonts as Array<Graphics.FontType>, num as String,
                  unitFont as Graphics.FontType, unit as String or Null, tildeFont as Graphics.FontType,
                  approx as Boolean) as Number {
        var tw = approx ? textW(dc, "~", tildeFont) + 1 : 0;
        var uw = (unit != null) ? textW(dc, unit, unitFont) + 4 : 0;
        var k = 0;
        while (k < fonts.size() - 1 && tw + textW(dc, num, fonts[k]) + uw > boxR - boxL) {
            k++;
        }
        return k;
    }

    // Value group ("~" + number + unit) in `font`, centred on cx and shifted into the box [boxL, boxR]. All on one
    // baseline; the "~" is drawn in `tildeFont`, top-aligned with the numeral (capH = cap height of `font`).
    function valueFit(dc as Dc, cx as Number, boxL as Number, boxR as Number, baseline as Number,
                      font as Graphics.FontType, capH as Number, num as String,
                      unitFont as Graphics.FontType, unit as String or Null, tildeFont as Graphics.FontType,
                      color as Number, unitColor as Number, approx as Boolean) as Void {
        var tw = approx ? textW(dc, "~", tildeFont) + 1 : 0;
        var uw = (unit != null) ? textW(dc, unit, unitFont) + 4 : 0;
        var nw = textW(dc, num, font);
        var total = tw + nw + uw;
        var x0 = cx - total / 2;
        x0 = (x0 + total > boxR) ? boxR - total : x0;
        x0 = (x0 < boxL) ? boxL : x0;
        if (tw > 0) {
            text(dc, x0, baseline - capH + 30, tildeFont, "~", color, Graphics.TEXT_JUSTIFY_LEFT);
        }
        text(dc, x0 + tw, baseline, font, num, color, Graphics.TEXT_JUSTIFY_LEFT);
        if (uw > 0 && unit != null) {
            text(dc, x0 + tw + nw + 4, baseline, unitFont, unit, unitColor, Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    // Colour c faded towards black: f/256 of it (f = 256: unchanged, 0: black). The Edge has no alpha blending: fades are
    // drawn in slices.
    function dim(c as Number, f as Number) as Number {
        var r = (((c >> 16) & 0xff) * f) / 256;
        var g = (((c >> 8) & 0xff) * f) / 256;
        var b = ((c & 0xff) * f) / 256;
        return (r << 16) | (g << 8) | b;
    }

    // Filled rectangle in the colour of a surface category (0..4, see Surface); unknown (4) = diagonal stripes; a value above 4
    // is a plain RGB colour (the GRADE strip of the climbs screen shares the strip code). f = brightness 0..256 (the fade at the
    // right end of the strips darkens both stripe colours).
    function surfaceRect(dc as Dc, cat as Number, x as Number, y as Number, w as Number, h as Number, f as Number) as Void {
        if (w <= 0) {
            return;
        }
        if (cat < 4 || cat > 4) {
            dc.setColor(dim((cat < 4) ? SURF[cat] : cat, f), BG);
            dc.fillRectangle(x, y, w, h);
            return;
        }
        dc.setColor(dim(SURF_UNKNOWN_BG, f), BG);
        dc.fillRectangle(x, y, w, h);
        dc.setClip(x, y, w, h);
        dc.setColor(dim(SURF_UNKNOWN_HATCH, f), BG);
        dc.setPenWidth(3);
        // stripes at fixed phase (x multiple of 8 from the left edge of the screen), so slices of one run line up
        for (var sx = (x - h) / 8 * 8; sx < x + w; sx += 8) {
            dc.drawLine(sx, y + h, sx + h, y);
        }
        dc.setPenWidth(1);
        dc.clearClip();
    }

    // One piece of a 30 px strip (SURFACE on Route, GRADE on the climb screen) at x xa, wd wide: black 2 px gap already taken off by
    // the caller. goesOn: the strip does not end here, so the last 56 px (up to x 456) fade to the background in slices (no alpha on the
    // Edge). Returns the end of the unfaded part (centre of the number inside = (xa + xe) / 2).
    function stripPiece(dc as Dc, cat as Number, xa as Number, wd as Number, y as Number, goesOn as Boolean) as Number {
        var fadeX = SAFE_R - 56;
        var xe = (goesOn && xa + wd > fadeX) ? ((xa > fadeX) ? xa : fadeX) : xa + wd;   // end of the unfaded part
        surfaceRect(dc, cat, xa, y, xe - xa, 30, 256);
        for (var sx = xe; sx < xa + wd; sx += 4) {   // the fade: slices, darker step by step
            var f = 256 * (SAFE_R - sx - 2) / 56;
            surfaceRect(dc, cat, sx, y, (sx + 4 > xa + wd) ? xa + wd - sx : 4, 30, (f < 12) ? 12 : f);
        }
        return xe;
    }

    // Icon + label as one group; anchor x with just (LEFT / CENTER / RIGHT). top = top of the 28 px label box.
    function iconLabel(dc as Dc, x as Number, top as Number, font as Graphics.FontType, kind as Number, s as String,
                       color as Number, just as Number) as Void {
        var total = ICON_SIZE + ICON_GAP + textW(dc, s, font);
        var x0 = x;
        if (just == Graphics.TEXT_JUSTIFY_CENTER) {
            x0 = x - total / 2;
        } else if (just == Graphics.TEXT_JUSTIFY_RIGHT) {
            x0 = x - total;
        }
        icon(dc, kind, x0, top, color);
        text(dc, x0 + ICON_SIZE + ICON_GAP, top + 23, font, s, color, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // Filled lightning bolt, 14 x 22 px, top left at (x, y) (Daylight battery row while charging).
    function bolt(dc as Dc, x as Number, y as Number, color as Number) as Void {
        dc.setColor(color, BG);
        dc.fillPolygon([[x + 9, y], [x, y + 13], [x + 6, y + 13], [x + 4, y + 22], [x + 14, y + 8], [x + 8, y + 8],
                        [x + 10, y]] as Array<Graphics.Point2D>);
    }

    function p(o as Number, v as Float) as Number {
        return o + (v * 1.16667 + 0.5).toNumber();
    }

    // Icons drawn from primitives in a 28x28 box at (x, y).
    // Heart, sun and moon have their own colours; flag and mountain take `color`.
    function icon(dc as Dc, kind as Number, x as Number, y as Number, color as Number) as Void {
        var c = color;
        if (kind == ICON_HEART) {
            c = HEART;
        } else if (kind == ICON_SUN) {
            c = SUNNY;
        } else if (kind == ICON_MOON) {
            c = MOON;
        }
        dc.setColor(c, BG);
        dc.setPenWidth(3);
        if (kind == ICON_FLAG) {
            // Filled pennant with a notched tail (convex pieces: rect + two triangles), pole below.
            dc.drawLine(p(x, 5.0), p(y, 22.0), p(x, 5.0), p(y, 3.5));
            dc.fillRectangle(p(x, 5.0), p(y, 3.5), p(x, 16.0) - p(x, 5.0), p(y, 13.5) - p(y, 3.5));
            dc.fillPolygon([[p(x, 16.0), p(y, 3.5)], [p(x, 20.0), p(y, 3.5)], [p(x, 16.0), p(y, 8.5)]] as Array<Graphics.Point2D>);
            dc.fillPolygon([[p(x, 16.0), p(y, 8.5)], [p(x, 20.0), p(y, 13.5)], [p(x, 16.0), p(y, 13.5)]] as Array<Graphics.Point2D>);
        } else if (kind == ICON_MOUNTAIN) {
            // Filled like the flag: two overlapping peaks, the valley between them stays visible.
            dc.fillPolygon([[p(x, 1.0), p(y, 21.0)], [p(x, 9.0), p(y, 6.5)], [p(x, 17.0), p(y, 21.0)]] as Array<Graphics.Point2D>);
            dc.fillPolygon([[p(x, 9.5), p(y, 21.0)], [p(x, 16.5), p(y, 9.5)], [p(x, 23.0), p(y, 21.0)]] as Array<Graphics.Point2D>);
        } else if (kind == ICON_HEART) {
            dc.fillCircle(p(x, 8.2), p(y, 9.3), 5);
            dc.fillCircle(p(x, 15.8), p(y, 9.3), 5);
            dc.fillPolygon([[p(x, 3.8), p(y, 11.0)], [p(x, 20.2), p(y, 11.0)], [p(x, 12.0), p(y, 21.0)]] as Array<Graphics.Point2D>);
        } else if (kind == ICON_SUN) {
            dc.fillCircle(p(x, 12.0), p(y, 12.0), 5);
            dc.setPenWidth(3);
            // 8 rays at radius 7.5..10 (x1.1667)
            dc.drawLine(p(x, 12.0), p(y, 2.0), p(x, 12.0), p(y, 4.5));
            dc.drawLine(p(x, 12.0), p(y, 19.5), p(x, 12.0), p(y, 22.0));
            dc.drawLine(p(x, 2.0), p(y, 12.0), p(x, 4.5), p(y, 12.0));
            dc.drawLine(p(x, 19.5), p(y, 12.0), p(x, 22.0), p(y, 12.0));
            dc.drawLine(p(x, 4.9), p(y, 4.9), p(x, 6.7), p(y, 6.7));
            dc.drawLine(p(x, 17.3), p(y, 17.3), p(x, 19.1), p(y, 19.1));
            dc.drawLine(p(x, 4.9), p(y, 19.1), p(x, 6.7), p(y, 17.3));
            dc.drawLine(p(x, 17.3), p(y, 6.7), p(x, 19.1), p(y, 4.9));
        } else {
            dc.fillCircle(p(x, 12.0), p(y, 12.5), 9);
            dc.setColor(BG, BG);
            dc.fillCircle(p(x, 17.0), p(y, 8.0), 8);
        }
        dc.setPenWidth(1);
    }

    // Off route: the warning curtain, 45 deg yellow stripes fading in from the top (a short one from the bottom) over the
    // black background (docs/design-principles.md rule 25). Draw it right after the clear, under all content.
    function offCurtain(dc as Dc) as Void {
        dc.setPenWidth(6);
        // top: a full-bright plateau, then 6 px bands (the stripe tips must be cut by the edge at full yellow)
        curtainBand(dc, 0, 18, 0, 132, 18);
        for (var d = 18; d < 132; d += 6) {
            curtainBand(dc, d, 6, d, 132, 18);
        }
        // bottom: the same in 2 px bands, d = distance from y 800
        curtainBand(dc, 794, 6, 0, 34, 6);
        for (var d = 6; d < 34; d += 2) {
            curtainBand(dc, 800 - d - 2, 2, d, 34, 6);
        }
        dc.clearClip();
        dc.setPenWidth(1);
    }

    // The stripes (centre lines x + y = k * 22) inside rows y..y+h, coloured for distance d from the screen edge:
    // full up to `plateau`, gone at `len`. Lines overshoot the band so their caps stay outside the clip.
    function curtainBand(dc as Dc, y as Number, h as Number, d as Number, len as Number, plateau as Number) as Void {
        var t = 1.0;
        if (d >= plateau) {
            t = Math.pow(1.0 - (d - plateau).toFloat() / (len - plateau), 1.6).toFloat();
        }
        var r = (((OFF >> 16) & 0xff) * t + 0.5).toNumber();
        var g = (((OFF >> 8) & 0xff) * t + 0.5).toNumber();
        var b = ((OFF & 0xff) * t + 0.5).toNumber();
        if (r < 0x0c && g < 0x0c && b < 0x0c) {
            return;
        }
        dc.setClip(0, y, 480, h);
        dc.setColor((r << 16) | (g << 8) | b, BG);
        var y0 = y - 8;
        var y1 = y + h + 8;
        for (var c = (y + 16) / 22 * 22; c <= 480 + y + h + 5; c += 22) {
            dc.drawLine(c - y0, y0, c - y1, y1);
        }
    }

    // Off route label: "OFF ROUTE" (l19, ink y 23..35) in a black pill (y 18..40) over the curtain, both centred on y 29:
    // the middle between Garmin's pause frame (y 2..13) and the first content (y 45).
    function offLabel(dc as Dc, font as Graphics.FontType) as Void {
        var w = textW(dc, "OFF ROUTE", font) + 28;
        dc.setColor(BG, BG);
        dc.fillRoundedRectangle(240 - w / 2, 18, w, 22, 11);
        text(dc, 240, 35, font, "OFF ROUTE", OFF, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // Small-field fallback: one big number (+ small label) in the built-in fonts.
    function fallback(dc as Dc, w as Number, h as Number, label as String, value as String) as Void {
        dc.setColor(FG, BG);
        var fonts = [Graphics.FONT_NUMBER_THAI_HOT, Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM,
                     Graphics.FONT_NUMBER_MILD] as Array<Graphics.FontType>;
        var lf = Graphics.FONT_XTINY;
        var lh = dc.getFontHeight(lf);
        var f = fonts[fonts.size() - 1];
        for (var i = 0; i < fonts.size(); i++) {
            if (dc.getFontHeight(fonts[i]) + lh <= h && dc.getTextWidthInPixels(value, fonts[i]) <= w - 8) {
                f = fonts[i];
                break;
            }
        }
        var top = (h - (lh + dc.getFontHeight(f))) / 2;
        dc.setColor(LABEL, BG);
        dc.drawText(w / 2, top, lf, label, Graphics.TEXT_JUSTIFY_CENTER);
        dc.setColor(FG, BG);
        dc.drawText(w / 2, top + lh, f, value, Graphics.TEXT_JUSTIFY_CENTER);
    }
}
