import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Screen 3 "Edge Unfucked: Daylight": speed (bar with avg / max marks), riding time | estimated finish, the day strip
// 00:00-24:00 (now, battery-empty and finish cursors), today's rain on the same scale, battery bar. Speed, riding time and battery can
// be switched off in the settings: the other blocks keep their look and share the space with equal black gaps (rule 11a).
// DAYLIGHT is always there; left alone it takes the whole screen (DaylightFull), which a tap on DAYLIGHT also opens.
class DaylightView extends EpField {
    private var _fTime as Graphics.FontType = Graphics.FONT_XTINY;  // Barlow Condensed Bold t60 (digits; speed, riding time, finish)
    private var _fTime2 as Graphics.FontType or Null = null;        // 52, loaded only when timer and finish would touch
    private var _bat as Battery = new Battery();
    private var _showSpeed as Boolean = true;    // setting "Show speed"
    private var _showRide as Boolean = true;     // setting "Show riding time"
    private var _showBat as Boolean = true;      // setting "Show battery"
    private var _batRestored as Boolean = false;
    private var _showPhone as Boolean = true;    // setting "Show phone battery" (part of the battery block)
    private var _phone as Battery = new Battery();       // the phone's battery, fed with the answers of the companion app
    private var _link as PhoneLink = new PhoneLink();    // when to ask it, and whether its row exists
    private var _marks as DayMarks = new DayMarks();   // the triangles of the day strip and the rain bar
    private var _offBase as Number = 43;   // baseline of the OFF ROUTE badge
    private var _rainSeen as Boolean = false;    // there has been rain data for today: the RAIN block stays
    private var _arcOpen as Boolean = false;     // the arc screen, opened with a tap on DAYLIGHT
    private var _dayTop as Number = -1;          // tops of the DAYLIGHT / RAIN blocks as drawn last, -1 = not on the screen
    private var _rainTop as Number = -1;
    private var _phoneRestored as Boolean = false;
    private var _fDiff as Graphics.FontType = Graphics.FONT_XTINY;   // Barlow Bold 33: the difference to the average speed
    private var _blockFonts as Boolean = false;  // _fTime is loaded
    private var _full as DaylightFull or Null = null;   // the full-screen layout with its fonts, only while it shows

    function initialize() {
        EpField.initialize();
        _link.opened(System.getTimer());
        demoArc();
        restoreLink();     // the first frame is drawn before the first compute(): the PHONE row must be there already
        settingsChanged();
    }

    (:demo)
    private function demoArc() as Void {
        var d = _demo;
        _arcOpen = d != null && d.arcOpen;
    }

    (:nodemo)
    private function demoArc() as Void {}

    // Settings "Show speed" / "Show riding time" / "Show battery" (default on; anything that is not a Boolean counts as on).
    // Called at start and by DaylightApp.onSettingsChanged; the next onUpdate draws the new screen, so the battery is read here
    // too (that frame can come before compute()).
    function settingsChanged() as Void {
        _showSpeed = DaylightSettingsMenu.flag("showSpeed") && demoHide().find("speed") == null;
        _showRide = DaylightSettingsMenu.flag("showRidingTime") && demoHide().find("ride") == null;
        _showBat = DaylightSettingsMenu.flag("showBattery") && demoHide().find("battery") == null;
        _showPhone = DaylightSettingsMenu.flag("showPhone");
        if (_showBat) {
            updateBattery();
        }
    }

    // Does the app answer on this phone (stored memory)? Demo builds have their own row.
    (:nodemo)
    private function restoreLink() as Void {
        var d = null;
        try {
            d = Application.Storage.getValue("phone");
        } catch (e) {
            d = null;
        }
        _link.restore(d);
    }

