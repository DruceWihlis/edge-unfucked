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
// screen (brown while off route), calls the screen's drawScreen() (480x800) and then the Off route label and lines. Smaller fields get a
// one-number fallback. Subclasses load their fonts in loadFonts() and draw in drawScreen().
class EpField extends WatchUi.DataField {
    protected var _m as RideModel = new RideModel();
    protected var _fLbl as Graphics.FontType = Graphics.FONT_XTINY;  // Barlow Bold 23 (labels)
    protected var _fL19 as Graphics.FontType = Graphics.FONT_XTINY;  // Barlow Bold 19 (Off route label, pagers, small labels)
    protected var _fSub as Graphics.FontType = Graphics.FONT_XTINY;  // Barlow Bold 22 (sub lines)
    protected var _fClock as Graphics.FontType = Graphics.FONT_XTINY; // Barlow Condensed Bold 36 (clock)
    protected var _fRange as Graphics.FontType = Graphics.FONT_XTINY; // Barlow Condensed Bold 28 (low-high)
    protected var _fCol as Graphics.FontType = Graphics.FONT_XTINY;   // 20 (low / high as a column)
    private var _fontsLoaded as Boolean = false;
    private var _windSrc as String = "";
    private var _tick as Number = 0;
    private const X_DROP = 0;     // status row positions (rowX)
    private const X_SPEED = 1;
    private const X_ARROW = 2;
    private const X_RANGE = 3;
    private const X_TEMP = 4;
    private const X_LEFT = 5;
    private const ROW_GAP = 16;   // least distance between the clock and the row
    private var _placeIsFallback as Boolean = false;  // sun place comes from Storage, a real fix is still awaited

    function initialize() {
        DataField.initialize();
        demoInit();
        if (_m.wTemp == null) {
            Wx.restore(_m);   // demo builds already have their demo weather
        }
    }

    // Override: load this screen's fonts (call after super).
    protected function loadFonts() as Void {
        _fLbl = WatchUi.loadResource(Rez.Fonts.l23) as Graphics.FontType;
        _fL19 = WatchUi.loadResource(Rez.Fonts.l19) as Graphics.FontType;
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
        var ts = info.timerState;
        _m.paused = ts == Activity.TIMER_STATE_PAUSED || ts == Activity.TIMER_STATE_STOPPED;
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

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var small = demoSmall() || w < 470 || h < 790;
        Gfx.setOff(!small && !overlayShown() && _m.offRoute());   // the colours of this draw, before anything is painted
        dc.setColor(Gfx.FG, Gfx.bg);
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
        drawScreen(dc);
        if (!overlayShown()) {
            drawStatus(dc);
            if (_m.offRoute()) {
                Gfx.offRoute(dc, _fL19, !_m.paused);
            }
        }
        afterDraw();
    }

    // Override: called at the end of every full-size draw (the Route field closes its tap lock here).
    protected function afterDraw() as Void {
    }

    // Bottom status row: clock left (white = now); right, built right to left from SAFE_R as in the mockup:
    // icon + temperature now (white) / low-high (grey) / wind arrow + km/h (white) / drop + rain % (blue).
    // Too close to the clock: low and high become a small column (high above low). Nothing is ever dropped.
    private function drawStatus(dc as Dc) as Void {
        var y = Gfx.CLOCK_BASE;
        Gfx.text(dc, Gfx.SAFE_L, y, _fClock, Fmt.hm(_m.nowHours), Gfx.FG, Graphics.TEXT_JUSTIFY_LEFT);
        var t = _m.wTemp;
        if (t == null) {
            Gfx.text(dc, Gfx.SAFE_R, y, _fClock, "--°", Gfx.subtle, Graphics.TEXT_JUSTIFY_RIGHT);
            return;
        }
        var stack = false;
        var px = rowX(dc, stack);
        if (px[X_LEFT] - (Gfx.SAFE_L + Gfx.textW(dc, "00:00", _fClock)) < ROW_GAP) {
            stack = true;
            px = rowX(dc, stack);
        }
        var f = _fClock;
        var r = _m.wRain;
        if (r != null) {
            Gfx.text(dc, Gfx.SAFE_R, y, f, r.format("%d") + "%", Gfx.RAIN_TXT, Graphics.TEXT_JUSTIFY_RIGHT);
            WxIcons.drop(dc, px[X_DROP], y - 25);
        }
        var w = _m.wWind;
        if (w != null) {
            Gfx.text(dc, px[X_SPEED], y, f, windText(w), Gfx.FG, Graphics.TEXT_JUSTIFY_RIGHT);
            var rel = _m.windRel();
            var st = _m.wState;
            var c = (st == Wind.TAIL) ? Gfx.GRADE[0] : ((st == Wind.HEAD) ? Gfx.HEADWIND : Gfx.FG);
            WxIcons.wind(dc, px[X_ARROW] + 12, y - 13, (rel != null) ? Wind.arrow(rel) : -1, c);
        }
        var lo = _m.wLo;
        var hi = _m.wHi;
        if (lo != null && hi != null) {
            if (stack) {
                Gfx.text(dc, px[X_RANGE], y - 16, _fCol, hi.format("%d") + "°", Gfx.subtle, Graphics.TEXT_JUSTIFY_RIGHT);
                Gfx.text(dc, px[X_RANGE], y + 1, _fCol, lo.format("%d") + "°", Gfx.subtle, Graphics.TEXT_JUSTIFY_RIGHT);
            } else {
                Gfx.text(dc, px[X_RANGE], y, _fRange, rangeText(lo, hi), Gfx.subtle, Graphics.TEXT_JUSTIFY_RIGHT);
            }
        }
        Gfx.text(dc, px[X_TEMP], y, f, t.format("%d") + "°", Gfx.FG, Graphics.TEXT_JUSTIFY_RIGHT);
        if (_m.wKind >= 0) {
            WxIcons.icon(dc, _m.wKind, px[X_LEFT], y - 27);
        }
    }

    // x positions of the status row (indices X_*): right edges of texts, left edges of icons; X_LEFT = left end of the row.
    private function rowX(dc as Dc, stack as Boolean) as Array<Number> {
        var x = Gfx.SAFE_R;
        var px = [0, 0, 0, 0, 0, 0, 0] as Array<Number>;
        var r = _m.wRain;
        if (r != null) {
            px[X_DROP] = x - Gfx.textW(dc, r.format("%d") + "%", _fClock) - 26;
            x = px[X_DROP] - 12;
        }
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
        var t = _m.wTemp;
        px[X_TEMP] = x;
        x -= Gfx.textW(dc, (t != null ? t : 0).format("%d") + "°", _fClock);
        px[X_LEFT] = (_m.wKind >= 0) ? x - 34 : x;
        return px;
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
        _m.wRain = 40;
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
