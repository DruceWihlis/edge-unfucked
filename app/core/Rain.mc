import Toybox.Lang;
import Toybox.Math;
import Toybox.Weather;

// Rain forecast of today and tomorrow, pure logic (RainTest): parsing, levels, the facts in words, the rain ahead on a route, peaks, day change, storage.
// Hour h of the 48 is h:00..h+1:00 counted from local midnight today.
class RainData {
    var day as Number;                 // epoch s of local midnight today
    var at as Number;                  // epoch s the data was fetched
    var exact as Boolean;              // true = Open-Meteo (mm are real), false = Garmin conditions (nominal strengths)
    var mm as Array<Number>;           // mm per hour * 10, Rain.NONE = unknown
    var temp as Array<Number>;         // deg C rounded, Rain.NO_TEMP = unknown

    function initialize(day0 as Number, fetched as Number, isExact as Boolean) {
        day = day0;
        at = fetched;
        exact = isExact;
        mm = new [Rain.HOURS] as Array<Number>;
        temp = new [Rain.HOURS] as Array<Number>;
        for (var i = 0; i < Rain.HOURS; i++) {
            mm[i] = Rain.NONE;
            temp[i] = Rain.NO_TEMP;
        }
    }
}

module Rain {
    const HOURS = 48;
    const NONE = -1;
    const NO_TEMP = -999;
    const LIGHT = 0;
    const MID = 1;
    const HEAVY = 2;
    const AHEAD_H = 12;               // "dry" / "to rain" about today looks this far
    const SPEED_UNKNOWN = 5.0;        // m/s for the rain ahead while the average is not known yet
    const STALE_S = 6 * 3600;         // Open-Meteo data older than this gives way to Garmin's
    const OK_S = 3600;
    const GIVE_UP_MS = 45000;

    // Seconds to the next request after `fails` failures in a row.
    function retryS(fails as Number) as Number {
        return (fails <= 0) ? OK_S : ((fails == 1) ? 120 : ((fails == 2) ? 300 : 900));
    }

    // Under 0.1 mm is dry.
    function wet(mm10 as Number) as Boolean {
        return mm10 >= 1;
    }

    function level(mm10 as Number) as Number {
        return (mm10 < 25) ? LIGHT : ((mm10 < 75) ? MID : HEAVY);
    }

    // Bar height: square root so that a drizzle still shows; 10 mm and more is full.
    function barH(mm10 as Number, full as Number, least as Number) as Number {
        var v = (mm10 > 100) ? 100 : mm10;
        var h = Math.round(full * Math.sqrt(v / 100.0)).toNumber();
        return (h < least) ? least : h;
    }

    // "0.4", "9.5", from 10 mm on whole: "12".
    function mmText(mm10 as Number) as String {
        return (mm10 >= 100) ? ((mm10 + 5) / 10).format("%d") : (mm10 / 10).format("%d") + "." + (mm10 % 10).format("%d");
    }

    function num(v as Object or Null) as Boolean {
        return v instanceof Number || v instanceof Float || v instanceof Double || v instanceof Long;
    }

    // Open-Meteo reply (hourly temperature_2m + precipitation, unixtime) for the day starting at day0; null = garbage.
    // `precipitation` at a time is the sum of the hour BEFORE it, so it goes to the previous hour.
    function parse(data as Object or Null, day0 as Number, fetched as Number) as RainData or Null {
        if (!(data instanceof Dictionary)) {
            return null;
        }
        var h = data["hourly"] as Object or Null;
        if (!(h instanceof Dictionary)) {
            return null;
        }
        var time = h["time"];
        var tt = h["temperature_2m"];
        var pp = h["precipitation"];
        if (!(time instanceof Array && tt instanceof Array && pp instanceof Array)
                || tt.size() != time.size() || pp.size() != time.size()) {
            return null;
        }
        var d = new RainData(day0, fetched, true);
        var any = false;
        for (var i = 0; i < time.size(); i++) {
            var at = time[i];
            var t = tt[i];
            var p = pp[i];
            if (!(at instanceof Number || at instanceof Long) || !(t == null || num(t as Object)) || !(p == null || num(p as Object))) {
                return null;
            }
            var s = at.toNumber() - day0;
            if (s < 0) {
                continue;
            }
            var k = s / 3600;
            if (k < HOURS && t != null) {
                d.temp[k] = Math.round((t as Numeric).toFloat()).toNumber();
                any = true;
            }
            if (k >= 1 && k <= HOURS && p != null) {
                var v = (p as Numeric).toFloat();
                if (v < 0.0) {
                    return null;
                }
                d.mm[k - 1] = (v * 10.0 + 0.01).toNumber();   // +0.01: 0.7 must not become 6
                any = true;
            }
        }
        return any ? d : null;
    }

