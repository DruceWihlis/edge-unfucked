import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.Weather;
import Toybox.WatchUi;

// Base of the three full-screen Edge Unfucked fields: feeds RideModel from Activity.Info once per second, clears the
// screen, draws the Off route curtain under and the badge over the screen's drawScreen() (480x800). Smaller fields get a
// one-number fallback. Subclasses load their fonts in loadFonts() and draw in drawScreen().
class EpField extends WatchUi.DataField {
    protected var _m as RideModel = new RideModel();
    protected var _fLbl as Graphics.FontType = Graphics.FONT_XTINY;  // Barlow Bold 23 (labels)
    protected var _fSub as Graphics.FontType = Graphics.FONT_XTINY;  // Barlow Bold 22 (sub lines)
    protected var _fClock as Graphics.FontType = Graphics.FONT_XTINY; // Barlow Condensed Bold 36 (clock)
    protected var _fRange as Graphics.FontType = Graphics.FONT_XTINY; // Barlow Condensed Bold 28 (low-high)
    protected var _fCol as Graphics.FontType = Graphics.FONT_XTINY;   // 20 (low / high as a column)
    private var _fontsLoaded as Boolean = false;
    private var _windSrc as String = "";
    private var _tick as Number = 0;
    protected var _rainOpen as Boolean = false;                  // the RAIN screen shows instead of the field's own
    private var _fullSize as Boolean = false;                    // full-size field: it can be tapped
    private var _unseen as Number = 0;                           // computes since the last draw
    private var _drawn as Boolean = false;                       // drawn at least once
    protected var _sig as PhoneSignal = new PhoneSignal();       // the phone's cellular signal (status row)
    (:nodemo) private var _sigClient as PhoneClient or Null = null;
    (:nodemo) private var _sigCode as Number = 0;
    (:nodemo) private var _rain as RainClient or Null = null;
    private const X_SPEED = 0;    // status row positions (rowX)
    private const X_ARROW = 1;
    private const X_RANGE = 2;
    private const X_TEMP = 3;
    private const X_LEFT = 4;
    private const ROW_GAP = 16;   // least distance between the clock (or the signal) and the row
    private const SIG_GAP = 18;   // clock -> signal
    private const SIG_BARS_W = 30;
    private var _placeIsFallback as Boolean = false;  // sun place comes from Storage, a real fix is still awaited

    function initialize() {
        DataField.initialize();
        _m.nowHours = clockHours();   // a frame before the first compute() shows the real clock, not the model's 12:00
        demoInit();
        rainInit();
        if (_m.wTemp == null) {
            Wx.restore(_m);   // demo builds already have their demo weather
        }
    }

    // Override: load this screen's fonts (call after super).
    protected function loadFonts() as Void {
        _fLbl = WatchUi.loadResource(Rez.Fonts.l23) as Graphics.FontType;
        _fSub = WatchUi.loadResource(Rez.Fonts.s22) as Graphics.FontType;
        _fClock = WatchUi.loadResource(Rez.Fonts.n36) as Graphics.FontType;
        _fRange = WatchUi.loadResource(Rez.Fonts.n28) as Graphics.FontType;
        _fCol = WatchUi.loadResource(Rez.Fonts.t20) as Graphics.FontType;
    }

    // Override: draw the whole 480x800 screen.
    protected function drawScreen(dc as Dc) as Void {
    }

    // Override: true = drawScreen() drew a full-screen overlay (setup, black); the status row and the Off route look are skipped.
    protected function overlayShown() as Boolean {
        return false;
    }

    // Override: small-field fallback (label, value).
    protected function fallbackLabel() as String {
        return "";
    }

    protected function fallbackValue() as String {
        return "--";
    }

