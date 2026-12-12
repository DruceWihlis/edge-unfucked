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
// screen, calls the screen's drawScreen() (480x800) and then the off-route overlay. Smaller fields get a
// one-number fallback. Subclasses load their fonts in loadFonts() and draw in drawScreen().
class EpField extends WatchUi.DataField {
    protected var _m as RideModel = new RideModel();
    protected var _fLbl as Graphics.FontType = Graphics.FONT_XTINY;  // Barlow Bold 23 (labels)
    protected var _fSub as Graphics.FontType = Graphics.FONT_XTINY;  // Barlow Bold 22 (sub lines)
    protected var _fClock as Graphics.FontType = Graphics.FONT_XTINY; // Barlow Condensed Bold 36 (clock)
    private var _fontsLoaded as Boolean = false;
    private var _tick as Number = 0;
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
        _fSub = WatchUi.loadResource(Rez.Fonts.s22) as Graphics.FontType;
        _fClock = WatchUi.loadResource(Rez.Fonts.n36) as Graphics.FontType;
    }

    // Override: draw the whole 480x800 screen.
    protected function drawScreen(dc as Dc) as Void {
    }

    // Override: true = drawScreen() drew a full-screen overlay (setup); the status row and the off-route pill are skipped.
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
        _m.destName = info.nameOfDestination;
        _m.update(timer != null ? timer : 0, elapsed != null ? elapsed : 0,
                  dist != null ? dist : 0, asc != null ? asc : 0, info.distanceToDestination,
                  info.currentHeartRate, clockHours());
        if (!_m.sun.valid || (_placeIsFallback ? _tick % 10 : _tick % 900) == 0) {
            updatePlace(info);
        }
        if (_tick % (_m.wTemp == null ? 5 : 60) == 0) {
            Wx.read(_m);
        }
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
        dc.setColor(Gfx.FG, Gfx.BG);
        dc.clear();
        var w = dc.getWidth();
        var h = dc.getHeight();
        if (demoSmall()) {
            w = 480;
            h = 150;
            dc.setClip(0, 0, w, h); // demo: show the fallback as a small field
        }
        if (w < 470 || h < 790) {
            Gfx.fallback(dc, w, h, fallbackLabel(), fallbackValue());
            return;
        }
        if (!_fontsLoaded) {
            loadFonts();
            _fontsLoaded = true;
        }
        demoPost();
        drawScreen(dc);
        if (overlayShown()) {
            return;
        }
        drawStatus(dc);
        if (_m.approx) {
            Gfx.offRoute(dc, w, h, _fLbl);
        }
    }

    // Bottom status row: clock left (white = now); right: icon + temperature now (white) · low–high
    // (grey) · drop + rain % (blue). Built right to left.
    private function drawStatus(dc as Dc) as Void {
        var y = Gfx.CLOCK_BASE;
        var f = _fClock;
        Gfx.text(dc, 24, y, f, Fmt.clock(_m.nowHours), Gfx.FG, Graphics.TEXT_JUSTIFY_LEFT);
        var t = _m.wTemp;
        if (t == null) {
            Gfx.text(dc, 456, y, f, "--°", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
            return;
        }
        var x = 456;
        var dot = " · ";
        var r = _m.wRain;
        if (r != null) {
            x = rtext(dc, x, r.format("%d") + "%", Gfx.RAIN_TXT);
            x -= 28;
            WxIcons.drop(dc, x, y - 25);
            x = rtext(dc, x, dot, Gfx.SUBTLE);
        }
        var lo = _m.wLo;
        var hi = _m.wHi;
        if (lo != null && hi != null) {
            x = rtext(dc, x, lo.format("%d") + "–" + hi.format("%d") + "°", Gfx.SUBTLE);
            x = rtext(dc, x, dot, Gfx.SUBTLE);
        }
        x = rtext(dc, x, t.format("%d") + "°", Gfx.FG);
        if (_m.wKind >= 0) {
            WxIcons.icon(dc, _m.wKind, x - 34, y - 27);
        }
    }

    // Right-aligned text ending at x; returns its left edge.
    private function rtext(dc as Dc, x as Number, s as String, color as Number) as Number {
        Gfx.text(dc, x, Gfx.CLOCK_BASE, _fClock, s, color, Graphics.TEXT_JUSTIFY_RIGHT);
        return x - Gfx.textW(dc, s, _fClock);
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
                     WatchUi.loadResource(Rez.Strings.RouteElevation) as String);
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