    // Nominal mm * 10 of a Garmin weather condition (never its precipitationChance: docs/findings.md).
    function nominal(c as Number) as Number {
        switch (c) {
            case Weather.CONDITION_LIGHT_RAIN:
            case Weather.CONDITION_DRIZZLE:
            case Weather.CONDITION_LIGHT_SHOWERS:
            case Weather.CONDITION_SCATTERED_SHOWERS:
            case Weather.CONDITION_LIGHT_RAIN_SNOW:
            case Weather.CONDITION_CHANCE_OF_SHOWERS:
            case Weather.CONDITION_CHANCE_OF_SNOW:
            case Weather.CONDITION_CHANCE_OF_THUNDERSTORMS:
            case Weather.CONDITION_CHANCE_OF_RAIN_SNOW:
            case Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN:
            case Weather.CONDITION_CLOUDY_CHANCE_OF_SNOW:
            case Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN_SNOW:
                return 10;
            case Weather.CONDITION_RAIN:
            case Weather.CONDITION_SHOWERS:
            case Weather.CONDITION_THUNDERSTORMS:
            case Weather.CONDITION_SCATTERED_THUNDERSTORMS:
            case Weather.CONDITION_UNKNOWN_PRECIPITATION:
            case Weather.CONDITION_SNOW:
            case Weather.CONDITION_LIGHT_SNOW:
            case Weather.CONDITION_HEAVY_SNOW:
            case Weather.CONDITION_FLURRIES:
            case Weather.CONDITION_ICE_SNOW:
            case Weather.CONDITION_RAIN_SNOW:
            case Weather.CONDITION_WINTRY_MIX:
            case Weather.CONDITION_SLEET:
            case Weather.CONDITION_FREEZING_RAIN:
                return 40;
            case Weather.CONDITION_HEAVY_RAIN:
            case Weather.CONDITION_HEAVY_SHOWERS:
            case Weather.CONDITION_HEAVY_RAIN_SNOW:
            case Weather.CONDITION_HAIL:
                return 90;
        }
        return 0;
    }

    // Garmin's hourly forecast (parallel arrays, entries may be null); null = nothing for these two days.
    function fromHourly(day0 as Number, fetched as Number, times as Array, conds as Array, temps as Array) as RainData or Null {
        var d = new RainData(day0, fetched, false);
        var any = false;
        for (var i = 0; i < times.size(); i++) {
            var at = times[i];
            if (at == null || (at as Number) < day0) {
                continue;
            }
            var k = ((at as Number) - day0) / 3600;
            if (k >= HOURS) {
                continue;
            }
            var c = conds[i];
            if (c != null) {
                d.mm[k] = nominal(c as Number);
                any = true;
            }
            var t = temps[i];
            if (t != null) {
                d.temp[k] = Math.round((t as Numeric).toFloat()).toNumber();
                any = true;
            }
        }
        return any ? d : null;
    }

    // Garmin's forecast starts at the next hour: keep what an earlier Garmin reading said about the hours it no longer has.
    function keepEarlier(fresh as RainData, old as RainData or Null) as Void {
        if (old == null || old.exact || fresh.exact || old.day != fresh.day) {
            return;
        }
        for (var i = 0; i < HOURS; i++) {
            if (fresh.mm[i] == NONE) {
                fresh.mm[i] = old.mm[i];
            }
            if (fresh.temp[i] == NO_TEMP) {
                fresh.temp[i] = old.temp[i];
            }
        }
    }

    // Do both say the same? (the time of the data only moves when Garmin's forecast does)
    function same(a as RainData, b as RainData or Null) as Boolean {
        if (b == null || a.exact != b.exact || a.day != b.day) {
            return false;
        }
        for (var i = 0; i < HOURS; i++) {
            if (a.mm[i] != b.mm[i] || a.temp[i] != b.temp[i]) {
                return false;
            }
        }
        return true;
    }