    function compute(info as Activity.Info) as Numeric or Duration or String or Null {
        // Not being drawn for a second means the rider is on another page (onShow / onHide are not to be relied on).
        _unseen++;
        if (_unseen == 2) {
            leftPage("gap");
        }
        if (demoCompute()) {
            return null;
        }
        var dist = info.elapsedDistance;
        var asc = info.totalAscent;
        var timer = info.timerTime;
        var elapsed = info.elapsedTime;
        _m.speed = info.currentSpeed;
        _m.maxSpeed = info.maxSpeed;
        _m.offDist = info.offCourseDistance;
        _m.destName = info.nameOfDestination;
        _m.update(timer != null ? timer : 0, elapsed != null ? elapsed : 0,
                  dist != null ? dist : 0, asc != null ? asc : 0, info.distanceToDestination,
                  info.currentHeartRate, clockHours());
        if (!_m.sun.valid || (_placeIsFallback ? _tick % 10 : _tick % 900) == 0) {
            updatePlace(info);
        }
        if (_tick % (_m.wTemp == null ? 5 : 60) == 0) {
            var src = Wx.read(_m);
            if (src != null && !src.equals(_windSrc)) {
                _windSrc = src;
                logWind(src);
            }
        }
        _m.windHeading(info.currentHeading, info.currentSpeed, System.getTimer());
        rainTick(info);
        sigTick();
        _tick++;
        return null;
    }

    private function clockHours() as Float {
        var c = System.getClockTime();
        return c.hour + c.min / 60.0 + c.sec / 3600.0;
    }

    // Sun times for the current position and today's date; retried every 15 min / until a position exists.
    // Heart has no sun parts: built with the :nosun variant (no Positioning permission).
    (:nosun) protected function updatePlace(info as Activity.Info) as Void {}

    (:sun) protected function updatePlace(info as Activity.Info) as Void {
        var loc = info.currentLocation;
        if (loc == null) {
            try {
                loc = Position.getInfo().position;
            } catch (e) {
                loc = null;
            }
        }
        var lat = 0.0;
        var lon = 0.0;
        if (loc != null) {
            var deg = loc.toDegrees();
            lat = deg[0].toFloat();
            lon = deg[1].toFloat();
        }
        var fix = (loc != null) && !(lat == 0.0 && lon == 0.0);   // (0, 0) = "no fix" placeholder
        if (fix) {
            _placeIsFallback = false;
            try {
                Application.Storage.setValue("place", [lat, lon]);
            } catch (e) {
            }
        } else {
            if (_m.sun.valid) {
                return;   // keep what we have, retry later
            }
            var sp = null;
            try {
                sp = Application.Storage.getValue("place");
            } catch (e) {
                sp = null;
            }
            if (sp instanceof Array && sp.size() >= 2 && (sp[0] instanceof Number || sp[0] instanceof Float)
                    && (sp[1] instanceof Number || sp[1] instanceof Float)) {
                lat = (sp[0] as Numeric).toFloat();
                lon = (sp[1] as Numeric).toFloat();
            } else {
                // no fix and nothing stored (first start): the weather observation place, good enough for sun times
                var wl = null;
                try {
                    var cc = Weather.getCurrentConditions();
                    wl = (cc != null) ? cc.observationLocationPosition : null;
                } catch (e) {
                    wl = null;
                }
                if (wl == null) {
                    return;
                }
                var wd = wl.toDegrees();
                lat = wd[0].toFloat();
                lon = wd[1].toFloat();
            }
            _placeIsFallback = true;   // a real fix replaces it (and is stored)
        }
        var g = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        _m.setPlace(lat, lon, g.year as Number, g.month as Number, g.day as Number,
                    System.getClockTime().timeZoneOffset / 3600.0);
    }

    function onShow() as Void {
        _sig.wake();
        leftPage("show");
    }

    function onHide() as Void {
        leftPage("hide");
    }

    // The rider was away: what was opened by a tap is closed. Not before the first draw (demo builds start with RAIN open).
    private function leftPage(how as String) as Void {
        if (_drawn) {
            logPage(how);
            closeOverlays();
        }
    }

    // Override: ask the app also while another page is shown.
    protected function asksHidden() as Boolean {
        return false;
    }

    // Override: a request to the app goes out / its reply is here.
    protected function onPhoneAsked(now as Number) as Void {}

    protected function onPhoneReply(code as Number, data as Object or Null) as Void {}

    // Log the answers about the phone's signal (each new code once); only the Route field does.
    protected function logSignal(code as Number) as Void {}

