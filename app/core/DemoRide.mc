import Toybox.Lang;
import Toybox.System;

// Demo mode only (`make demo-*`; excluded from normal builds via the :demo annotation).
// Plays a synthetic ride along the baked route profile through the same RideModel.update() as real data:
// moving at 18.5 km/h with 12 % stopped time, starting at 13:00 on 6 Dec near Girona (a fixed, fictional place for
// the sun times), a synthetic heart-rate series driven by the gradient, and a 2 km off-course
// detour in the middle (route position stands still while the odometer runs on).
// Scenario string (resource DemoScenario): "loop" | "route:<f>" | "off" | "noroute[:<f>]" | "small:<f>" | "loading" | "toroute" | "wide:1" | "wide:2"
// "wind:<from-degrees>" (28 km/h, relative to the ride, 0 = in the face) | "wind-long" (worst case row) | "wind-none" | "wind-nohead"
// (no heading yet): the ride of route:0.47 with that wind. Every other scenario has the default wind: 28 km/h from 20 deg right of ahead.
// "minmax-big": the ride of route:0.47 with the highest / lowest point 4808 / 1035 m and a time left of about 12 h 45 m.
// "loading": course selected, the Edge is not ready (0 m to go, off 0, name "--") -> the checklist ("Edge is loading the course").
// "toroute": rider 1.1 km from the course start, route matched provisionally by name -> "1.1 km to route".
// "steps-phone" | "steps-code" | "steps-done" | "steps-upload" | "steps-error" | "steps-gps" | "steps-course" | "steps-away" | "steps-upload-new" (paired, away from the course: "Elevation: tap for QR") | "steps-waiting-new" (the same after Done on the QR: "Elevation: countdown") | "steps-match": one state of the checklist each (the view sets pairing and course details).
// "setup" | "setup-wait" | "setup-error" | "setup-phone": the pairing screen (fake code, example.org); "setup-paired": the same screen opened by a paired rider (QR for the next GPX); "skipped-paired": a paired rider skipped adding a route for the course ("Tap to add elevation"); "skipped" | "waiting" | "waiting-phone": the profile area without a course; "noprofile": paired, course without a route.
// ":noriding" and / or ":nodaylight" after any scenario (e.g. "route:0.47:noriding:nodaylight") switch the Route settings
// "Riding time" / "Daylight" off.
// <f> in 0..1 = fixed fraction of the ride (screenshots). Fixed scenarios replay the ride in 30 s steps up to that
// point so zone times, surges and the sparkline are filled exactly like on a real ride.
// "loop" (default) runs at 500 m/s (~1 km per 2 s) and restarts at the end.
// Fake pairing data of the setup demo scenarios (QR of https://example.org/#HX7K2P).
(:demo)
module DemoSetup {
    const CODE = "HX7K2P";
    const SITE = "example.org";
    const REAL_SITE = "edge-unfucked.up.railway.app";
    const QR = "29;1fca987f10537a41174ad55d1740e05d1754405d104a87411fd5557f000edc00154161121523604915528c7712062d921d5e1fcb1f85bcc903c67cbb12b2d9aa1ee061cb043a6dcd15fe85d30828283a16fe15f00011b9171fc8775b104bd919175565f01741e194175d8a391046a3421fdf9333";
}

(:demo)
class DemoRide {
    const SPEED = 5.1389;        // m/s while moving
    const STOPPED = 1.12;        // elapsed time = moving time * 1.12
    const STEP_MS = 30000;
    const START_HOURS = 13.0;
    const LOOP_MPS = 500;
    const DETOUR_M = 2000;

    var scenario as String = "loop";
    var label as String = "loop";   // the scenario name as given (before "skipped" is mapped to "noroute")
    var fixed as Float = -1.0;
    var wideV as Number = 0;
    var windMode as String = "";    // "", "wind", "wind-long", "wind-none", "wind-nohead"
    var hide as String = "";        // optional ":noriding" / ":nodaylight" at the end of any scenario (Route settings off)
    var bigMinMax as Boolean = false;   // "minmax-big"
    var windFrom as Number = 20;    // degrees right of ahead
    private var _e as Number = 0;        // simulated odometer, m
    private var _hrV as Float = 115.0;
    private var _placed as Boolean = false;
    private var _sampled as Boolean = false;

    function initialize(text as String) {
        var parts = splitString(text, ":");
        scenario = parts[0];
        label = scenario;
        if (scenario.equals("skipped") || scenario.equals("waiting") || scenario.equals("waiting-phone")) {
            scenario = "noroute";   // no course
        } else if (scenario.find("steps-") == 0 || scenario.equals("setup-paired") || scenario.equals("skipped-paired")) {
            scenario = "loading";   // course selected, the Edge is not ready; the view sets the rest (checklist states)
        } else if (scenario.find("wind") == 0) {
            windMode = scenario;
            scenario = "route";
            fixed = 0.47;
            var d = (parts.size() > 1) ? parts[1].toNumber() : null;
            windFrom = (d != null) ? d : windFrom;
        } else if (scenario.equals("minmax-big")) {
            bigMinMax = true;
            scenario = "route";
            fixed = 0.47;
        } else if (scenario.equals("noprofile")) {
            scenario = "route";     // a course on the way (the view then shows "no profile for this route")
            fixed = 0.3;
        }
        for (var i = 1; i < parts.size(); i++) {
            if (parts[i].equals("noriding") || parts[i].equals("nodaylight")) {
                hide += parts[i];
            }
        }
        if (parts.size() > 1 && windMode.length() == 0) {
            var f = parts[1].toFloat();
            if (f != null) {
                fixed = f;
            }
        }
        if (isScenario("wide")) {   // value overflow check: wide:1 = "~69 km" + "~2440 m", wide:2 = "123 km" + "3450 m"
            wideV = (fixed > 2.5) ? 3 : ((fixed > 1.5) ? 2 : 1);   // wide:3 = wide:2 with a finish after midnight (~2:00)
            fixed = 0.3;
        }
        if (isScenario("noroute") && fixed < 0.0) {
            fixed = 0.45;
        }
    }

