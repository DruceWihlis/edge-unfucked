import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// Screen 3 "Edge Unfucked: Daylight": half-circle day arc 00:00-24:00
// with now tick and finish tick, sun left, chronological list of the four sun times, finish ETA at the current pace.
class DaylightView extends EpField {
    const CX = 240;
    const CY = 250;
    const R = 186;
    private var _fBig as Graphics.FontType = Graphics.FONT_XTINY;   // Barlow Condensed Bold 120
    private var _fMid as Graphics.FontType = Graphics.FONT_XTINY;   // 96
    private var _fRow as Graphics.FontType = Graphics.FONT_XTINY;   // 52

    function initialize() {
        EpField.initialize();
    }

    protected function loadFonts() as Void {
        EpField.loadFonts();
        _fBig = WatchUi.loadResource(Rez.Fonts.n120) as Graphics.FontType;
        _fMid = WatchUi.loadResource(Rez.Fonts.n96) as Graphics.FontType;
        _fRow = WatchUi.loadResource(Rez.Fonts.t52) as Graphics.FontType;
    }

    protected function fallbackLabel() as String {
        return "FINISH AT";
    }

    protected function fallbackValue() as String {
        var e = _m.finishEta();
        return (e != null) ? Fmt.hm(e) : "--";
    }

    // Angle (radians) of clock time t on the half circle: 00:00 = left, 12:00 = top, 24:00 = right.
    private function ang(t as Float) as Float {
        var c = (t < 0.0) ? 0.0 : ((t > 24.0) ? 24.0 : t);
        return (3.14159265 * (1.0 - c / 24.0)).toFloat();
    }

    private function px(t as Float, r as Number) as Number {
        return CX + (r * Math.cos(ang(t))).toNumber();
    }

    private function py(t as Float, r as Number) as Number {
        return CY - (r * Math.sin(ang(t))).toNumber();
    }

    private function arc(dc as Dc, a as Float, b as Float, color as Number) as Void {
        if (b <= a) {
            return;
        }
        dc.setColor(color, Gfx.BG);
        var da = (180.0 * (1.0 - a / 24.0)).toNumber();
        var db = (180.0 * (1.0 - b / 24.0)).toNumber();
        if (da > db) {
            dc.drawArc(CX, CY, R, Graphics.ARC_CLOCKWISE, da, db);
        }
    }

    private function tick(dc as Dc, t as Float, color as Number, r1 as Number, r2 as Number) as Void {
        dc.setColor(Gfx.BG, Gfx.BG);
        dc.setPenWidth(9);
        dc.drawLine(px(t, r1), py(t, r1), px(t, r2), py(t, r2));
        dc.setColor(color, Gfx.BG);
        dc.setPenWidth(5);
        dc.drawLine(px(t, r1), py(t, r1), px(t, r2), py(t, r2));
        dc.fillCircle(px(t, r1), py(t, r1), 2);
        dc.fillCircle(px(t, r2), py(t, r2), 2);
        dc.setPenWidth(1);
    }

    protected function drawScreen(dc as Dc) as Void {
        var sun = _m.sun;
        var nowH = _m.nowHours;
        var eta = _m.finishEta();
        var fc = Gfx.DIST;   // the finish is always blue, also after sunset / midnight
        var left = sun.set - nowH;

        // ---- arc
        dc.setAntiAlias(true);
        dc.setPenWidth(24);
        if (sun.valid) {
            var t = [0.0, sun.dawn, sun.rise, sun.rise + 1.0, sun.set - 1.0, sun.set, sun.dusk, 24.0] as Array<Float>;
            var col = [Gfx.NIGHT, Gfx.TWILIGHT, Gfx.GOLDEN, Gfx.DAY, Gfx.GOLDEN, Gfx.TWILIGHT, Gfx.NIGHT] as Array<Number>;
            for (var i = 0; i < 7; i++) {
                arc(dc, t[i], t[i + 1], col[i]);
            }
        } else {
            arc(dc, 0.0, 24.0, 0x222222);
        }
        dc.setPenWidth(1);
        tick(dc, nowH, Gfx.FG, R - 20, R + 20);

        // ---- finish cursor: same tick as "now", in the finish colour (no label)
        if (eta != null) {
            tick(dc, Fmt.dayHour(eta), fc, R - 20, R + 20);
        }

        // ---- centre: sun left
        // day: sun left; dusk (sunset..last light): time since sunset; night / before sunrise: time to sunrise
        var lbl = "SUN LEFT";
        var big = "--";
        if (sun.valid) {
            if (nowH < sun.rise || nowH > sun.dusk) {
                lbl = "SUNRISE IN";
                big = Fmt.dur(sun.rise - nowH + ((nowH > sun.dusk) ? 24.0 : 0.0));
            } else if (left > 0.0) {
                big = Fmt.dur(left);
            } else {
                lbl = "AFTER SUNSET";
                big = Fmt.dur(-left);
            }
        }
        Gfx.text(dc, CX, CY - 120, _fLbl, lbl, Gfx.LABEL, Graphics.TEXT_JUSTIFY_CENTER);
        Gfx.text(dc, CX, CY - 2, _fBig, big, Gfx.FG, Graphics.TEXT_JUSTIFY_CENTER);

        // ---- four sun times in time order; past grey, next one highlighted
        var ev = [sun.dawn, sun.rise, sun.set, sun.dusk] as Array<Float>;
        var names = ["FIRST LIGHT", "SUNRISE", "SUNSET", "LAST LIGHT"] as Array<String>;
        var chip = [Gfx.TWILIGHT, Gfx.GOLDEN, Gfx.GOLDEN, Gfx.TWILIGHT] as Array<Number>;
        var next = -1;
        if (sun.valid) {
            for (var i = 3; i >= 0; i--) {
                if (ev[i] >= nowH) {
                    next = i;
                }
            }
        }
        for (var i = 0; i < 4; i++) {
            var top = 288 + i * 55;
            var past = sun.valid && ev[i] < nowH;
            var tc = past ? Gfx.SUBTLE : Gfx.FG;
            if (i == next) {
                dc.setColor(0x222222, Gfx.BG);
                dc.fillRoundedRectangle(10, top, 460, 52, 10);
            }
            dc.setColor(chip[i], Gfx.BG);
            dc.fillRoundedRectangle(24, top + 8, 10, 36, 3);
            Gfx.text(dc, 50, top + 36, _fLbl, names[i], tc, Graphics.TEXT_JUSTIFY_LEFT);
            Gfx.text(dc, 456, top + 40, _fRow, sun.valid ? Fmt.hm(ev[i]) : "--", tc, Graphics.TEXT_JUSTIFY_RIGHT);
        }

        // ---- finish at current pace (only with a route)
        if (!_m.hasCourse) {
            return;
        }
        Gfx.iconLabel(dc, 24, 561, _fLbl, Gfx.ICON_FLAG, "ESTIMATED FINISH", fc, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 24, 672, _fMid, (eta != null) ? Fmt.hm(eta) : "--", fc, Graphics.TEXT_JUSTIFY_LEFT);
        if (eta != null && sun.valid) {
            Gfx.text(dc, 24, 702, _fSub, sun.beforeText(eta), Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        }
    }
}
