import Toybox.Lang;
import Toybox.Math;

// All ride state shared by the three screens. Fed once per second by EpField (real data) or DemoRide (demo builds)
// through update(); the views only read. Integer maths where possible; the only allocations after construction
// are in load*(), setPlace() and the sparkline compaction.
class RideModel {
    const SPARK_MAX = 120;
    const SPARK_STRIDE0 = 10000;   // ms of riding per sparkline point at the start (doubles when the buffer is full)
    const MAX_DT = 120000;         // ignore timer jumps longer than this (ms)
    const JOIN_OFF = 50;           // m: off-course distance up to which dtd is trusted before the course was joined
    const LEAVE_OFF = 100;         // m: ... and after it (hysteresis: GPS noise must not flicker)

    // ---- time
    var timerMs as Number = 0;     // moving (timer) time
    var elapsedMs as Number = 0;   // total time incl. stops
    var nowHours as Float = 12.0;  // local time of day

    // ---- course
    var hasCourse as Boolean = false;           // a positive distanceToDestination was seen at least once
    var approx as Boolean = false;              // off course: remaining distance / ascent are estimates
    var remaining as Numeric or Null = null;    // m, null = no course
    var done as Numeric = 0;                    // m ridden (odometer)
    var speed as Float or Null = null;          // current speed, m/s, null = not known yet
    var maxSpeed as Float or Null = null;       // m/s, null = not known yet
    var ascentDone as Numeric = 0;              // m climbed so far
    var ascentRemaining as Number or Null = null;
    // Raw course inputs of the last sample (the route view matches the stored routes from them)
    var dtdRaw as Numeric or Null = null;        // distanceToDestination as the model uses it: 0 = not on the course (also
                                                 // when the Edge reported a value we do not trust, see dtdTrusted)
    var dtdSeen as Numeric or Null = null;       // distanceToDestination exactly as reported (for the log)
    var offDist as Numeric or Null = null;       // offCourseDistance, m (null = no course)
    var destName as String or Null = null;       // nameOfDestination
    var posLat as Float or Null = null;          // rider position, degrees
    var posLon as Float or Null = null;
    // Position on the MATCHED route (set by the route view): metres along it; before the rider first reached the course
    // it is 0 (preStart); off the course it stays at the last on-course value.
    var routePos as Number = 0;
    var preStart as Boolean = false;
    var profile as RouteProfile = new RouteProfile();
    var shape as RouteShape = new RouteShape();
    var routeHi as Number or Null = null;        // highest / lowest point of the matched route, whole m (null: no shape)
    var routeLo as Number or Null = null;
    private var _remainingLast as Numeric = 0;
    private var _elapsedLast as Numeric = 0;

    // ---- heart rate
    var hr as Number or Null = null;
    (:hr) var hrMax as Number = 0;
    (:hr) var bounds as Array<Number> = Zones.loadBounds();
    (:hr) var zoneMs as Array<Number> = [0, 0, 0, 0, 0] as Array<Number>;
    (:hr) var surges as Number = 0;
    (:hr) var spark as Array<Number> = new [120] as Array<Number>;
    (:hr) var sparkN as Number = 0;
    (:hr) private var _hrSum as Float = 0.0;       // sum of hr * seconds
    (:hr) private var _hrMs as Number = 0;
    (:hr) private var _hardMs as Number = 0;
    (:hr) private var _surgeCounted as Boolean = false;
    (:hr) private var _stride as Number = SPARK_STRIDE0;
    (:hr) private var _accMs as Number = 0;
    (:hr) private var _accSum as Float = 0.0;
    private var _lastTimer as Number = -1;

    // ---- sun (local hours)
    (:sun) var sun as SunTimes = new SunTimes();