    (:demo)
    private function restoreLink() as Void {}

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
            updatePhone(info);
        }
        return r;
    }

    // Feed the battery model once per second (it samples once a minute and stores its window on every sample).
    private function updateBattery() as Void {
        var left = hoursLeft();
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

    // The phone's row and forecast, once per second (EpField asks the app). Demo builds never ask.
    (:nodemo)
    private function updatePhone(info as Activity.Info) as Void {
        var st = info.timerState;
        if (_link.tick(st != null && st != Activity.TIMER_STATE_OFF)) {
            storeLink();
        }
        var connected = System.getDeviceSettings().phoneConnected;
        _link.watch(connected, System.getTimer());
        _phone.refresh(hoursLeft());
    }

    (:demo)
    private function updatePhone(info as Activity.Info) as Void {}

    protected function asksHidden() as Boolean {
        return _showBat && _showPhone;
    }

    protected function onPhoneAsked(now as Number) as Void {
        _link.asked(now);
    }

    protected function onPhoneReply(code as Number, data as Object or Null) as Void {
        if (!_showBat || !_showPhone) {
            return;
        }
        var lv = PhoneLink.level(code, data);
        if (lv != null) {
            var now = Time.now().value();
            var plugged = PhoneLink.charging(data);
            restorePhone(now, plugged);
            if (_phone.update(now, lv, plugged, hoursLeft())) {
                try {
                    Application.Storage.setValue("pbat", _phone.serialize() as Application.Storage.ValueType);
                } catch (e) {
                }
            }
        }
        if (_link.answered(lv != null, System.getTimer())) {
            storeLink();
        }
    }

    // The readings from before a restart of the Edge: the forecast goes on instead of measuring for 20 min again.
    private function restorePhone(now as Number, plugged as Boolean) as Void {
        if (_phoneRestored) {
            return;
        }
        _phoneRestored = true;
        var d = null;
        try {
            d = Application.Storage.getValue("pbat");
        } catch (e) {
            d = null;
        }
        _phone.restore(d, now, plugged);
    }

    private function storeLink() as Void {
        try {
            Application.Storage.setValue("phone", _link.serialize() as Application.Storage.ValueType);
        } catch (e) {
        }
    }

    // Hours to the estimated finish, null without a route.
    private function hoursLeft() as Float or Null {
        var eta = _m.finishEta();
        return (eta != null) ? eta - _m.nowHours : null;
    }

    (:nodemo)
    private function phoneRow() as Boolean {
        return _showBat && _showPhone && _link.row;
    }

    (:nodemo)
    private function phoneState() as Number {
        return _link.state(System.getTimer());
    }

    (:demo)
    private function phoneRow() as Boolean {
        var d = _demo;
        return _showBat && _showPhone && d != null && d.phoneMode.length() > 0;
    }

    (:demo)
    private function phoneState() as Number {
        var d = _demo;
        return (d != null) ? d.phoneState() : PhoneLink.FRESH;
    }

    // Demo builds replay a synthetic battery history of the scenario (nothing is stored); false = real data.
    (:demo)
    private function demoBattery(left as Float or Null) as Boolean {
        var d = _demo;
        if (d == null) {
            return false;
        }
        _bat = d.battery(left);
        _phone = d.phone(left);
        return true;
    }

    (:nodemo)
    private function demoBattery(left as Float or Null) as Boolean {
        return false;
    }

    // Only one of the two layouts' font sets is held at a time (memory budget of the field).
    private function useBlockFonts() as Void {
        _full = null;
        if (!_blockFonts) {
            _fTime = WatchUi.loadResource(Rez.Fonts.t60) as Graphics.FontType;
            _fDiff = WatchUi.loadResource(Rez.Fonts.b33) as Graphics.FontType;
            _blockFonts = true;
        }
    }

    private function useFullScreen() as DaylightFull {
        if (_blockFonts) {
            _fTime = Graphics.FONT_XTINY;
            _fDiff = Graphics.FONT_XTINY;
            _fTime2 = null;
            _blockFonts = false;
        }
        var full = _full;
        if (full == null) {
            full = new DaylightFull();
            _full = full;
        }
        return full;
    }

    protected function closeOverlays() as Void {
        EpField.closeOverlays();
        _arcOpen = false;
    }

    protected function fallbackLabel() as String {
        return "FINISH AT";
    }

    protected function fallbackValue() as String {
        var e = _m.finishEta();
        return (e != null) ? Fmt.hm(e) : "--";
    }

    // The DAYLIGHT block opens the arc screen (BACK closes it), the RAIN block the RAIN screen; the status row is EpField's.
    function onTapAt(x as Number, y as Number) as Boolean {
        if (rainZone(x, y)) {
            return EpField.onTapAt(x, y);
        }
        if (_rainOpen || !canTap()) {
            return false;
        }
        var hit = RouteLayout.dayHit(x, y, _dayTop, _rainTop);
        if (_arcOpen) {
            if (!RouteLayout.surfBackHit(x, y)) {
                return false;
            }
            _arcOpen = false;
        } else if (hit == 1) {
            _arcOpen = true;
        } else if (hit == 2) {
            toggleRain();
        } else {
            return false;
        }
        WatchUi.requestUpdate();
        return true;
    }

    protected function drawScreen(dc as Dc) as Void {
        var eta = _m.finishEta();
        _rainSeen = _rainSeen || Rain.hasToday(_m.rain);
        var t = RouteLayout.daylightTops(_showSpeed, _showRide, _showBat, phoneRow(), _rainSeen);
        _dayTop = -1;
        _rainTop = -1;
        if (t == null || _arcOpen) {   // all other blocks off (no BACK), or opened by a tap
            useFullScreen().draw(dc, _m, eta, _fLbl, _fSub, t != null);
            _offBase = RouteLayout.FIELD_TOP + 16;   // where it is on the other screens
            return;
        }
        useBlockFonts();
        // on the line of SPEED KM/H; without that block the same place if the first block starts under it, else in the middle of
        // the gap above the first block
        var firstTop = t[_showSpeed ? 0 : (_showRide ? 1 : 2)];
        _offBase = (_showSpeed || firstTop >= 56) ? RouteLayout.FIELD_TOP + 16 : firstTop / 2 + 8;
        if (_showSpeed) {
            drawSpeed(dc, t[0]);
        }
        if (_showRide) {
            drawTime(dc, t[1], eta);
        }
        drawStrip(dc, t[2], eta);
        _dayTop = t[2];
        if (_rainSeen) {
            drawRainBar(dc, t[3]);
            _rainTop = t[3];
        }
        if (_showBat) {
            var known = _bat.samples() > 0;   // never a made-up 0 %
            if (phoneRow()) {   // one block of two identical rows, the Edge always on top
                drawBattery(dc, t[4], _bat, "EDGE", known, Gfx.HEADWIND, 0x5a1410);
                drawPhone(dc, t[4] + RouteLayout.DAY_BAT_ROW, phoneState());
            } else {
                drawBattery(dc, t[4], _bat, "BATTERY", known, Gfx.HEADWIND, 0x5a1410);
            }
        }
    }

    protected function drawOff(dc as Dc) as Void {
        Gfx.offBadge(dc, _fLbl, Gfx.SAFE_R - Gfx.OFF_W, _offBase);
    }

    // Skeleton of the speed and riding blocks (rule 11b): label ink top t, label baseline t + 16, numeral baseline 16 + cap
    // (43) under it, the bar 12 px under the numeral baseline, the note line under the bar.
    private const NUM_BASE = 75;
    private const NOTE_BASE = 129;   // note baseline: 42 under the bar top

    // ---- 1. SPEED KM/H: label, the speed, the difference to the average right of it (centred on the cap height), a 0-60 bar
    // with the avg (grey: cyan belongs to the finish) and max (orange) marks, their values under the marks. t = first ink row.
    private function drawSpeed(dc as Dc, t as Number) as Void {
        backing(dc, 24, t + 16, "SPEED KM/H");
        Gfx.text(dc, 24, t + 16, _fLbl, "SPEED KM/H", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        var base = t + NUM_BASE;
        var v = _m.speed;
        Gfx.text(dc, 24, base, _fTime, (v != null) ? (v * 3.6).format("%.1f") : "--", Gfx.FG, Graphics.TEXT_JUSTIFY_LEFT);
        var kv = (v != null) ? v * 3.6 : 0.0;
        var mx = _m.maxSpeed;
        var kmax = (mx != null && mx > 0.0) ? mx * 3.6 : null;
        var kavg = (_m.timerMs > 0) ? _m.avgSpeedMoving() * 3.6 : null;
        // difference to the moving average: ▲ above (green) / ▼ below (red) / at avg (grey); nothing while stopped
        if (v != null && kavg != null && kv >= 2.0) {
            var d = kv - kavg;
            var dy = base - 10;   // cap height 23, centred on the numeral's
            if (d > -0.05 && d < 0.05) {
                if (_m.offRoute()) {
                    var aw = Gfx.textW(dc, "at avg", _fDiff);
                    Gfx.plate(dc, 456 - aw - 10, dy - 28, aw + 20, 37);
                }
                Gfx.text(dc, 456, dy, _fDiff, "at avg", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
            } else {
                var upw = d > 0;
                var txt = (upw ? d : -d).format("%.1f") + (upw ? " above avg" : " below avg");
                var col = upw ? Gfx.GRADE[0] : Gfx.HEADWIND;
                var x = 456 - Gfx.textW(dc, txt, _fDiff) - 26;
                if (_m.offRoute()) {
                    Gfx.plate(dc, x - 8, dy - 28, 456 - x + 16, 37);
                }
                dc.setColor(col, Gfx.BG);
                if (upw) {
                    dc.fillPolygon([[x + 9, dy - 21], [x + 18, dy - 3], [x, dy - 3]] as Array<Graphics.Point2D>);
                } else {
                    dc.fillPolygon([[x + 9, dy - 2], [x + 18, dy - 20], [x, dy - 20]] as Array<Graphics.Point2D>);
                }
                Gfx.text(dc, 456, dy, _fDiff, txt, col, Graphics.TEXT_JUSTIFY_RIGHT);
            }
        }
        // bar: scale 0..60 km/h, longer when the max is above it (next 10)
        var scale = 60;
        if (kmax != null && kmax > 60.0) {
            scale = (kmax / 10.0).toNumber() * 10;
            scale = (scale < kmax) ? scale + 10 : scale;
        }
        var by = base + 12;
        dc.setColor(0x333333, Gfx.BG);
        dc.fillRoundedRectangle(24, by, 432, 12, 2);
        var fw = (kv >= scale) ? 432 : (432 * kv / scale).toNumber();
        if (fw > 0) {
            dc.setColor(Gfx.FG, Gfx.BG);
            dc.fillRoundedRectangle(24, by, fw, 12, 2);
        }
        dc.setColor(Gfx.BG, Gfx.BG);
        for (var i = 10; i < scale; i += 10) {
            dc.fillRectangle(24 + 432 * i / scale - 1, by, 2, 12);
        }
        var xa = (kavg != null) ? 24 + (432 * ((kavg > scale) ? scale : kavg) / scale).toNumber() : -1;
        var xm = (kmax != null) ? 24 + (432 * kmax / scale).toNumber() : -1;
        mark(dc, xa, by, Gfx.SUBTLE);
        mark(dc, xm, by, Gfx.CLIMB);
        // the values under their marks, centred, kept inside x 24..456 and >= 12 px apart (avg left, max right)
        var ta = (kavg != null) ? kavg.format("%.1f") + " avg" : "-- avg";
        var tm = (kmax != null) ? kmax.format("%.1f") + " max" : "-- max";
        var wa = Gfx.textW(dc, ta, _fSub);
        var wm = Gfx.textW(dc, tm, _fSub);
        var la = (xa >= 0) ? xa - wa / 2 : 24;
        var lm = (xm >= 0) ? xm - wm / 2 : 456 - wm;
        la = clampX(la, wa);
        lm = clampX(lm, wm);
        var over = la + wa + 12 - lm;
        if (over > 0) {
            la -= over / 2;
            lm += over - over / 2;
            la = clampX(la, wa);
            lm = clampX(lm, wm);
        }
        Gfx.text(dc, la, t + NOTE_BASE, _fSub, ta, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, lm, t + NOTE_BASE, _fSub, tm, Gfx.CLIMB, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // Off route: a black backing for a label near the top, where the stripes are.
    private function backing(dc as Dc, x as Number, base as Number, s as String) as Void {
        if (_m.offRoute() && base < 132) {
            Gfx.labelPlate(dc, x, base, Gfx.textW(dc, s, _fLbl));
        }
    }

    private function clampX(l as Number, w as Number) as Number {
        return (l < 24) ? 24 : ((l + w > 456) ? 456 - w : l);
    }

    // A 4 px mark from 8 px above the bar to 8 px below it, 2 px of background on both sides; x < 0 = unknown, no mark.
    private function mark(dc as Dc, x as Number, by as Number, color as Number) as Void {
        if (x < 0) {
            return;
        }
        dc.setColor(Gfx.BG, Gfx.BG);
        dc.fillRectangle(x - 4, by - 8, 8, 28);
        dc.setColor(color, Gfx.BG);
        dc.fillRectangle(x - 2, by - 8, 4, 28);
    }

    // ---- 2. RIDING TIME | EST. FINISH: the timer, the riding bar right under it, the line under the bar; with a course the
    // finish time on the right, cyan, on the same baseline. t = first ink row (the flag sticks out RouteLayout.FLAG_UP above the label).
    private function drawTime(dc as Dc, t0 as Number, eta as Float or Null) as Void {
        var t = t0 + RouteLayout.FLAG_UP;   // the flag's room is kept without a course too
        backing(dc, 24, t + 16, "RIDING TIME");
        if (_m.hasCourse) {
            var fw = Gfx.ICON_SIZE + Gfx.ICON_GAP + Gfx.textW(dc, "EST. FINISH", _fLbl);
            if (_m.offRoute() && t + 16 < 132) {
                Gfx.labelPlate(dc, 456 - fw, t + 16, fw);
            }
        }
        Gfx.text(dc, 24, t + 16, _fLbl, "RIDING TIME", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        var base = t + NUM_BASE;
        var timer = Fmt.timer(_m.timerMs);
        var fin = "";
        var font = _fTime;
        if (_m.hasCourse) {
            fin = (eta != null) ? Fmt.hm(eta) : "--";
            if (24 + Gfx.textW(dc, timer, font) + 24 + Gfx.textW(dc, fin, font) > 456) {   // very long rides: both step down
                if (_fTime2 == null) {
                    _fTime2 = WatchUi.loadResource(Rez.Fonts.n52) as Graphics.FontType;
                }
                font = _fTime2 as Graphics.FontType;
            }
            Gfx.iconLabel(dc, 456, t - 7, _fLbl, Gfx.ICON_FLAG, "EST. FINISH", Gfx.DIST, Graphics.TEXT_JUSTIFY_RIGHT);
            Gfx.text(dc, 456, base, font, fin, Gfx.DIST, Graphics.TEXT_JUSTIFY_RIGHT);
        }
        Gfx.text(dc, 24, base, font, timer, Gfx.FG, Graphics.TEXT_JUSTIFY_LEFT);
        var total = _m.elapsedMs;
        var f = (total > 0) ? _m.timerMs / total.toFloat() : 0.0;
        f = (f > 1.0) ? 1.0 : f;
        dc.setColor(Gfx.PAST, Gfx.BG);
        dc.fillRoundedRectangle(24, base + 13, 432, 10, 5);
        dc.setColor(Gfx.FG, Gfx.BG);
        var bw = (432 * f).toNumber();
        if (bw > 0) {
            dc.fillRoundedRectangle(24, base + 13, (bw < 10) ? 10 : bw, 10, 5);
        }
        var note = Fmt.ridingNote(_m.timerMs, total);   // stopped right-aligned, under the grey end of the bar
        Gfx.text(dc, 24, t + NOTE_BASE, _fSub, note[0], Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 456, t + NOTE_BASE, _fSub, note[1], Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
    }

    // Whole day: 00:00 left, 24:00 right (night riding must show its real share).
    private function hx(t as Float) as Number {
        var c = (t < 0.0) ? 0.0 : ((t > 24.0) ? 24.0 : t);
        return 24 + (c * 432.0 / 24.0 + 0.5).toNumber();
    }

    // ---- 3. DAYLIGHT: the day strip 00:00-24:00 with the now cursor (white), the battery-empty cursor (red) and the finish cursor
    // (cyan), the finish's sun line (cyan) right of the label. top = first ink row.
    private function drawStrip(dc as Dc, top as Number, eta as Float or Null) as Void {
        Gfx.text(dc, 24, top + 16, _fLbl, "DAYLIGHT", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        if (eta != null && _m.hasCourse && _m.sun.valid) {   // only looks ahead: time left before sunset / sunrise
            Gfx.text(dc, 456, top + 16, _fSub, _m.sun.beforeText(eta), Gfx.DIST, Graphics.TEXT_JUSTIFY_RIGHT);
        }
        var by = top + RouteLayout.DAY_BAR_Y;
        var bh = 18;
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
        _marks.place([hx(_m.nowHours), _showBat ? emptyX(_bat) : -1, (phoneRow() && phoneState() == PhoneLink.FRESH) ? emptyX(_phone) : -1,
                      (eta != null) ? hx(Fmt.dayHour(eta)) : -1] as Array<Number>, Gfx.SAFE_R);
        drawMarks(dc, by, true);
    }

    // ---- 4. RAIN: today 00:00-24:00 on a bar of the size of the day strip: wet hours in their level colour, hours without
    // data hatched, the same now and finish ticks at the same x. top = first ink row.
    private function drawRainBar(dc as Dc, top as Number) as Void {
        var d = _m.rain;
        Gfx.text(dc, 24, top + 16, _fLbl, "RAIN", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        var note = Rain.todayFact(d, _m.nowHours);
        Gfx.text(dc, 456, top + 16, _fSub, note[0], note[1] ? Gfx.DIST : Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        var by = top + RouteLayout.DAY_BAR_Y;
        dc.setColor(0x2a2a2a, Gfx.BG);
        dc.fillRectangle(24, by, 432, 18);
        var from = 0;   // first hour of the run without data, 24 h of 18 px
        for (var h = 0; h <= 24; h++) {
            var v = (h == 24) ? 0 : ((d != null) ? d.mm[h] : Rain.NONE);
            if (v == Rain.NONE) {
                continue;
            }
            if (h > from) {
                RainScreen.hatch(dc, 24 + from * 18, by, (h - from) * 18, 18, null);
            }
            from = h + 1;
            if (Rain.wet(v)) {
                dc.setColor(Gfx.RAIN[Rain.level(v)], Gfx.BG);
                dc.fillRectangle(24 + h * 18, by, 18, 18);
            }
        }
        drawMarks(dc, by, false);
    }

    // Where on the strip a battery runs out, -1 = it lasts to the finish (or nobody knows).
    private function emptyX(b as Battery) as Number {
        var e = b.hoursToEmpty;
        return (b.state == Battery.EMPTY && e != null) ? hx(Fmt.dayHour(_m.nowHours + e)) : -1;
    }

    // The triangles of the day strip and the rain bar (rule 26b), by = top of the bar. all = false: only now and the finish (RAIN).
    private function drawMarks(dc as Dc, by as Number, all as Boolean) as Void {
        var col = [Gfx.FG, Gfx.HEADWIND, Gfx.GRADE[5], Gfx.DIST] as Array<Number>;   // now, Edge empty, phone empty, finish
        for (var k = 0; k < 4; k++) {   // from right to left: where two overlap, the earlier one is whole
            var i = _marks.order[k];
            if (_marks.x[i] >= 0 && (all || i == DayMarks.NOW || i == DayMarks.FINISH)) {
                triangle(dc, _marks.x[i], by, _marks.up[i], col[i]);
            }
        }
    }

    // A triangle pointing at x from above or below the 18 px bar at by, 15 x 10 px, 5 of them inside the bar, 2 px of black around it.
    private function triangle(dc as Dc, x as Number, by as Number, up as Boolean, color as Number) as Void {
        var y = up ? by - 5 : by + 22;   // base line
        var d = up ? 1 : -1;
        dc.setAntiAlias(true);
        dc.setColor(Gfx.BG, Gfx.BG);
        dc.fillPolygon([[x - 11, y - 2 * d], [x + 11, y - 2 * d], [x, y + 13 * d]] as Array<Graphics.Point2D>);
        dc.setColor(color, Gfx.BG);
        dc.fillPolygon([[x - 7, y], [x + 7, y], [x, y + 9 * d]] as Array<Graphics.Point2D>);
        dc.setAntiAlias(false);
    }

    // The PHONE row: a fresh reading looks like the Edge row; otherwise a grey note instead of the forecast, and either the last
    // level (grey label and bar) or "PHONE --" with an empty bar.
    private function drawPhone(dc as Dc, t as Number, st as Number) as Void {
        if (st == PhoneLink.FRESH) {
            drawBattery(dc, t, _phone, "PHONE", true, Gfx.GRADE[5], 0x5a1036);
            return;
        }
        var old = st == PhoneLink.LOST || st == PhoneLink.SILENT;
        var note = "connecting…";
        if (st == PhoneLink.LOST || st == PhoneLink.AWAY) {
            note = "not connected";
        } else if (st == PhoneLink.SILENT || st == PhoneLink.ASLEEP) {
            note = "open the phone app";
        }
        var base = t + 17;
        Gfx.text(dc, 24, base, _fLbl, old ? _phone.label("PHONE") : "PHONE --", old ? Gfx.SUBTLE : Gfx.LABEL,
                 Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 456, base, _fSub, note, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        dc.setColor(0x2a2a2a, Gfx.BG);
        dc.fillRectangle(24, t + 29, 432, 18);
        if (old) {
            dc.setColor(Gfx.PAST, Gfx.BG);
            dc.fillRectangle(24, t + 29, (432 * _phone.pct / 100.0).toNumber(), 18);
        }
    }

    // ---- 5. BATTERY: label with the level now, the forecast on the right, one bar (hatched = used on the way). t = first ink row.
    // known = false: no reading yet ("BATTERY --", empty bar). dead / deadBg = the colours of "dies before the finish", dead is also its tick.
    private function drawBattery(dc as Dc, t as Number, b as Battery, name as String, known as Boolean, dead as Number,
                                 deadBg as Number) as Void {
        var st = b.state;
        var base = t + 17;   // the % and digits of the label overshoot the cap line by 1 px
        Gfx.text(dc, 24, base, _fLbl, known ? b.label(name) : name + " --", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        if (!known) {
            Gfx.text(dc, 456, base, _fSub, "no data", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
            dc.setColor(0x2a2a2a, Gfx.BG);
            dc.fillRectangle(24, t + 29, 432, 18);
            return;
        }
        var tc = Gfx.LABEL;   // the state is the colour of the right text and the bar: yellow tight, red empty, green charging
        var bc = Gfx.FG;
        if (st == Battery.CHARGING) {
            tc = Gfx.GRADE[0];
            bc = tc;
        } else if (st == Battery.EMPTY) {
            tc = dead;
        } else if (st == Battery.TIGHT) {
            tc = Gfx.OFF;
            bc = tc;
        }
        var txt = b.forecastText();
        Gfx.text(dc, 456, base, _fSub, txt, tc, Graphics.TEXT_JUSTIFY_RIGHT);
        if (st == Battery.CHARGING) {
            Gfx.bolt(dc, 456 - Gfx.textW(dc, txt, _fSub) - 6 - 14, base - 16, tc);
        }
        var by = t + 29;
        dc.setColor(0x2a2a2a, Gfx.BG);
        dc.fillRectangle(24, by, 432, 18);
        var lv = 24 + (432 * b.pct / 100.0).toNumber();
        var f = b.forecast;
        if (st == Battery.EMPTY) {
            hatch(dc, 24, by, lv - 24, deadBg, dead);
        } else if (f != null) {
            hatch(dc, 24, by, lv - 24, Gfx.PAST, Gfx.SUBTLE);
            dc.setColor(bc, Gfx.BG);
            dc.fillRectangle(24, by, (432 * f / 100.0).toNumber(), 18);
            triangle(dc, 24 + (432 * f / 100.0).toNumber(), by, false, Gfx.DIST);   // the finish, as on the strips above
        } else {
            dc.setColor(bc, Gfx.BG);
            dc.fillRectangle(24, by, lv - 24, 18);
        }
    }

    // 18 px high rectangle with 45 degree stripes (3 px every 8 px) in `fg` on `bgc`, drawn with lines clipped to it.
    private function hatch(dc as Dc, x as Number, y as Number, w as Number, bgc as Number, fg as Number) as Void {
        if (w <= 0) {
            return;
        }
        dc.setColor(bgc, Gfx.BG);
        dc.fillRectangle(x, y, w, 18);
        dc.setClip(x, y, w, 18);
        dc.setColor(fg, Gfx.BG);
        dc.setPenWidth(3);
        for (var sx = (x - 18) / 8 * 8; sx < x + w; sx += 8) {   // fixed phase from the screen's left edge
            dc.drawLine(sx, y + 18, sx + 18, y);
        }
        dc.setPenWidth(1);
        dc.clearClip();
    }
}
