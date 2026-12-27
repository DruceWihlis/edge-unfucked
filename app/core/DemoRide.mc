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
// "rain" | "rain-light" | "rain-dry" | "rain-garmin" (Garmin's fallback: first 15 h unknown, 12 h known, no mm): the ride of route:0.47
// with that rain data at fixed hours of today and tomorrow; "-open" at the end starts with the RAIN screen. Every other
// scenario has the "rain-light" data.
// "loading": course selected, the Edge is not ready (0 m to go, off 0, name "--") -> the checklist ("Edge is loading the course").
// "toroute": rider 1.1 km from the course start, route matched provisionally by name -> "1.1 km to route".
// "steps-phone" | "steps-code" | "steps-done" | "steps-upload" | "steps-error" | "steps-gps" | "steps-course" | "steps-away" | "steps-upload-new" (paired, the server has answered: "Elevation: tap for QR") | "steps-waiting-new" (the same after Done on the QR: "Elevation: waiting for GPX…") | "steps-match" (paired, Edge ready, server not asked yet: "Elevation: loading…"): one state of the checklist each (the view sets pairing and course details).
// "setup" | "setup-wait" | "setup-error" | "setup-phone": the pairing screen (fake code, example.org); "setup-paired": the same screen opened by a paired rider (QR for the next GPX); "skipped-paired": a paired rider skipped adding a route for the course ("Tap to add elevation & surface"); "skipped" | "waiting" | "waiting-phone": the profile area without a course; "noprofile": paired, course without a route.
// "batt:ok" | "batt:tight" | "batt:empty" | "batt:empty-long" | "batt:charge" | "batt:charge-full" | "batt:measure" | "batt:noroute" | "batt:off": the Daylight
// battery block in one state each (the ride of route:0.47, "noroute" without a course); the battery input is faked by replaying a
// synthetic history through the real Battery model. "batt:end" = the last ~12 min of the ride (now and finish ticks close together),
// "batt:last" = the same with a battery that dies in 5 min (three ticks close). "batt:off" = the "Show battery" setting off.
// ":phone-ok", ":phone-tight", ":phone-empty" (before the Edge), ":phone-same" (close to it), ":phone-last" (in 8 min), ":phone-charge",
// ":phone-measure" (no forecast yet), and without a fresh reading ":phone-connecting", ":phone-lost" (old level, not connected),
// ":phone-silent" (old level, open the app), ":phone-away" (never, not connected), ":phone-asleep" (never, open the app) after any
// scenario: the PHONE row (Daylight), without it one battery row as for everybody without the app.
// ":nospeed", ":noride", ":nobattery" (Daylight, combinable) after any scenario switch "Show speed" / "Show riding time" / "Show battery" off.
// "surface-none" (the ride of route:0.47 without surface data: no band, no NEXT 20 KM) | "surface-end" (the last 8 km of the route: the
// window is cut at the route end) | "surface-off" (the ride of "off": off route, the strip stays at the last on-course position).
// "arc" | "arc-off" (Daylight: the day arc opened by a tap, on / off route) | "surface-list-off" (that screen off route) | "surface-list-crumbs" (with pieces too short to draw) | "surface-asphalt" (almost all asphalt) | "surface-list" / "surface-list-asphalt" (the surface of the whole route is open).
// "surface-short" (route start, many short pieces: A 1.2, R 0.4, A 0.8, G 2.0, U 0.3, T 6.3, A ...).
// "offstart" (a course is loaded and the rider is off it from the start: the Off route look must show on every screen).
// "climbs-route" (matched route with climbs: the tab bar) | "climbs-on" | "climbs-steep" (steep first, then nearly flat: the profile reaches the text at the top left) | "climbs-top" (the top 1.5 km ahead: the GRADE strip ends with a flag) | "climbs-approach" | "climbs-list" | "climbs-list2" (second page) | "climbs-list3" (only three climbs) | "climbs-listnow" (the list while riding climb 5: outlined "now" row) |
// "climbs-next" (the CLIMB tab between climbs: NEXT 4) | "climbs-later" (climb 8 picked in the list, not reached) |
// "climbs-done" (climb 3 picked in the list, already climbed) |
// "climbs-off" / "climbs-offroute" (off route: the list / the Route screen) | "climbs-flat" (a route without climbs: no tab bar) | "climbs-small" (riding the only climb, 80 m at 3 %). All at a place in the first half of the route (before the detour).
// "slow" (the ride of route:0.47 at 14.2 km/h, below the 18.5 average: red note on Daylight) | "stopped" (0.3 km/h).
// Every other scenario has a synthetic surface string covering all five categories (see surface()).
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
    var hide as String = "";        // optional ":nospeed", ":noride", ":nobattery" at the end of any scenario (settings off)
    var noSurface as Boolean = false;   // "surface-none"
    var endMode as Boolean = false;     // "surface-end"
    var offStart as Boolean = false;    // "offstart": a course is loaded, the rider is off it and never was on it
    var asphaltMode as Boolean = false; // "surface-asphalt", "surface-list-asphalt"
    var shortMode as Boolean = false;   // "surface-short"
    var speedMs as Float = 6.75;        // current speed of the replayed ride (24.3 km/h; "slow", "stopped")
    var phoneMode as String = "";   // ":phone-<mode>" after a scenario (Daylight: the PHONE row), "" = no row
    var battMode as String = "ok";  // "batt:<mode>" (Daylight battery block)
    var climbAt as Number = -1;         // "climbs-*": the rider's place on the route, m (before the detour)
    var crumbMode as Boolean = false;   // "surface-list-crumbs"
    var arcOpen as Boolean = false;     // "arc", "arc-off"
    var sigMode as String = "";        // ":sig-<mode>"
    var rainMode as String = "rain-light";
    var rainOpen as Boolean = false;    // "-open"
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
        } else if (scenario.equals("surface-none") || scenario.equals("surface-end")) {
            noSurface = scenario.equals("surface-none");
            endMode = !noSurface;
            scenario = "route";
            fixed = 0.47;
        } else if (scenario.equals("surface-list-crumbs")) {
            crumbMode = true;   // mostly asphalt, 14 % trail, under 1 % gravel
            scenario = "route";
            fixed = 0.3;
        } else if (scenario.equals("surface-asphalt") || scenario.find("surface-list") == 0 && !scenario.equals("surface-list-off")) {
            asphaltMode = scenario.find("asphalt") != null;
            scenario = "route";
            fixed = 0.3;
        } else if (scenario.equals("offstart")) {
            offStart = true;
            scenario = "route";
            fixed = 0.47;
        } else if (scenario.equals("surface-short")) {
            shortMode = true;
            scenario = "route";
            fixed = 0.0;
        } else if (scenario.equals("slow") || scenario.equals("stopped")) {
            speedMs = scenario.equals("slow") ? 3.944 : 0.083;
            scenario = "route";
            fixed = 0.47;
        } else if (scenario.find("climbs-") == 0) {
            var cw = scenario;
            scenario = "route";
            fixed = 0.3;
            var between = cw.find("climbs-list") == 0 || cw.equals("climbs-next") || cw.equals("climbs-later") || cw.equals("climbs-done");
            climbAt = cw.equals("climbs-top") ? 23000 : (((cw.equals("climbs-on") || cw.equals("climbs-steep") || cw.equals("climbs-small") || cw.equals("climbs-listnow")) ? 21200 : (cw.equals("climbs-approach") ? 18700 : (between ? 12000 : 14000))));
            if (cw.find("climbs-off") == 0) {   // off route: "climbs-off" shows the list, "climbs-offroute" the Route screen
                scenario = "off";
                climbAt = -1;
            }
        } else if (scenario.equals("surface-off")) {
            scenario = "off";
        } else if (scenario.equals("arc") || scenario.equals("arc-off")) {   // Daylight: the arc screen, opened by a tap
            arcOpen = true;
            fixed = 0.47;
            scenario = scenario.equals("arc") ? "route" : "off";
        } else if (scenario.equals("surface-list-off")) {
            scenario = "off";
        } else if (scenario.equals("batt")) {
            battMode = (parts.size() > 1) ? parts[1] : "ok";
            scenario = battMode.equals("noroute") ? "noroute" : "route";
            fixed = battMode.equals("noroute") ? 0.45 : ((battMode.equals("end") || battMode.equals("last")) ? 0.93 : 0.47);
            if (battMode.equals("off")) {
                hide += "nobattery";
                battMode = "ok";
            }
        } else if (scenario.equals("rain-route")) {   // the place of "climbs-route" with rain ahead on the route
            rainMode = scenario;
            scenario = "route";
            fixed = 0.3;
            climbAt = 14000;
        } else if (scenario.find("rain") == 0) {
            rainOpen = scenario.find("-open") != null;
            rainMode = rainOpen ? scenario.substring(0, scenario.length() - 5) as String : scenario;
            scenario = "route";
            fixed = 0.47;
            if (rainMode.equals("rain-off")) {   // that screen off route
                rainMode = "rain";
                scenario = "off";
                fixed = -1.0;
            }
        } else if (scenario.equals("noprofile")) {
            scenario = "route";     // a course on the way (the view then shows "no profile for this route")
            fixed = 0.3;
        }
        for (var i = 1; i < parts.size(); i++) {
            if (parts[i].find("sig-") == 0) {
                sigMode = parts[i].substring(4, parts[i].length()) as String;
            }
            if (parts[i].find("phone-") == 0) {
                phoneMode = parts[i].substring(6, parts[i].length()) as String;
            }
            if (parts[i].equals("nospeed") || parts[i].equals("noride") || parts[i].equals("nobattery")) {
                hide += parts[i];
            }
        }
        if (parts.size() > 1 && windMode.length() == 0 && !label.equals("batt")) {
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

    (:sun) private function place(m as RideModel) as Void {
        m.setPlace(41.98, 2.82, 2026, 12, 6, 1.0);
    }

    (:nosun) private function place(m as RideModel) as Void {}

    // Fixed demo zones (max HR 185), not the simulator profile's.
    (:hr) private function zones(m as RideModel) as Void {
        m.bounds = Zones.fallbackBounds(185);
    }

    (:nohr) private function zones(m as RideModel) as Void {}

    // Advance the model to the scenario's current state. false = no profile baked (nothing to simulate).
    function drive(m as RideModel) as Boolean {
        if (!m.profile.hasProfile()) {
            return false;
        }
        var len = m.profile.length();
        var total = len + DETOUR_M;
        if (!_placed) {
            place(m);
            zones(m);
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
        } else if (endMode) {
            target = len - 8000 + DETOUR_M;   // 8 km before the end (the detour is over)
        } else if (climbAt >= 0) {
            target = climbAt;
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

    // The rain data of the scenario for the day starting at day0, fetched at 15:00.
    function rain(day0 as Number) as RainData {
        var garmin = rainMode.equals("rain-garmin");
        var d = new RainData(day0, day0 + 15 * 3600, !garmin);
        var t3 = [8, 8, 9, 11, 14, 15, 12, 10, 9, 9, 8, 10, 12, 12, 10, 9] as Array<Number>;   // temperatures every 3 h
        var hours = [] as Array<Number>;   // wet hours and their mm * 10
        var mm = [] as Array<Number>;
        if (rainMode.equals("rain")) {
            hours = [0, 1, 2, 12, 13, 18, 19, 20, 21, 22, 30, 31, 32, 33, 34] as Array<Number>;
            mm = [60, 30, 8, 32, 9, 12, 40, 95, 50, 10, 5, 9, 28, 31, 7] as Array<Number>;
        } else if (rainMode.equals("rain-light")) {
            hours = [9, 10, 14, 15, 16] as Array<Number>;
            mm = [2, 3, 3, 4, 2] as Array<Number>;
        } else if (rainMode.equals("rain-route")) {
            hours = [15, 16, 17] as Array<Number>;
            mm = [10, 90, 40] as Array<Number>;
        } else if (garmin) {
            hours = [18, 19, 20, 21] as Array<Number>;
            mm = [10, 40, 90, 40] as Array<Number>;
        }
        var from = garmin ? 15 : 0;
        var to = garmin ? 27 : 48;
        for (var i = from; i < to; i++) {
            d.mm[i] = 0;
            d.temp[i] = t3[i / 3];
        }
        for (var i = 0; i < hours.size(); i++) {
            d.mm[hours[i]] = mm[i];
        }
        return d;
    }

    // Synthetic surface string for a route of len m: the runs of an 80 km ride scaled to len, all five categories
    // (asphalt, cobbles, gravel, trail, unknown); null for "surface-none".
    function surface(len as Number) as String or Null {
        if (noSurface) {
            return null;
        }
        if (shortMode) {   // A 1.2, R 0.4, A 0.8, G 2.0, U 0.3, T 6.3 km, then asphalt to the end
            var sh = "s1;A120R40A80G200U30T630A";
            return sh + (len / 10 - 1100).format("%d");
        }
        if (crumbMode) {   // trail 14 %, three scraps of gravel under 1 % together
            var u = len / 10;
            var a = u * 30 / 100;
            var t = u * 14 / 100;
            return "s1;A" + a.format("%d") + "G10A" + a.format("%d") + "T" + t.format("%d") + "G10A"
                   + (u - 2 * a - t - 20).format("%d");
        }
        if (asphaltMode) {   // A 21.3, R 0.2, A 17.1, G 0.4 km, then asphalt to the end
            return "s1;A2130R20A1710G40A" + (len / 10 - 3900).format("%d");
        }
        var cats = "ARAGTGAUA";
        var ends = [12.0, 15.0, 30.0, 33.5, 44.0, 49.0, 62.0, 64.0, 80.0] as Array<Float>;
        var units = len / 10;
        var s = "s1;";
        var prev = 0;
        for (var i = 0; i < 9; i++) {
            var e = (i == 8) ? units : (ends[i] * units / 80.0 + 0.5).toNumber();
            s += cats.substring(i, i + 1) + (e - prev).format("%d");
            prev = e;
        }
        return s;
    }

    // Climbs string of the baked route: ten synthetic climbs on the 47 km demo route (rider at 12 km: three done; "climbs-on" at 21.2 km =
    // 40 % up climb 5, "climbs-approach" at 18.7 km = 300 m before it); "climbs-flat" = no climbs. Every scenario has them, as a
    // real route would (its tabs show on every Route screen).
    function climbs() as String or Null {
        if (label.equals("climbs-flat")) {
            return "c1;50;";
        }
        if (label.equals("climbs-small")) {   // one climb just over the limit: 80 m in 2.7 km at 20 km
            return "c1;50;GQA2BQELLKMLLKLMLL";
        }
        if (label.equals("climbs-list3")) {   // only three climbs, one done: the list keeps the gaps of a full page, the strip grows
            return "c1;50;BQAqCLKPPMORPNQ;F8BaEKKLNPOMQRNLOPQ;KoA8CSIMNLOPNMN;";
        }
        return "c1;50;AYAcBaKNQNMQR;BQAqCMKPPMORPNQ;CqAgBfJPMMQQN;EiA8C0KNLOQNMPQNORQ;F8BuFA"
            + (label.equals("climbs-steep") ? "VWbWUTSPLKKKJKKJKKKJKKJ;" : "VKKNMKLNLKNTWbRNKNQOMOQ;")
            + "ISA4B4HKMNLLNNLMON;JsBGDmLNQOMPQNNQQNOSQ;LQAWBVLQQNOSR;MCCCGaKPNLOPMMQPMOQOMPQNNRQNPRPNQ;OEAgBpLPMOSPO";
    }

    // Daylight battery block: a fresh Battery model that went through a synthetic history of the scenario's state
    // (level now, drain / charging rate, minutes of history), so the real code derives the state. hoursLeft = hours to the finish.
    function battery(hoursLeft as Float or Null) as Battery {
        var hl = (hoursLeft == null || hoursLeft < 0.3) ? 1.45 : hoursLeft;
        var level = 71.0;      // level now
        var rate = (71.0 - 34.0) / hl;   // %/h, negative = charging
        var minutes = 30;      // history length
        var plugged = false;
        var left = hoursLeft;
        if (battMode.equals("tight")) {
            level = 46.0;
            rate = (46.0 - 12.0) / hl;
        } else if (battMode.equals("empty")) {
            level = 38.0;
            rate = 40.7;
        } else if (battMode.equals("last")) {   // empty in 5 min, the finish a few minutes later
            level = 2.0;
            rate = 24.0;
        } else if (battMode.equals("end")) {
            rate = 12.0;
        } else if (battMode.equals("empty-long")) {   // empty in about 8 h 10 min, a 12 h ride left
            level = 38.0;
            rate = 4.65;
            left = 12.0;
        } else if (battMode.equals("charge")) {
            level = 88.0;
            rate = -144.0;
            minutes = 5;
            plugged = true;
        } else if (battMode.equals("charge-full")) {
            level = 100.0;
            minutes = 0;
            plugged = true;
        } else if (battMode.equals("measure")) {
            minutes = 0;
        } else if (battMode.equals("noroute")) {
            left = null;
        }
        var b = new Battery();
        for (var i = 0; i <= minutes; i++) {
            b.update(1000000 + i * 60, level + rate * (minutes - i) / 60.0, plugged, left);
        }
        return b;
    }

    // What the PHONE row says (PhoneLink.state).
    function phoneState() as Number {
        if (phoneMode.equals("connecting")) {
            return PhoneLink.CONNECTING;
        } else if (phoneMode.equals("lost")) {
            return PhoneLink.LOST;
        } else if (phoneMode.equals("silent")) {
            return PhoneLink.SILENT;
        } else if (phoneMode.equals("away")) {
            return PhoneLink.AWAY;
        } else if (phoneMode.equals("asleep")) {
            return PhoneLink.ASLEEP;
        }
        return PhoneLink.FRESH;
    }

    // The phone's battery, the same way.
    function phone(hoursLeft as Float or Null) as Battery {
        var hl = (hoursLeft == null || hoursLeft < 0.3) ? 1.45 : hoursLeft;
        var level = 64.0;
        var rate = (64.0 - 41.0) / hl;
        var plugged = false;
        if (phoneMode.equals("tight")) {
            level = 40.0;
            rate = (40.0 - 12.0) / hl;
        } else if (phoneMode.equals("empty")) {
            level = 22.0;
            rate = 22.0 * 60 / 38;
        } else if (phoneMode.equals("same")) {
            level = 24.0;
            rate = 24.0 * 60 / 50;
        } else if (phoneMode.equals("last")) {
            level = 3.0;
            rate = 3.0 * 60 / 8;
        } else if (phoneMode.equals("charge")) {
            level = 71.0;
            rate = -40.0;
            plugged = true;
        }
        var minutes = phoneMode.equals("measure") ? 10 : 30;   // history length
        var b = new Battery();
        for (var i = 0; i <= minutes; i++) {
            b.update(1000000 + i * 60, level + rate * (minutes - i) / 60.0, plugged, hoursLeft);
        }
        return b;
    }

    // ":sig-5g" | ":sig-4g" | ":sig-3g" | ":sig-weak" (4G, one stair) | ":sig-none" after any scenario: the phone's signal.
    // Without one: 5G, so every screen shows its whole status row; ":sig-off" = no answer from the phone app.
    function signal(s as PhoneSignal) as Void {
        if (sigMode.equals("off")) {
            return;
        }
        if (sigMode.length() == 0) {
            sigMode = "5g";
        }
        s.bars = sigMode.equals("none") ? 0 : (sigMode.equals("weak") ? 1 : (sigMode.equals("4g") ? 2 : 4));
        s.net = sigMode.equals("5g") ? "5G" : (sigMode.equals("3g") ? "3G" : (sigMode.equals("none") ? "" : "4G"));
    }

    // Called right before drawing (after the view's own matching): force the "wide" and wind scenario values.
    function post(m as RideModel) as Void {
        var worst = windMode.equals("wind-long");
        if (worst) {   // worst case for the status row
            m.wTemp = -12;
            m.wLo = -15;
            m.wHi = -10;
            var r = m.rain;
            for (var h = 0; r != null && h < 24; h++) {
                r.temp[h] = (h % 2 == 0) ? -15 : -10;
            }
        }
        var none = windMode.equals("wind-none");
        m.wWind = none ? null : (worst ? 45.0 : 28.0) / 3.6;
        m.wFrom = none ? null : windFrom;
        m.wHead = windMode.equals("wind-nohead") ? null : 0;
        m.windRefresh();
        if (label.equals("rain-route")) {   // a slow average, stops included: an hour is short enough for three levels
            m.elapsedMs = (m.done / 1.93 * 1000).toNumber();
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
        var onCourse = !offStart;
        if (offStart) {
            s = s0;
        } else if (e >= s0 + DETOUR_M) {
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
        m.speed = speedMs;     // 24.3 km/h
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