    // ---- weather (Wx.read; null = not available yet)
    var wTemp as Number or Null = null;   // deg C now
    var wLo as Number or Null = null;     // today's low / high
    var wHi as Number or Null = null;
    var rain as RainData or Null = null;  // hourly rain of today and tomorrow (Rain)
    var wKind as Number = -1;             // Wx.SUN .. Wx.SNOW, -1 = none
    var wWind as Float or Null = null;    // wind speed, m/s
    var wFrom as Number or Null = null;   // direction the wind comes from, deg (true north)
    var wHead as Number or Null = null;   // smoothed heading, deg; null = unknown (standing since start)
    var wState as Number = 0;             // Wind.NONE / TAIL / HEAD (arrow colour, with hysteresis)
    private var _hx as Float = 0.0;       // heading as a smoothed unit vector (east, north)
    private var _hy as Float = 0.0;
    private var _hMs as Number = 0;

    // Feed the heading (rad, true north) while moving; standing still keeps the last smoothed value.
    function windHeading(rad as Float or Null, speed as Float or Null, nowMs as Number) as Void {
        if (rad != null && speed != null && speed >= Wind.MIN_SPEED) {
            var x = Math.sin(rad).toFloat();
            var y = Math.cos(rad).toFloat();
            if (wHead == null) {
                _hx = x;
                _hy = y;
            } else {
                var dt = nowMs - _hMs;
                dt = (dt < 1 || dt > 10000) ? 1000 : dt;
                _hx = Wind.blend(_hx, x, dt);
                _hy = Wind.blend(_hy, y, dt);
            }
            _hMs = nowMs;
            if (_hx * _hx + _hy * _hy > 0.01) {
                wHead = Wind.bearing(_hx, _hy);
            }
        }
        windRefresh();
    }

    // Wind relative to the rider: where it comes from (0 = in the face); null without wind or heading.
    function windRel() as Number or Null {
        var f = wFrom;
        var h = wHead;
        return (wWind != null && f != null && h != null) ? Wind.rel(f, h) : null;
    }

    // Colour state from the current wind and heading (call after either changed).
    function windRefresh() as Void {
        var w = wWind;
        var r = windRel();
        wState = (w != null && r != null) ? Wind.state(Wind.along(Wind.kmh(w), r), wState) : Wind.NONE;
    }

    (:nohr) private function resetHr() as Void {}

    (:hr) private function resetHr() as Void {
        for (var i = 0; i < 5; i++) {
            zoneMs[i] = 0;
        }
        hrMax = 0;
        surges = 0;
        sparkN = 0;
        _hrSum = 0.0;
        _hrMs = 0;
        _hardMs = 0;
        _surgeCounted = false;
        _stride = SPARK_STRIDE0;
        _accMs = 0;
        _accSum = 0.0;
    }

    // Forget the ride (demo loop restart). Keeps profile, zones and sun.
    function reset() as Void {
        timerMs = 0;
        elapsedMs = 0;
        hasCourse = false;
        approx = false;
        remaining = null;
        done = 0;
        speed = null;
        maxSpeed = null;
        ascentDone = 0;
        ascentRemaining = null;
        _remainingLast = 0;
        _elapsedLast = 0;
        dtdRaw = null;
        dtdSeen = null;
        routePos = 0;
        preStart = false;
        hr = null;
        resetHr();
        _lastTimer = -1;
    }

    // hi / lo: exact highest and lowest point from the server (anything else: from the shape, see MinMax.pick).
    function loadRoute(profileText as String or Null, elevationText as String or Null, hi as Object or Null,
                       lo as Object or Null) as Void {
        profile.load(profileText);
        shape.load(elevationText, profile.length());
        var x = MinMax.pick(hi, lo, shape.maxEle, shape.minEle);
        routeHi = shape.hasShape() ? x[0] : null;
        routeLo = shape.hasShape() ? x[1] : null;
        routePos = 0;
        preStart = false;
        ascentRemaining = null;
    }

    // The route view reports where the rider is on the matched route (metres along it) and whether he has not reached
    // it yet (preStart: the whole route is still ahead, shown as an estimate).
    function setRoutePos(pos as Number, pre as Boolean) as Void {
        routePos = pos;
        preStart = pre;
        if (pre && profile.hasProfile()) {
            remaining = profile.length();
        }
        updateAscentRemaining();
    }

    // Distance to go at the last sample on the course (dtd > 0), 0 = never on it.
    function lastDtd() as Numeric {
        return _remainingLast;
    }