    function isScenario(name as String) as Boolean {
        return scenario.equals(name);
    }

    // Advance the model to the scenario's current state. false = no profile baked (nothing to simulate).
    function drive(m as RideModel) as Boolean {
        if (!m.profile.hasProfile()) {
            return false;
        }
        var len = m.profile.length();
        var total = len + DETOUR_M;
        if (!_placed) {
            m.setPlace(41.98, 2.82, 2026, 12, 6, 1.0);
            m.bounds = Zones.fallbackBounds(185); // fixed demo zones (max HR 185), not the simulator profile's
            _placed = true;
        }
        if (isScenario("loading") || isScenario("toroute")) {
            var pre = isScenario("toroute");
            m.offDist = pre ? 1100.0 : 0.0;
            m.destName = pre ? "baked" : "--";   // "baked" = name of the baked demo route (no phone position in the demo)
            var t0 = 900000;
            m.update(t0, (t0 * STOPPED).toNumber(), 4500, 0, 0.0, 128, START_HOURS + 0.28);
            return true;
        }
        var target = 0;
        if (isScenario("off")) {
            target = len / 2 + DETOUR_M / 2;
        } else if (fixed >= 0.0) {
            target = (fixed * total).toNumber();
        } else {
            target = ((System.getTimer() / 1000.0) * LOOP_MPS).toNumber() % total;
            if (target < _e) {
                m.reset();
                _e = 0;
                _hrV = 115.0;
            }
        }
        var stepM = (SPEED * STEP_MS / 1000).toNumber();
        if (!_sampled) {   // at least the start sample, so "route:0.0" is a course at its start
            _sampled = true;
            sample(m, len, 0);
        }
        while (_e < target) {
            _e = (_e + stepM > target) ? target : _e + stepM;
            sample(m, len, _e);
        }
        return true;
    }

    // Called right before drawing (after the view's own matching): force the "wide" and wind scenario values.
    function post(m as RideModel) as Void {
        var worst = windMode.equals("wind-long");
        if (worst) {   // worst case for the status row
            m.wTemp = -12;
            m.wLo = -15;
            m.wHi = -10;
            m.wRain = 100;
        }
        var none = windMode.equals("wind-none");
        m.wWind = none ? null : (worst ? 45.0 : 28.0) / 3.6;
        m.wFrom = none ? null : windFrom;
        m.wHead = windMode.equals("wind-nohead") ? null : 0;
        m.windRefresh();
        if (bigMinMax) {
            m.routeHi = 4808;
            m.routeLo = 1035;
            m.remaining = 211000.0;
        }
        if (isScenario("wide")) {
            m.approx = (wideV == 1);
            m.remaining = (wideV == 1) ? 69400.0 : 123400.0;
            m.ascentRemaining = (wideV == 1) ? 2440 : 3450;
            if (wideV >= 2) {   // longest riding line: "72% riding · stopped 4h 47m" + "Max 102.4"
                m.speed = (wideV == 3) ? 6.75 : 28.445;
                m.maxSpeed = 28.445;
                m.done = (wideV == 3) ? 177000.0 : 358000.0;   // avg 28.5, finish the same evening
                m.timerMs = 45296000;
                m.elapsedMs = 62460000;
            }
        }
    }

    private function sample(m as RideModel, len as Number, e as Number) as Void {
        var s0 = len / 2;
        var s = e;
        var onCourse = true;
        if (e >= s0 + DETOUR_M) {
            s = e - DETOUR_M;
        } else if (e >= s0) {
            s = s0;
            onCourse = false;
        }
        var timer = (e * 1000.0 / SPEED).toNumber();
        var elapsed = (timer * STOPPED).toNumber();
        var dtd = null;
        if (onCourse && !isScenario("noroute")) {
            dtd = ((len - s < 1) ? 1 : len - s).toFloat();   // the Edge still reports a few metres at the finish
        }
        m.speed = 6.75;        // 24.3 km/h
        m.maxSpeed = 14.556;   // 52.4 km/h
        m.offDist = (onCourse || isScenario("noroute")) ? null : 800.0;   // off the course the Edge reports the distance
        m.destName = isScenario("noroute") ? null : "baked";   // lets the view re-match by name (no phone position)
        m.update(timer, elapsed, e, m.profile.ascentAt(s), dtd, heartRate(m, s, len),
                 START_HOURS + elapsed / 3600000.0);
    }

    // Gradient-driven HR, smoothed: 112 + 8 * grade% + jitter.
    private function heartRate(m as RideModel, s as Number, len as Number) as Number {
        var n = m.shape.count - 1;
        if (n < 2) {
            return 120;
        }
        var i = (s.toLong() * n / len).toNumber();
        i = (i >= n) ? n - 1 : i;
        var g = (m.shape.ele[i + 1] - m.shape.ele[i]) * 100.0 / (len / n);
        var tgt = 112.0 + ((g < -4.0) ? -4.0 : g) * 8.0 + ((i * 37) % 11) - 5.0;
        _hrV += (tgt - _hrV) * 0.7;
        var h = (_hrV + 0.5).toNumber();
        return (h < 90) ? 90 : ((h > 184) ? 184 : h);
    }
}
