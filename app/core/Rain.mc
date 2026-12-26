import Toybox.Lang;
import Toybox.Math;
import Toybox.Weather;

// Rain forecast of today and tomorrow, pure logic (RainTest): parsing, levels, headline, peaks, day change, storage.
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
    const AHEAD_H = 12;               // the headline looks this far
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

    // Is anything known about today? (the corner of the status row)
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

    // [title, note] from `now` (hours from local midnight) over the next AHEAD_H hours; numbers first (rule 8b).
    function headline(d as RainData or Null, now as Float) as Array<String> {
        var none = ["no forecast", ""] as Array<String>;
        var hc = now.toNumber();
        if (d == null || hc < 0 || hc >= HOURS) {
            return none;
        }
        var end = (hc + AHEAD_H > HOURS) ? HOURS : hc + AHEAD_H;
        var mm = d.mm;
        var s = hc;
        while (s < end && !wet(mm[s])) {
            s++;
        }
        if (s < end) {
            var e = s;
            while (e < HOURS && wet(mm[e])) {
                e++;
            }
            var len = (e - s).format("%d") + " h long";
            if (s == hc) {
                var l = level(mm[hc]);
                var title = (l == LIGHT) ? "light rain now" : ((l == MID) ? "rain now" : "heavy rain now");
                if (e < HOURS && mm[e] != NONE) {
                    len += ", dry after " + hourText(e);
                }
                return [title, len] as Array<String>;
            }
            var w = s - now;
            var t = (w < 0.5) ? "<1 h to rain" : "~" + (w + 0.5).toNumber().format("%d") + " h to rain";
            for (var i = s; i < e; i++) {
                if (level(mm[i]) == HEAVY) {
                    len += ", heavy at " + hourText(i);
                    break;
                }
            }
            return [t, len] as Array<String>;
        }
        var i = hc;
        while (i < end && mm[i] == NONE) {   // Garmin's forecast has no current hour
            i++;
        }
        var n = 0;
        while (i < end && mm[i] != NONE) {
            n++;
            i++;
        }
        return (n == 0) ? none : [n.format("%d") + " h dry", ""] as Array<String>;
    }
}

// Where things stand on the RAIN screen (480x800) and in the corner of the status row.
class RainLayout {
    static const X0 = 24;
    static const STEP = 18;            // one hour of a day chart (24 h = 432 px)
    static const BAR_W = 15;
    static const CHART_H = 70;
    static const DRY_H = 4;
    static const TODAY_LABEL = 190;    // baselines
    static const TODAY_BASE = 296;     // bottom of the bars
    static const TOMORROW_LABEL = 390;
    static const TOMORROW_BASE = 496;
    static const HOUR_DY = 27;         // hour numbers / temperatures under the bars (baselines)
    static const TEMP_DY = 54;
    static const PEAK_DY = 6;          // peak number baseline above its bar
    static const PEAK_BOX = 28;        // its black backing starts this far above the bar (25 px high)
    static const CORNER_X = 384;
    static const CORNER_STEP = 3;
    static const CORNER_W = 72;
    static const CORNER_H = 27;
    static const CORNER_TOP = 734;
    static const CORNER_BOTTOM = 768;
    static const TAP_TOP = 728;        // a tap from here down opens the screen

    // x of the centre of a peak number w px wide over the bar of hour k (0..23): inside 24..456 and, when `minLeft` says
    // that the number before is at the same height, right of it. -1 = no room.
    static function peakX(k as Number, w as Number, minLeft as Number) as Number {
        var half = (w + 1) / 2;
        var cx = X0 + k * STEP + BAR_W / 2;
        cx = (cx < X0 + half) ? X0 + half : cx;
        cx = (cx - half < minLeft) ? minLeft + half : cx;
        return (cx + half > 456) ? ((456 - half - half < minLeft) ? -1 : 456 - half) : cx;
    }

    // Do the backings of two numbers over bars of heights a and b share any row?
    static function sameRows(a as Number, b as Number) as Boolean {
        return (a - b).abs() < PEAK_BOX - 3;
    }

    static function statusHit(x as Number, y as Number) as Boolean {
        return x >= 0 && x < 480 && y >= TAP_TOP && y < 800;
    }
}