    // Is Garmin's forecast wanted instead of / as the data held?
    function wantsFallback(d as RainData or Null, now as Number) as Boolean {
        return d == null || !d.exact || now - d.at > STALE_S;
    }

    // The data as seen on the day starting at day0: tomorrow moves to today; null when it is of no use any more.
    function onDay(d as RainData or Null, day0 as Number) as RainData or Null {
        if (d == null || d.day == day0) {
            return d;
        }
        var diff = day0 - d.day;
        if (diff < 20 * 3600 || diff > 28 * 3600) {   // only the next day (23..25 h with summer time)
            return null;
        }
        var n = new RainData(day0, d.at, d.exact);
        for (var i = 0; i < 24; i++) {
            n.mm[i] = d.mm[i + 24];
            n.temp[i] = d.temp[i + 24];
        }
        return n;
    }

    function serialize(d as RainData) as Dictionary {
        return {"d" => d.day, "at" => d.at, "x" => d.exact ? 1 : 0, "m" => d.mm, "t" => d.temp};
    }

    function restore(v as Object or Null, day0 as Number) as RainData or Null {
        if (!(v instanceof Dictionary)) {
            return null;
        }
        var day = v["d"];
        var at = v["at"];
        var x = v["x"];
        var m = v["m"];
        var t = v["t"];
        if (!(day instanceof Number && at instanceof Number && x instanceof Number && m instanceof Array && t instanceof Array)
                || m.size() != HOURS || t.size() != HOURS) {
            return null;
        }
        var d = new RainData(day, at, x == 1);
        for (var i = 0; i < HOURS; i++) {
            if (!(m[i] instanceof Number && t[i] instanceof Number)) {
                return null;
            }
            d.mm[i] = m[i] as Number;
            d.temp[i] = t[i] as Number;
        }
        return onDay(d, day0);
    }

    // Is anything known about today? (the RAIN block of Daylight)
    function hasToday(d as RainData or Null) as Boolean {
        if (d == null) {
            return false;
        }
        for (var i = 0; i < 24; i++) {
            if (d.mm[i] != NONE) {
                return true;
            }
        }
        return false;
    }

    // 1 = some rain in hours from..to-1, 0 = every known hour is dry, -1 = no hour is known.
    function rainIn(d as RainData, from as Number, to as Number) as Number {
        var res = -1;
        for (var i = from; i < to; i++) {
            if (wet(d.mm[i])) {
                return 1;
            }
            if (d.mm[i] != NONE) {
                res = 0;
            }
        }
        return res;
    }

    // For each run of wet hours within from..to-1 the index of its (first) maximum.
    function peaks(mm as Array<Number>, from as Number, to as Number) as Array<Number> {
        var res = [] as Array<Number>;
        var best = -1;
        for (var i = from; i < to; i++) {
            if (wet(mm[i])) {
                if (best < 0 || mm[i] > mm[best]) {
                    best = i;
                }
            } else if (best >= 0) {
                res.add(best);
                best = -1;
            }
        }
        if (best >= 0) {
            res.add(best);
        }
        return res;
    }

    function hourText(h as Number) as String {
        return (h % 24).format("%d") + ":00";
    }

    function nowText(mm10 as Number) as String {
        var l = level(mm10);
        return (l == LIGHT) ? "light rain now" : ((l == MID) ? "rain now" : "heavy rain now");
    }

    // How long to the rain, as roughly as a forecast knows it, rounded down: "<5 min", "~45 min" (steps of 5), "~1h 30m"
    // (steps of 10, up to 3 h), "~4 h".
    function untilText(hours as Numeric) as String {
        var m = Fmt.minutes(hours);
        if (m < 5) {
            return "<5 min";
        }
        if (m < 60) {
            return "~" + (m / 5 * 5).format("%d") + " min";
        }
        if (m >= 180) {
            return "~" + (m / 60).format("%d") + " h";
        }
        var t = m / 10 * 10;
        return "~" + (t / 60).format("%d") + ((t % 60 == 0) ? " h" : "h " + (t % 60).format("%d") + "m");
    }

