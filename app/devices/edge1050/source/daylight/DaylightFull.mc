import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// The arc screen of Daylight (tap on DAYLIGHT, or DAYLIGHT as the only block): half-circle day arc 00:00-24:00 with now tick
// and finish tick, sun left, the day's sun hours and the finish's sun line right under it, the four sun times in one row,
// BACK when a tap opened it (design-principles 26a). Holds its own fonts, so they are in memory only while this layout
// shows. The status row and the Off route look come from EpField.
class DaylightFull {
    private const CX = 240;
    private var _cy as Number = 0;  // centre of the arc (RouteLayout.arcTops)
    private const R = 186;
    private var _fBig as Graphics.FontType;   // Barlow Condensed Bold 120
    private var _fSun as Graphics.FontType;   // 40 (sun times)
    private var _fLbl17 as Graphics.FontType; // Barlow Bold 17 (sun-time labels)
    private var _ticks as DayTicks = new DayTicks();

    function initialize() {
        _fBig = WatchUi.loadResource(Rez.Fonts.n120) as Graphics.FontType;
        _fSun = WatchUi.loadResource(Rez.Fonts.n40) as Graphics.FontType;
        _fLbl17 = WatchUi.loadResource(Rez.Fonts.l17) as Graphics.FontType;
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
        return _cy - (r * Math.sin(ang(t))).toNumber();
    }

    private function arc(dc as Dc, a as Float, b as Float, color as Number) as Void {
        if (b <= a) {
            return;
        }
        dc.setColor(color, Gfx.BG);
        var da = (180.0 * (1.0 - a / 24.0)).toNumber();
        var db = (180.0 * (1.0 - b / 24.0)).toNumber();
        if (da > db) {
            dc.drawArc(CX, _cy, R, Graphics.ARC_CLOCKWISE, da, db);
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

    function draw(dc as Dc, m as RideModel, eta as Float or Null, fLbl as Graphics.FontType, fSub as Graphics.FontType,
                  back as Boolean) as Void {
        var tops = RouteLayout.arcTops(back);
        _cy = tops[0] + RouteLayout.ARC_H;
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
        Gfx.text(dc, CX, _cy - 120, fLbl, lbl, Gfx.LABEL, Graphics.TEXT_JUSTIFY_CENTER);
        Gfx.text(dc, CX, _cy - 2, _fBig, big, Gfx.FG, Graphics.TEXT_JUSTIFY_CENTER);

        if (sun.valid) {
            var base = _cy + RouteLayout.ARC_LINE;
            Gfx.text(dc, 24, base, fSub, Fmt.durTxt(sun.set - sun.rise) + " of sun today", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
            if (eta != null && m.hasCourse) {
                Gfx.text(dc, 456, base, fSub, sun.beforeText(eta), Gfx.DIST, Graphics.TEXT_JUSTIFY_RIGHT);
            }
        }
        sunRow(dc, m, tops[1]);
        if (back) {
            BackButton.draw(dc, fLbl);
        }
    }

    // Four columns in time order: colour chip, label, time; past ones grey. Column widths are fixed (label or "00:00"), the
    // free width is shared equally between the columns, so nothing jumps and nothing leaves x 24..456.
    private function sunRow(dc as Dc, m as RideModel, y as Number) as Void {
        var sun = m.sun;
        var ev = [sun.dawn, sun.rise, sun.set, sun.dusk] as Array<Float>;
        var names = ["FIRST LIGHT", "SUNRISE", "SUNSET", "LAST LIGHT"] as Array<String>;
        var chip = [Gfx.TWILIGHT, Gfx.GOLDEN, Gfx.GOLDEN, Gfx.TWILIGHT] as Array<Number>;
        var tw = Gfx.textW(dc, "00:00", _fSun);
        var w = new [4] as Array<Number>;
        var sum = 0;
        for (var i = 0; i < 4; i++) {
            var lw = Gfx.textW(dc, names[i], _fLbl17);
            w[i] = 14 + ((lw > tw) ? lw : tw);
            sum += w[i];
        }
        var x = 24;
        for (var i = 0; i < 4; i++) {
            var past = sun.valid && ev[i] < m.nowHours;
            dc.setColor(chip[i], Gfx.BG);
            dc.fillRoundedRectangle(x, y, 6, RouteLayout.SUN_ROW_H, 3);
            Gfx.text(dc, x + 14, y + 17, _fLbl17, names[i], past ? Gfx.SUBTLE : Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
            Gfx.text(dc, x + 14, y + 56, _fSun, sun.valid ? Fmt.hm(ev[i]) : "--", past ? Gfx.SUBTLE : Gfx.FG,
                     Graphics.TEXT_JUSTIFY_LEFT);
            x += w[i] + (432 - sum) / 3;
        }
    }
}
