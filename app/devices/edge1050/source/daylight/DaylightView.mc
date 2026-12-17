import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Screen 3 "Edge Unfucked: Day & ride": riding time, speed (avg | now | max), the day strip 00:00-24:00 (now cursor,
// finish cursor) with the four sun times under it, finish | battery. Four blocks with equal black gaps (rule 11a).
class DaylightView extends EpField {
    private var _fBig as Graphics.FontType = Graphics.FONT_XTINY;   // Barlow Condensed Bold 88 (big values in the halves)
    private var _fBig2 as Graphics.FontType = Graphics.FONT_XTINY;  // 72 (both halves step down to it when too wide)
    private var _fTime as Graphics.FontType = Graphics.FONT_XTINY;  // 72 (riding time, current speed)
    private var _fTab as Graphics.FontType = Graphics.FONT_XTINY;   // 52 (avg / max)
    private var _fSun as Graphics.FontType = Graphics.FONT_XTINY;   // 40 (sun times)
    private var _fLbl17 as Graphics.FontType = Graphics.FONT_XTINY; // Barlow Bold 17 (sun-time labels)
    private var _fLbl19 as Graphics.FontType = Graphics.FONT_XTINY; // Barlow Bold 19 (labels in the halves)
    private var _fUnit as Graphics.FontType = Graphics.FONT_XTINY;  // 44 (the "~")
    private var _bat as Battery = new Battery();
    private var _showBat as Boolean = true;      // setting "Show battery"
    private var _batRestored as Boolean = false;
    private const H_RIDE = 137;                  // block heights (first ink row .. row after the last)
    private const H_SPEED = 120;
    private const H_SUN = 128;
    private const H_FIN = 137;
    private const CL = 132;                      // centres of the finish and the battery half
    private const CR = 348;

    function initialize() {
        EpField.initialize();
        settingsChanged();
    }

    // Setting "Show battery" (default on; anything that is not a Boolean counts as on). Called at start and by
    // DaylightApp.onSettingsChanged; the next onUpdate draws the new screen.
    function settingsChanged() as Void {
        _showBat = DaylightSettingsMenu.flag("showBattery") && demoHide().find("battery") == null;
    }

    (:demo)
    private function demoHide() as String {
        var d = _demo;
        return (d != null) ? d.hide : "";
    }

    (:nodemo)
    private function demoHide() as String {
        return "";
    }

    function compute(info as Activity.Info) as Numeric or Duration or String or Null {
        var r = EpField.compute(info);
        if (_showBat) {
            updateBattery();
        }
        return r;
    }

    // Feed the battery model once per second (it samples once a minute and stores its window on every sample).
    private function updateBattery() as Void {
        var eta = _m.finishEta();
        var left = (eta != null) ? eta - _m.nowHours : null;
        if (demoBattery(left)) {
            return;
        }
        var st = System.getSystemStats();
        var now = Time.now().value();
        if (!_batRestored) {
            _batRestored = true;
            var d = null;
            try {
                d = Application.Storage.getValue("bat");
            } catch (e) {
                d = null;
            }
            _bat.restore(d, now, st.charging);
        }
        if (_bat.update(now, st.battery, st.charging, left)) {
            try {
                Application.Storage.setValue("bat", _bat.serialize() as Application.Storage.ValueType);
            } catch (e) {
            }
        }
    }

    // Demo builds replay a synthetic battery history of the scenario (nothing is stored); false = real data.
    (:demo)
    private function demoBattery(left as Float or Null) as Boolean {
        var d = _demo;
        if (d == null) {
            return false;
        }
        _bat = d.battery(left);
        return true;
    }

    (:nodemo)
    private function demoBattery(left as Float or Null) as Boolean {
        return false;
    }

    protected function loadFonts() as Void {
        EpField.loadFonts();
        _fBig = WatchUi.loadResource(Rez.Fonts.n88) as Graphics.FontType;
        _fBig2 = WatchUi.loadResource(Rez.Fonts.n72) as Graphics.FontType;
        _fTime = _fBig2;
        _fTab = WatchUi.loadResource(Rez.Fonts.n52) as Graphics.FontType;
        _fSun = WatchUi.loadResource(Rez.Fonts.n40) as Graphics.FontType;
        _fLbl17 = WatchUi.loadResource(Rez.Fonts.l17) as Graphics.FontType;
        _fLbl19 = WatchUi.loadResource(Rez.Fonts.l19) as Graphics.FontType;
        _fUnit = WatchUi.loadResource(Rez.Fonts.u44) as Graphics.FontType;
    }

    protected function fallbackLabel() as String {
        return "FINISH AT";
    }

    protected function fallbackValue() as String {
        var e = _m.finishEta();
        return (e != null) ? Fmt.hm(e) : "--";
    }

    protected function drawScreen(dc as Dc) as Void {
        var eta = _m.finishEta();
        var finish = _showBat || _m.hasCourse;   // the finish block exists with the battery or with a route
        var k = finishK(dc, eta);
        var h = [H_RIDE, H_SPEED, H_SUN] as Array<Number>;
        if (finish) {
            h.add(H_FIN - (CAPS[0] - CAPS[k]));   // a smaller numeral makes the block shorter, the inner gaps stay 16 px
        }
        var t = RouteLayout.spread(24, RouteLayout.STATUS_TOP, h);
        drawTime(dc, t[0]);
        drawSpeed(dc, t[1]);
        drawStrip(dc, t[2], eta);
        if (finish) {
            drawFinish(dc, t[3], eta, k);
        }
    }

    // ---- 1. riding time: label, the timer, the riding bar right under it, the line under the bar. t = first ink row.
    private function drawTime(dc as Dc, t as Number) as Void {
        Gfx.text(dc, 24, t + 16, _fLbl, "RIDING TIME", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 24, t + 83, _fTime, Fmt.timer(_m.timerMs), Gfx.FG, Graphics.TEXT_JUSTIFY_LEFT);
        var total = _m.elapsedMs;
        var f = (total > 0) ? _m.timerMs / total.toFloat() : 0.0;
        f = (f > 1.0) ? 1.0 : f;
        dc.setColor(0x4a4a4a, Gfx.BG);
        dc.fillRoundedRectangle(24, t + 95, 432, 10, 5);
        dc.setColor(Gfx.FG, Gfx.BG);
        var bw = (432 * f).toNumber();
        if (bw > 0) {
            dc.fillRoundedRectangle(24, t + 95, (bw < 10) ? 10 : bw, 10, 5);
        }
        var note = Fmt.ridingNote(_m.timerMs, total);   // stopped right-aligned, under the grey end of the bar
        Gfx.text(dc, 24, t + 133, _fSub, note[0], Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 456, t + 133, _fSub, note[1], Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
    }

    private function kmh(v as Float or Null) as String {
        return (v != null) ? (v * 3.6).format("%.1f") : "--";
    }

    // ---- 2. speed: AVG (grey) | SPEED KM/H (white, bigger) | MAX (grey), the cap tops level; under the current speed how
    // it compares with the average. t = first ink row. Rule 11b: label -> numeral 16 px, numeral -> note 16 px.
    private function drawSpeed(dc as Dc, t as Number) as Void {
        var mx = _m.maxSpeed;
        var avg = (_m.timerMs > 0) ? kmh(_m.avgSpeedMoving()) : "--";
        var max = (mx != null && mx > 0.0) ? kmh(mx) : "--";
        Gfx.text(dc, 24, t + 16, _fLbl, "AVG", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 240, t + 16, _fLbl, "SPEED KM/H", Gfx.LABEL, Graphics.TEXT_JUSTIFY_CENTER);
        Gfx.text(dc, 456, t + 16, _fLbl, "MAX", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        Gfx.text(dc, 24, t + 68, _fTab, avg, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 240, t + 83, _fTime, kmh(_m.speed), Gfx.FG, Graphics.TEXT_JUSTIFY_CENTER);
        Gfx.text(dc, 456, t + 68, _fTab, max, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        // note: ▲ above avg (green) / ▼ below avg (red) / at avg / stopped (grey)
        var v = _m.speed;
        if (v == null) {
            return;
        }
        var base = t + 116;
        var kv = v * 3.6;
        if (kv < 2.0 || _m.timerMs <= 0) {
            return;   // stopped: no note
        }
        var d = kv - _m.avgSpeedMoving() * 3.6;
        if (d > -0.05 && d < 0.05) {
            Gfx.text(dc, 240, base, _fSub, "at avg", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        var up = d > 0;
        var txt = (up ? d : -d).format("%.1f") + (up ? " above avg" : " below avg");
        var col = up ? Gfx.GRADE[0] : Gfx.HEADWIND;
        var x = 240 - (12 + 6 + Gfx.textW(dc, txt, _fSub)) / 2;
        dc.setColor(col, Gfx.BG);
        if (up) {
            dc.fillPolygon([[x + 6, base - 14], [x + 12, base - 2], [x, base - 2]] as Array<Graphics.Point2D>);
        } else {
            dc.fillPolygon([[x + 6, base - 1], [x + 12, base - 13], [x, base - 13]] as Array<Graphics.Point2D>);
        }
        Gfx.text(dc, x + 18, base, _fSub, txt, col, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // Whole day: 00:00 left, 24:00 right (night riding must show its real share).
    private function hx(t as Float) as Number {
        var c = (t < 0.0) ? 0.0 : ((t > 24.0) ? 24.0 : t);
        return 24 + (c * 432.0 / 24.0 + 0.5).toNumber();
    }

    // ---- 3. DAYLIGHT: the day strip 00:00-24:00 with the now cursor (white) and the finish cursor (cyan), and the four sun times in
    // one row under it. t = top of the cursors (first ink row).
    private function drawStrip(dc as Dc, top as Number, eta as Float or Null) as Void {
        Gfx.text(dc, 24, top + 16, _fLbl, "DAYLIGHT", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        var t = top + 28;   // the strip right under the label; t = top of the cursors
        var by = t + 8;
        var bh = 16;
        var sun = _m.sun;
        if (sun.valid) {
            var ts = [0.0, sun.dawn, sun.rise, sun.rise + 1.0, sun.set - 1.0, sun.set, sun.dusk, 24.0] as Array<Float>;
            var col = [Gfx.NIGHT, Gfx.TWILIGHT, Gfx.GOLDEN, Gfx.DAY, Gfx.GOLDEN, Gfx.TWILIGHT, Gfx.NIGHT] as Array<Number>;
            for (var i = 0; i < 7; i++) {
                var x1 = hx(ts[i]);
                var x2 = hx(ts[i + 1]);
                if (x2 <= x1) {
                    continue;
                }
                dc.setColor(col[i], Gfx.BG);
                dc.fillRectangle(x1, by, x2 - x1, bh);
            }
        } else {
            dc.setColor(0x222222, Gfx.BG);
            dc.fillRectangle(24, by, 432, bh);
        }
        dc.setColor(Gfx.FG, Gfx.BG);
        dc.fillRectangle(hx(_m.nowHours) - 2, by - 8, 4, bh + 16);
        if (eta != null) {
            dc.setColor(Gfx.DIST, Gfx.BG);   // plain cursor, same size as the white "now" one; the finish is always cyan
            dc.fillRectangle(hx(Fmt.dayHour(eta)) - 2, by - 8, 4, bh + 16);
        }

        // four columns in time order: colour chip, label, time; past ones grey. Column widths are fixed (label or "00:00"),
        // the free width is shared equally between the columns, so nothing jumps and nothing leaves x 24..456.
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
        var y = t + 42;   // the four times right under the strip
        for (var i = 0; i < 4; i++) {
            var past = sun.valid && ev[i] < _m.nowHours;
            dc.setColor(chip[i], Gfx.BG);
            dc.fillRoundedRectangle(x, y, 6, 58, 3);
            Gfx.text(dc, x + 14, y + 17, _fLbl17, names[i], past ? Gfx.SUBTLE : Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
            Gfx.text(dc, x + 14, y + 56, _fSun, sun.valid ? Fmt.hm(ev[i]) : "--", past ? Gfx.SUBTLE : Gfx.FG,
                     Graphics.TEXT_JUSTIFY_LEFT);
            x += w[i] + (432 - sum) / 3;
        }
    }

    private const CAPS = [62, 51] as Array<Number>;   // numeral cap heights of n88 / n72

    private function finishText(eta as Float or Null) as String {
        var e = _m.hasCourse ? eta : null;
        return (e != null) ? Fmt.hm(e) : "--";
    }

    // Numeral size of both halves (0 = n88, 1 = n72): both step down together when a value does not fit its half or the
    // two numbers would come closer than 24 px (the "~" of the battery value counts).
    private function finishK(dc as Dc, eta as Float or Null) as Number {
        if (!_showBat) {
            return 0;
        }
        var fin = finishText(eta);
        var fonts = [_fBig, _fBig2] as Array<Graphics.FontType>;
        for (var k = 0; k < 1; k++) {
            var wl = Gfx.textW(dc, fin, fonts[k]);
            var wr = batW(dc, fonts[k]);
            if ((CR - wr / 2) - (CL + wl / 2) >= 24 && wl <= 216 && wr <= 216) {
                return k;
            }
        }
        return 1;
    }

    // Note under the battery value. Without a finish estimate: "no route" only when no course is loaded; a course that is
    // loaded but not followed (off it, not reached) says nothing.
    private function batNote() as String {
        if (_bat.state == Battery.NOROUTE && _m.courseLoaded()) {
            return "";
        }
        return _bat.note();
    }

    // Width of the battery value: "~" + number (+ unit); empty before the finish = the time left in small units.
    private function batW(dc as Dc, font as Graphics.FontType) as Number {
        var w = _bat.approx() ? Gfx.textW(dc, "~", _fUnit) + 2 : 0;
        if (_bat.state != Battery.EMPTY) {
            return w + Gfx.textW(dc, _bat.big(), font);
        }
        var p = _bat.emptyParts();
        for (var i = 0; i < p.size(); i += 2) {
            w += Gfx.textW(dc, p[i], font) + Gfx.textW(dc, p[i + 1], _fUnit) + 4 + ((i > 0) ? 6 : 0);
        }
        return w;
    }

    // The battery value centred on cx, all on one baseline: "~" top-aligned with the numeral, units small after each number.
    private function drawBat(dc as Dc, cx as Number, base as Number, font as Graphics.FontType, cap as Number,
                             color as Number) as Void {
        if (_bat.state != Battery.EMPTY) {
            Gfx.value(dc, cx, base, font, _bat.big(), _fUnit, null, color, color, _bat.approx(), cap - 30,
                      Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        var x = cx - batW(dc, font) / 2;
        Gfx.text(dc, x, base - cap + 30, _fUnit, "~", color, Graphics.TEXT_JUSTIFY_LEFT);
        x += Gfx.textW(dc, "~", _fUnit) + 2;
        var p = _bat.emptyParts();
        for (var i = 0; i < p.size(); i += 2) {
            x += (i > 0) ? 6 : 0;
            Gfx.text(dc, x, base, font, p[i], color, Graphics.TEXT_JUSTIFY_LEFT);
            x += Gfx.textW(dc, p[i], font);
            Gfx.text(dc, x + 2, base, _fUnit, p[i + 1], color, Graphics.TEXT_JUSTIFY_LEFT);
            x += Gfx.textW(dc, p[i + 1], _fUnit) + 4;
        }
    }

    // ---- 3. estimated finish (left half, centred) | battery (right half, centred), no divider. t = first ink row.
    // Rule 11b: label -> numeral top and numeral baseline -> note top are both 16 px; both halves share the baselines and
    // step down together (k).
    private function drawFinish(dc as Dc, t as Number, eta as Float or Null, k as Number) as Void {
        var fc = Gfx.DIST;   // the finish is always blue, also after sunset / midnight
        var e = _m.hasCourse ? eta : null;
        var fin = finishText(eta);
        var b = _bat;
        var cl = _showBat ? CL : 240;
        var fonts = [_fBig, _fBig2] as Array<Graphics.FontType>;
        var base = t + 42 + CAPS[k];
        var note = base + 33;
        // the two notes keep >= 16 px between them; else both step down to the label font
        var nl = (e != null && _m.sun.valid) ? _m.sun.beforeText(e) : "";
        var nf = _fSub;
        if (_showBat) {
            var d = (CR - Gfx.textW(dc, batNote(), _fSub) / 2) - (cl + Gfx.textW(dc, nl, _fSub) / 2);
            nf = (d < 16) ? _fLbl19 : _fSub;
        }
        Gfx.iconLabel(dc, cl, t - 2, _fLbl19, Gfx.ICON_FLAG, "ESTIMATED FINISH", fc, Graphics.TEXT_JUSTIFY_CENTER);
        Gfx.text(dc, cl, base, fonts[k], fin, fc, Graphics.TEXT_JUSTIFY_CENTER);
        if (nl.length() > 0) {
            Gfx.text(dc, cl, note, nf, nl, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
        }
        if (!_showBat) {
            return;
        }
        var st = b.state;
        var vc = Gfx.FG;   // the state is the colour of the value: white ok, yellow tight, red empty, green charging
        if (st == Battery.CHARGING) {
            vc = Gfx.GRADE[0];
        } else if (st == Battery.EMPTY) {
            vc = Gfx.HEADWIND;
        } else if (st == Battery.TIGHT) {
            vc = Gfx.OFF;
        }
        Gfx.text(dc, CR, t + 21, _fLbl19, b.label(), Gfx.LABEL, Graphics.TEXT_JUSTIFY_CENTER);   // same baseline as the finish label
        drawBat(dc, CR, base, fonts[k], CAPS[k], vc);
        Gfx.text(dc, CR, note, nf, batNote(), Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
    }
}