    // The one fact about today over the next AHEAD_H hours from `now` (hours from local midnight): [text, is there rain].
    // Numbers first (rule 8b).
    function todayFact(d as RainData or Null, now as Float) as [String, Boolean] {
        var hc = now.toNumber();
        var known = false;
        if (d != null && hc >= 0 && hc < HOURS) {
            if (wet(d.mm[hc])) {
                return [nowText(d.mm[hc]), true];
            }
            for (var i = hc; i < HOURS && i < hc + AHEAD_H; i++) {
                if (wet(d.mm[i])) {
                    return [untilText(i - now) + " to rain", true];
                }
                known = known || d.mm[i] != NONE;
            }
        }
        return [known ? "dry" : "no forecast", false];
    }

    // The one fact about tomorrow: the hours of its wet run, or with several runs how many hours are wet ("rain 15 of
    // 24 h"); "dry" only when the whole day is known.
    function tomorrowFact(d as RainData or Null) as [String, Boolean] {
        var from = -1;
        var to = -1;
        var most = 0;
        var start = -1;
        var sum = 0;
        var known = 0;
        var runs = 0;
        var wetH = 0;
        for (var h = 24; d != null && h <= HOURS; h++) {
            var v = (h < HOURS) ? d.mm[h] : NONE;
            known += (v != NONE) ? 1 : 0;
            if (wet(v)) {
                if (start < 0) {
                    start = h;
                    sum = 0;
                    runs++;
                }
                sum += v;
                wetH++;
            } else if (start >= 0) {
                if (sum > most) {
                    most = sum;
                    from = start;
                    to = h;
                }
                start = -1;
            }
        }
        if (runs > 1) {
            return ["rain " + wetH.format("%d") + " of 24 h", true];
        }
        if (from >= 0) {
            var end = (to == HOURS) ? "24:00" : hourText(to);
            return [hourText(from) + "-" + end + " rain", true];
        }
        return [(known == 24) ? "dry" : ((known == 0) ? "no forecast" : ""), false];
    }

    // "7–11°" ("-15° -10°" below zero): the known temperatures of the day that starts at hour off; "" when there are none.
    // Today's low and high, the one pair both the status row and the rain screen show: from the hourly forecast of that screen,
    // else (no such forecast: Garmin's covers only the hours ahead) Garmin's day `lo` / `hi`; widened to the temperature now.
    function today(d as RainData or Null, now as Number or Null, lo as Number or Null, hi as Number or Null) as Array<Number or Null> {
        if (d != null && d.exact) {
            var a = null;
            var b = null;
            for (var h = 0; h < 24; h++) {
                var t = d.temp[h];
                if (t != NO_TEMP) {
                    a = (a == null || t < a) ? t : a;
                    b = (b == null || t > b) ? t : b;
                }
            }
            if (a != null) {
                lo = a;
                hi = b;
            }
        }
        if (now != null && lo != null && hi != null) {
            lo = (now < lo) ? now : lo;
            hi = (now > hi) ? now : hi;
        }
        return [lo, hi] as Array<Number or Null>;
    }

    function rangeText(lo as Number, hi as Number) as String {
        if (lo == hi) {
            return hi.format("%d") + "°";
        }
        return lo.format("%d") + ((lo < 0) ? "° " : "–") + hi.format("%d") + "°";   // below zero: no dash next to a minus
    }

    function tempRange(d as RainData or Null, off as Number) as String {
        var lo = NO_TEMP;
        var hi = NO_TEMP;
        for (var h = off; d != null && h < off + 24; h++) {
            var t = d.temp[h];
            if (t != NO_TEMP) {
                lo = (lo == NO_TEMP || t < lo) ? t : lo;
                hi = (hi == NO_TEMP || t > hi) ? t : hi;
            }
        }
        if (lo == NO_TEMP) {
            return "";
        }
        return rangeText(lo, hi);
    }

