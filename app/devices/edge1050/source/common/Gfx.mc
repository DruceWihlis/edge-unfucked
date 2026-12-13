import Toybox.Graphics;
import Toybox.Lang;

// Colours, text placement by baseline, icons and the off-route overlay.
// All layout coordinates are device pixels (480x800).
module Gfx {
    const BG = 0x000000;
    const FG = 0xffffff;
    const LABEL = 0xe2e2e2;
    const DIM = 0x8c8c8c;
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
    const RAIN_TXT = 0x33ccff;
    const HEADWIND = 0xff3b30;   // wind arrow against the rider (tailwind: GRADE[0])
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

    // Value group ("~" + number + unit) fitted into the column box [boxL, boxR]: centred on cx, shifted into the box,
    // and the numeral steps down through `fonts` (largest first) until the group fits. All on one baseline; the "~" is drawn
    // in `tildeFont`, top-aligned with the numeral (capH = cap height of each numeral font, same order as `fonts`).
    function valueFit(dc as Dc, cx as Number, boxL as Number, boxR as Number, baseline as Number,
                      fonts as Array<Graphics.FontType>, capH as Array<Number>, num as String,
                      unitFont as Graphics.FontType, unit as String or Null, tildeFont as Graphics.FontType,
                      color as Number, unitColor as Number, approx as Boolean) as Void {
        var tw = approx ? textW(dc, "~", tildeFont) + 1 : 0;
        var uw = (unit != null) ? textW(dc, unit, unitFont) + 4 : 0;
        var k = 0;
        while (k < fonts.size() - 1 && tw + textW(dc, num, fonts[k]) + uw > boxR - boxL) {
            k++;
        }
        var nw = textW(dc, num, fonts[k]);
        var total = tw + nw + uw;
        var x0 = cx - total / 2;
        x0 = (x0 + total > boxR) ? boxR - total : x0;
        x0 = (x0 < boxL) ? boxL : x0;
        if (tw > 0) {
            text(dc, x0, baseline - capH[k] + 30, tildeFont, "~", color, Graphics.TEXT_JUSTIFY_LEFT);
        }
        text(dc, x0 + tw, baseline, fonts[k], num, color, Graphics.TEXT_JUSTIFY_LEFT);
        if (uw > 0 && unit != null) {
            text(dc, x0 + tw + nw + 4, baseline, unitFont, unit, unitColor, Graphics.TEXT_JUSTIFY_LEFT);
        }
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

    // "Off route" pill (top right). Drawn last; the layout below never moves. Same gap to the screen edge on the right
    // and on top (24 px = the pause frame + margin, see design-principles #11): right edge x 456, top y 24.
    function offRoute(dc as Dc, w as Number, h as Number, font as Graphics.FontType) as Void {
        dc.setColor(OFF, BG);
        var tw = textW(dc, "Off route", font);
        var pw = tw + 28;
        var x = SAFE_R - pw;   // right edge on the safe line
        dc.fillRoundedRectangle(x, SAFE_L, pw, 34, 8);
        // centred: horizontally by the text width (the font adds a trailing advance of ~2 px), vertically by the cap
        // height of the font (caps span baseline-16 .. baseline), pill centre y = 41
        text(dc, x + pw / 2 - 1, SAFE_L + 17 + 7, font, "Off route", BG, Graphics.TEXT_JUSTIFY_CENTER);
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