    // The Edge gave the distance to go of the wrong pass of a road the route uses twice (RouteMatch.keepPlace): use this one
    // instead for the sample just fed.
    function correctDtd(dtd as Number) as Void {
        dtdRaw = dtd;
        remaining = dtd;
        _remainingLast = dtd;
        updateAscentRemaining();
    }

    // The rider is not on the course after all (the route view found a "joined" sample was Garmin's path to the
    // start): forget the on-course state, as if no distance to destination had been seen.
    function unjoin() as Void {
        hasCourse = false;
        approx = false;
        remaining = null;
        _remainingLast = 0;
        _elapsedLast = 0;
        updateAscentRemaining();
    }

    // Is a reported distance to destination the distance along the course? While Garmin navigates the rider TO the
    // course it can be the length of its temporary path instead, but offCourseDistance stays truthful: trust dtd only
    // within JOIN_OFF (course not joined yet) / LEAVE_OFF (joined) metres of the course. off == null: no information.
    function dtdTrusted(dtd as Numeric or Null, off as Numeric or Null, joined as Boolean) as Boolean {
        return dtd != null && dtd > 0 && (off == null || off <= (joined ? LEAVE_OFF : JOIN_OFF));
    }

    // The course ended / was cleared: forget everything about it.
    function clearCourse() as Void {
        hasCourse = false;
        approx = false;
        remaining = null;
        _remainingLast = 0;
        _elapsedLast = 0;
        routePos = 0;
        preStart = false;
        updateAscentRemaining();
    }

    (:sun) function setPlace(lat as Float, lon as Float, year as Number, month as Number, day as Number, tzHours as Float) as Void {
        sun.compute(lat, lon, year, month, day, tzHours);
    }

    // One sample. dtd == null: no course or off course (the API cannot tell them apart).
    function update(timer as Number, elapsed as Number, distance as Numeric, ascent as Numeric,
                    dtd as Numeric or Null, hrNow as Number or Null, now as Float) as Void {
        var dt = (_lastTimer >= 0) ? timer - _lastTimer : 0;
        _lastTimer = timer;
        timerMs = timer;
        elapsedMs = elapsed;
        nowHours = now;
        hr = hrNow;
        dtdSeen = dtd;
        if (dtd != null && dtd > 0 && !dtdTrusted(dtd, offDist, hasCourse)) {
            dtd = 0;   // away from the course: the same as the Edge's 0 = not on it
        }
        dtdRaw = dtd;
        if (hrNow != null && hrNow > 0 && dt > 0 && dt <= MAX_DT) {
            addHr(hrNow, dt);
        }
        updateCourse(distance, ascent, dtd);
    }

    (:nohr) private function addHr(h as Number, dt as Number) as Void {}

    (:hr) private function addHr(h as Number, dt as Number) as Void {
        var z = Zones.zoneOf(h, bounds);
        zoneMs[z] += dt;
        _hrSum += h * (dt / 1000.0);
        _hrMs += dt;
        if (h > hrMax) {
            hrMax = h;
        }
        if (z >= 3) {
            _hardMs += dt;
            if (!_surgeCounted && _hardMs >= Zones.SURGE_MS) {
                surges++;
                _surgeCounted = true;
            }
        } else {
            _hardMs = 0;
            _surgeCounted = false;
        }
        _accMs += dt;
        _accSum += h * (dt / 1000.0);
        if (_accMs >= _stride) {
            if (sparkN >= SPARK_MAX) {
                for (var i = 0; i < SPARK_MAX / 2; i++) {
                    spark[i] = (spark[2 * i] + spark[2 * i + 1] + 1) / 2;
                }
                sparkN = SPARK_MAX / 2;
                _stride *= 2;
            }
            spark[sparkN] = (_accSum / (_accMs / 1000.0) + 0.5).toNumber();
            sparkN++;
            _accMs = 0;
            _accSum = 0.0;
        }
    }

    (:hr) function hrAvg() as Number {
        return (_hrMs > 0) ? (_hrSum / (_hrMs / 1000.0) + 0.5).toNumber() : 0;
    }