    // Log how the Edge tells us about a page change; only the Route field does.
    protected function logPage(how as String) as Void {
    }

    // SURFACE, RAIN, the arc of Daylight: screens with a BACK button. They do not wait for the rider on another page.
    protected function closeOverlays() as Void {
        if (_rainOpen) {
            closeRain();
        }
    }

    function onUpdate(dc as Dc) as Void {
        if (_unseen > 1) {
            _sig.wake();
        }
        _unseen = 0;
        _drawn = true;
        var w = dc.getWidth();
        var h = dc.getHeight();
        var small = demoSmall() || w < 470 || h < 790;
        _fullSize = !small;
        dc.setColor(Gfx.FG, Gfx.BG);
        dc.clear();
        if (demoSmall()) {
            w = 480;
            h = 150;
            dc.setClip(0, 0, w, h); // demo: show the fallback as a small field
        }
        if (small) {
            Gfx.fallback(dc, w, h, fallbackLabel(), fallbackValue());
            return;
        }
        if (!_fontsLoaded) {
            loadFonts();
            _fontsLoaded = true;
        }
        demoPost();
        if (_rainOpen && (overlayShown() || !rainKeeps())) {
            closeRain();
        }
        if (!overlayShown() && _m.offRoute()) {
            Gfx.offCurtain(dc);
        }
        if (_rainOpen) {
            drawRain(dc);
        } else {
            drawScreen(dc);
        }
        if (!overlayShown()) {
            drawStatus(dc);
            if (_m.offRoute() && !_rainOpen) {
                drawOff(dc);
            }
        }
        afterDraw();
    }

    // Override: the OFF ROUTE badge in this screen's own free place. Called after drawScreen().
    protected function drawOff(dc as Dc) as Void {
    }

    // Override: false = something more urgent has come up, the RAIN screen closes.
    protected function rainKeeps() as Boolean {
        return true;
    }

    // Are taps on the field's own content ours at all (full size, no overlay)?
    protected function canTap() as Boolean {
        return _fullSize && !overlayShown();
    }

    // Is (x, y) our tap zone for the RAIN screen: BACK while it is open, else the status row.
    protected function rainZone(x as Number, y as Number) as Boolean {
        if (!canTap()) {
            return false;
        }
        return _rainOpen ? RouteLayout.surfBackHit(x, y) : RainLayout.statusHit(x, y);
    }

    protected function toggleRain() as Void {
        if (_rainOpen) {
            closeRain();
        } else {
            _rainOpen = true;
        }
    }

    private function closeRain() as Void {
        _rainOpen = false;
    }

    // Tap at (x, y). true = handled; everything else stays with Garmin (rule 32). Route overrides it.
    function onTapAt(x as Number, y as Number) as Boolean {
        if (!rainZone(x, y)) {
            return false;
        }
        toggleRain();
        WatchUi.requestUpdate();
        return true;
    }

    private function drawRain(dc as Dc) as Void {
        RainScreen.draw(dc, _m.rain, _m.nowHours, _fLbl, _fSub, _fRange, _m.offRoute() && !overlayShown());
    }

    // Ask the companion app: every 10 s on screen (signal, battery, route version in one reply); hidden only if the
    // field wants it (Daylight's battery forecast), every 30 s.
    (:nodemo)
    private function sigTick() as Void {
        var now = System.getTimer();
        if (!System.getDeviceSettings().phoneConnected) {
            _sig.lost();
            return;
        }
        var shown = _unseen <= 1;
        if ((!shown && !asksHidden()) || !_sig.due(now, shown)) {
            return;
        }
        var c = _sigClient;
        if (c == null) {
            c = new PhoneClient(method(:onSignal));
            _sigClient = c;
        }
        _sig.asked(now);
        onPhoneAsked(now);
        if (!c.ask()) {
            onSignal(0, null);
        }
    }

    (:demo)
    private function sigTick() as Void {}

    (:nodemo)
    function onSignal(code as Number, data as Object or Null) as Void {
        if (code != _sigCode) {
            _sigCode = code;
            logSignal(code);
        }
        _sig.answered(code, data, System.getTimer());
        onPhoneReply(code, data);
    }

