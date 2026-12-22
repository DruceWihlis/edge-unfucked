import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// Daylight screen when DAYLIGHT is the only block: half-circle day arc 00:00-24:00 with now tick and finish tick, sun left,
// chronological list of the four sun times (design-principles 26a); no ESTIMATED FINISH block, only the cyan tick. Holds its own big fonts,
// so they are in memory only while this layout shows. The status row and the Off route look come from EpField.
class DaylightFull {
    private const CX = 240;
    private const DY = 4;          // whole layout: a tick at 12:00 stays at FIELD_TOP, clear of the Off route label
    private const CY = 254;        // 250 + DY
    private const R = 186;
    private var _fBig as Graphics.FontType;   // Barlow Condensed Bold 120
    private var _fRow as Graphics.FontType;   // 52
    private var _ticks as DayTicks = new DayTicks();

    function initialize() {
        _fBig = WatchUi.loadResource(Rez.Fonts.n120) as Graphics.FontType;
        _fRow = WatchUi.loadResource(Rez.Fonts.t52) as Graphics.FontType;
    }

    // Angle (radians) of clock time t on the half circle: 00:00 = left, 12:00 = top, 24:00 = right.
    private function ang(t as Float) as Float {
        var c = (t < 0.0) ? 0.0 : ((t > 24.0) ? 24.0 : t);
        return (3.14159265 * (1.0 - c / 24.0)).toFloat();
    }

    // Clock time t as pixels along the arc.
    private function along(t as Float) as Number {
        return (3.14159265 * R * t / 24.0).toNumber();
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

    // A radial mark across the arc with a background outline; part = DayTicks.UPPER: its outer half, LOWER: the inner half.
    private function tick(dc as Dc, t as Float, color as Number, part as Number) as Void {
        var r1 = (part == DayTicks.UPPER) ? R + 4 : R - 20;
        var r2 = (part == DayTicks.LOWER) ? R - 4 : R + 20;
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

    function draw(dc as Dc, m as RideModel, eta as Float or Null, fLbl as Graphics.FontType) as Void {
        var sun = m.sun;
        var nowH = m.nowHours;
        var fc = Gfx.DIST;   // the finish is always cyan, also after sunset / midnight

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
        // close together they split like on the strip (rule 26b): now = outer half, finish = inner half
        var fin = (eta != null) ? Fmt.dayHour(eta) : -1.0;
        _ticks.place([along(nowH), -1, -1, (eta != null) ? along(fin) : -1] as Array<Number>, along(24.0));
        tick(dc, nowH, Gfx.FG, _ticks.part[DayTicks.NOW]);
        if (eta != null) {   // finish cursor: the same tick in the finish colour, no label
            tick(dc, fin, fc, _ticks.part[DayTicks.FINISH]);
        }
        dc.setAntiAlias(false);

        // ---- centre: sun left; dusk (sunset..last light): time since sunset; night / before sunrise: time to sunrise
        var lbl = "SUN LEFT";
        var big = "--";
        if (sun.valid) {
            var left = sun.set - nowH;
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
        Gfx.text(dc, CX, CY - 120, fLbl, lbl, Gfx.LABEL, Graphics.TEXT_JUSTIFY_CENTER);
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
            var top = 288 + DY + i * 55;
            var tc = (sun.valid && ev[i] < nowH) ? Gfx.SUBTLE : Gfx.FG;
            if (i == next) {
                dc.setColor(0x222222, Gfx.BG);
                dc.fillRoundedRectangle(10, top, 460, 52, 10);
            }
            dc.setColor(chip[i], Gfx.BG);
            dc.fillRoundedRectangle(24, top + 8, 10, 36, 3);
            Gfx.text(dc, 50, top + 36, fLbl, names[i], tc, Graphics.TEXT_JUSTIFY_LEFT);
            Gfx.text(dc, 456, top + 40, _fRow, sun.valid ? Fmt.hm(ev[i]) : "--", tc, Graphics.TEXT_JUSTIFY_RIGHT);
        }
    }
}