    // Where the rider will meet rain on a route of len m drawn over w px: per stretch of one level [x0, x1, level, metres
    // ahead of the rider]. The hour of a place = now + its distance at v (average incl. stops, m/s); the forecast is the
    // one of where the rider is now.
    function ahead(d as RainData or Null, pos as Numeric, len as Number, v as Float or Null, now as Float, w as Number) as Array<Array<Number>> {
        var res = [] as Array<Array<Number>>;
        if (d == null || len <= 0 || now < 0.0) {
            return res;
        }
        var mps = (v == null || v <= 0.0) ? SPEED_UNKNOWN : v;
        var from = pos.toFloat();
        for (var h = now.toNumber(); h < HOURS && from < len; h++) {
            var to = pos + (h + 1 - now) * 3600.0 * mps;
            to = (to > len) ? len.toFloat() : to;
            var x0 = (from * w / len).toNumber();
            var x1 = (to * w / len).toNumber();
            if (wet(d.mm[h]) && x1 > x0) {
                var l = level(d.mm[h]);
                var last = (res.size() > 0) ? res[res.size() - 1] : null;
                if (last != null && last[1] == x0 && last[2] == l) {
                    last[1] = x1;
                } else {
                    res.add([x0, x1, l, (from - pos).toNumber()] as Array<Number>);
                }
            }
            from = to;
        }
        return res;
    }

    // "1h 36m to rain" when ahead() has stretches: the time until the forecast gets wet, as on Daylight (rain comes to the rider
    // more than the rider to it). null when there is no rain ahead on the route, or it rains already.
    function aheadText(d as RainData or Null, spans as Array<Array<Number>>, now as Float) as String or Null {
        if (d == null || spans.size() == 0 || wet(d.mm[now.toNumber()])) {
            return null;
        }
        for (var h = now.toNumber() + 1; h < HOURS; h++) {
            if (wet(d.mm[h])) {
                return untilText(h - now) + " to rain";
            }
        }
        return null;
    }
}

// Where things stand on the RAIN screen (480x800).
class RainLayout {
    static const X0 = 24;
    static const STEP = 18;            // one hour of a day chart (24 h = 432 px)
    static const BAR_W = 15;
    static const CHART_H = 130;
    static const BAR_MIN = 6;
    static const DRY_H = 4;
    static const TODAY_LABEL = 43;     // baselines
    static const TODAY_BASE = 221;     // bottom of the bars
    static const TOMORROW_LABEL = 312;   // the gap above TOMORROW = the gap above BACK
    static const TOMORROW_BASE = 490;
    static const TEMP_GAP = 14;        // label -> temperature range of the day
    static const HOUR_DY = 33;         // hour labels under the bars (baseline)
    static const PEAK_DY = 6;          // peak number baseline above its bar
    static const PEAK_BOX = 28;        // its black backing starts this far above the bar (25 px high)
    static const MAX_PEAKS = 4;        // numbers on one day chart
    static const PEAK_GAP = 16;        // clear px between two of them
    static const TAP_TOP = 728;        // a tap from here down, right of the clock, opens the screen
    static const TAP_X = 120;

    // Which peak numbers to show, not all of many short showers: the highest first, at most MAX_PEAKS, each over its own bar
    // (inside 24..456) and PEAK_GAP clear of the others. hours = bar of each peak (0..23), mm = its height, w = width of its
    // number. Returns the x of the centre per peak, -1 = not shown.
    static function peakXs(hours as Array<Number>, mm as Array<Number>, w as Array<Number>) as Array<Number> {
        var n = hours.size();
        var cx = new [n] as Array<Number>;
        for (var i = 0; i < n; i++) {
            cx[i] = -1;
        }
        var tried = new [n] as Array<Boolean>;
        var shown = 0;
        for (var round = 0; round < n && shown < MAX_PEAKS; round++) {
            var best = -1;
            for (var i = 0; i < n; i++) {
                if (tried[i] != true && (best < 0 || mm[i] > mm[best])) {
                    best = i;
                }
            }
            tried[best] = true;
            var half = (w[best] + 1) / 2;
            var x = X0 + hours[best] * STEP + BAR_W / 2;
            x = (x < X0 + half) ? X0 + half : ((x > 456 - half) ? 456 - half : x);
            var free = true;
            for (var i = 0; i < n; i++) {
                if (cx[i] >= 0 && (x - cx[i]).abs() < half + (w[i] + 1) / 2 + PEAK_GAP) {
                    free = false;
                }
            }
            if (free) {
                cx[best] = x;
                shown++;
            }
        }
        return cx;
    }

    static function statusHit(x as Number, y as Number) as Boolean {
        return x >= TAP_X && x < 480 && y >= TAP_TOP && y < 800;
    }
}