    (:nodemo)
    private function rainInit() as Void {
        _rain = new RainClient(_m);
    }

    (:nodemo)
    private function rainTick(info as Activity.Info) as Void {
        var r = _rain;
        if (r != null) {
            r.tick(info);
        }
    }

    (:demo)
    private function rainInit() as Void {
        var d = _demo;
        if (d != null) {
            _m.rain = d.rain(Time.today().value());
            _rainOpen = d.rainOpen;
        }
    }

    (:demo)
    private function rainTick(info as Activity.Info) as Void {}   // demo builds never talk to the network

    // Override: called at the end of every full-size draw (the Route field closes its tap lock here).
    protected function afterDraw() as Void {
    }

    // Bottom status row: clock left (white = now); right, built right to left from SAFE_R as in the mockup:
    // icon + temperature now (white) / low-high (grey) / wind arrow + km/h (white).
    // Too close to the clock: low and high become a small column (high above low). Nothing is ever dropped.
    private function drawStatus(dc as Dc) as Void {
        var y = Gfx.CLOCK_BASE;
        Gfx.text(dc, Gfx.SAFE_L, y, _fClock, Fmt.hm(_m.nowHours), Gfx.FG, Graphics.TEXT_JUSTIFY_LEFT);
        var t = _m.wTemp;
        var lo = _m.wLo;
        var hi = _m.wHi;
        var stack = lo != null && hi != null && (lo < 0 || hi < 0);   // a minus next to a dash is unreadable
        var px = rowX(dc, stack);
        var left = Gfx.SAFE_L + Gfx.textW(dc, "00:00", _fClock);      // where the clock and the signal end
        var sx = left + SIG_GAP;
        var sw = signalW(dc);
        if (sw > 0) {
            left = sx + sw;
        }
        if (!stack && px[X_LEFT] - left < ROW_GAP) {
            stack = true;
            px = rowX(dc, stack);
        }
        drawSignal(dc, sx, px[X_LEFT] - sx >= sw + 6);
        var f = _fClock;
        var w = _m.wWind;
        if (w != null) {
            Gfx.text(dc, px[X_SPEED], y, f, windText(w), Gfx.FG, Graphics.TEXT_JUSTIFY_RIGHT);
            var rel = _m.windRel();
            var st = _m.wState;
            var c = (st == Wind.TAIL) ? Gfx.GRADE[0] : ((st == Wind.HEAD) ? Gfx.HEADWIND : Gfx.FG);
            WxIcons.wind(dc, px[X_ARROW] + 12, y - 13, (rel != null) ? Wind.arrow(rel) : -1, c);
        }
        if (lo != null && hi != null) {
            if (stack) {   // the warmer on top, like a thermometer
                Gfx.text(dc, px[X_RANGE], y - 16, _fCol, hi.format("%d") + "°", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
                Gfx.text(dc, px[X_RANGE], y + 1, _fCol, lo.format("%d") + "°", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
            } else {
                Gfx.text(dc, px[X_RANGE], y, _fRange, rangeText(lo, hi), Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
            }
        }
        Gfx.text(dc, px[X_TEMP], y, f, tempText(t), (t != null) ? Gfx.FG : Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        if (_m.wKind >= 0) {
            WxIcons.icon(dc, _m.wKind, px[X_LEFT], y - 27);
        }
    }

    // Width of the signal block: four stairs, then the network. 0 = nothing to show.
    private function signalW(dc as Dc) as Number {
        if (_sig.bars < 0) {
            return 0;
        }
        var n = _sig.label();
        return SIG_BARS_W + ((n.length() > 0) ? 7 + Gfx.textW(dc, n, _fClock) : 0);
    }

    // The phone's signal right of the clock: stairs and network, white; yellow when weak (3G, 2G or one stair); no signal =
    // four dark red stairs alone. named = false: no room for the network.
    private function drawSignal(dc as Dc, x as Number, named as Boolean) as Void {
        var bars = _sig.bars;
        if (bars < 0) {
            return;
        }
        var y = Gfx.CLOCK_BASE;
        var c = _sig.isWeak() ? Gfx.OFF : Gfx.FG;
        for (var i = 0; i < 4; i++) {
            var h = 8 + i * 6;
            dc.setColor((bars == 0) ? Gfx.NO_SIGNAL : ((i < bars) ? c : Gfx.SIGNAL_OFF), Gfx.BG);
            dc.fillRectangle(x + i * 8, y - h, 6, h);
        }
        var n = _sig.label();
        if (named && n.length() > 0) {
            Gfx.text(dc, x + SIG_BARS_W + 7, y, _fClock, n, c, Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    // x positions of the status row (indices X_*): right edges of texts, left edges of icons; X_LEFT = left end of the row.
    private function rowX(dc as Dc, stack as Boolean) as Array<Number> {
        var x = Gfx.SAFE_R;
        var px = [0, 0, 0, 0, 0] as Array<Number>;
        var w = _m.wWind;
        if (w != null) {
            px[X_SPEED] = x;
            px[X_ARROW] = x - Gfx.textW(dc, windText(w), _fClock) - 33;   // the arrow reaches 16 px from its centre in any direction: >= 4 px to the number
            x = px[X_ARROW] - 17;
        }
        var lo = _m.wLo;
        var hi = _m.wHi;
        if (lo != null && hi != null) {
            px[X_RANGE] = x;
            x -= (stack ? colW(dc, lo, hi) : Gfx.textW(dc, rangeText(lo, hi), _fRange)) + 8;
        }
        px[X_TEMP] = x;
        x -= Gfx.textW(dc, tempText(_m.wTemp), _fClock);
        px[X_LEFT] = (_m.wKind >= 0) ? x - 34 : x;
        return px;
    }

    private function tempText(t as Number or Null) as String {
        return (t != null) ? t.format("%d") + "°" : "--°";
    }

    private function windText(w as Float) as String {
        return (Wind.kmh(w) + 0.5).toNumber().format("%d");
    }

    private function rangeText(lo as Number, hi as Number) as String {
        return lo.format("%d") + "–" + hi.format("%d") + "°";
    }

    private function colW(dc as Dc, lo as Number, hi as Number) as Number {
        var a = Gfx.textW(dc, hi.format("%d") + "°", _fCol);
        var b = Gfx.textW(dc, lo.format("%d") + "°", _fCol);
        return (a > b) ? a : b;
    }

    // Log the source of the wind data when it changes; only the Route field does (the others have no log helper).
    protected function logWind(src as String) as Void {
    }

    // ---- Demo hooks: real implementations only in demo builds (see DemoRide.mc), no-ops otherwise ----
    (:demo) protected var _demo as DemoRide or Null = null;

    (:demo) protected function demoInit() as Void {
        _demo = new DemoRide(WatchUi.loadResource(Rez.Strings.DemoScenario) as String);
        _m.wTemp = 12;   // demo weather
        _m.wLo = 8;
        _m.wHi = 15;
        _m.wKind = Wx.RAIN;
        _m.loadRoute(WatchUi.loadResource(Rez.Strings.RouteProfile) as String,
                     WatchUi.loadResource(Rez.Strings.RouteElevation) as String, null, null);
    }

    (:demo) protected function demoCompute() as Boolean {
        var d = _demo;
        if (d == null) {
            return false;
        }
        return d.drive(_m);
    }

    (:demo) protected function demoPost() as Void {
        var d = _demo;
        if (d != null) {
            d.post(_m);
            d.signal(_sig);
        }
    }

    // Name of the demo scenario ("" in normal builds).
    (:demo) protected function demoScenario() as String {
        var d = _demo;
        return (d != null) ? d.label : "";
    }

    (:demo) protected function demoSmall() as Boolean {
        var d = _demo;
        return d != null && d.isScenario("small");
    }

    (:nodemo) protected function demoInit() as Void {}
    (:nodemo) protected function demoCompute() as Boolean { return false; }
    (:nodemo) protected function demoPost() as Void {}
    (:nodemo) protected function demoScenario() as String { return ""; }
    (:nodemo) protected function demoSmall() as Boolean { return false; }
}