    private function updateCourse(distance as Numeric, ascent as Numeric, dtd as Numeric or Null) as Void {
        done = distance;
        ascentDone = ascent;
        if (dtd != null && dtd <= 0) {
            dtd = null;   // the Edge reports 0 m to go whenever the rider is not on the course (start, navigating to
                          // it, off it): no on-course value, same as null
        }
        if (dtd != null) {
            hasCourse = true;
            approx = false;
            remaining = dtd;
            _remainingLast = dtd;
            _elapsedLast = done;
        } else if (hasCourse) {
            approx = true; // off course: extrapolate from the last on-course state
            remaining = estimateRemaining(_remainingLast, _elapsedLast, done);
        } else {
            approx = false;
            remaining = null;
        }
        updateAscentRemaining();
    }

    // Recompute remaining ascent right after a profile change (no wait for the next sample).
    function refreshAscent() as Void {
        updateAscentRemaining();
    }

    private function updateAscentRemaining() as Void {
        ascentRemaining = null;
        if (profile.hasProfile()) {
            // only a profile the route view matched to the course is loaded; position = routePos on that route
            if (profile.length() > 0 && (remaining != null || preStart)) {
                var left = profile.length() - routePos;
                ascentRemaining = profile.remainingAscent((left < 0) ? 0 : left);
            }
        } else if (profile.plannedAscent() > 0) {
            var left = profile.plannedAscent() - ascentDone;
            ascentRemaining = (left > 0) ? left.toNumber() : 0;
        }
    }

    // True when a profile of the matched course is loaded.
    function profileUsable() as Boolean {
        return profile.hasProfile();
    }

    // Fraction of the route ridden, 0..1: position on the matched route (not the odometer); without a profile
    // the odometer share of (ridden + remaining).
    function routeFraction() as Float {
        if (profile.hasProfile() && profile.length() > 0) {
            var f = routePos.toFloat() / profile.length().toFloat();
            return (f < 0.0) ? 0.0 : ((f > 1.0) ? 1.0 : f);
        }
        var rem = remaining;
        if (rem == null) {
            return 0.0;
        }
        var total = done + rem;
        if (total <= 0) {
            return 0.0;
        }
        var g = done.toFloat() / total.toFloat();
        return (g < 0.0) ? 0.0 : ((g > 1.0) ? 1.0 : g);
    }

    // Show the "Off route" look (warning curtain and label): the rider left the course after being on it (approx), or a course is loaded and the Edge
    // reports him more than LEAVE_OFF from it (the field may have started while he was already off it, so approx never
    // became true) -- on every screen alike (the Route screen may also say "<X> km to route").
    function offRoute() as Boolean {
        var off = offDist;
        return approx || (off != null && off > LEAVE_OFF);
    }

    // Remaining distance / ascent are estimates: off the course or the course not reached yet.
    function estimate() as Boolean {
        return approx || preStart;
    }

    // Average speed incl. stops, m/s; null until there is meaningful movement.
    function avgSpeedAll() as Float or Null {
        if (elapsedMs < 60000 || done < 100) {
            return null;
        }
        return done.toFloat() / (elapsedMs / 1000.0);
    }

    // Average speed while riding (timer time), m/s.
    function avgSpeedMoving() as Float {
        return (timerMs > 0) ? done.toFloat() / (timerMs / 1000.0) : 0.0;
    }

    // "~1h 26m left" until the estimated finish (incl. stops, matches the finish time); null = unknown / absurdly far.
    function timeLeftText() as String or Null {
        var eta = finishEta();
        if (eta == null || eta - nowHours >= 100.0) {
            return null;
        }
        return "~" + Fmt.durTxtMin(Fmt.minutes(eta) - Fmt.minutes(nowHours)) + " left";   // = shown finish - shown clock
    }

    // Finish time (local hours, may exceed 24): now + remaining / average speed incl. stops. null = unknown.
    function finishEta() as Float or Null {
        var rem = remaining;
        var v = avgSpeedAll();
        if (rem == null || v == null || v <= 0.0 || preStart) {
            return null;
        }
        return nowHours + rem.toFloat() / v / 3600.0;
    }
}
