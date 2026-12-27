import Toybox.Lang;
import Toybox.Test;
import Toybox.Weather;

const RAIN_DAY0 = 1800000000;

// A reply with hours 0..71 from RAIN_DAY0; precipitation and temperature as given per time index.
(:testOnly)
function rainReply(n as Number, p as Dictionary, t as Dictionary) as Dictionary {
    var time = [] as Array;
    var tt = [] as Array;
    var pp = [] as Array;
    for (var i = 0; i < n; i++) {
        time.add(RAIN_DAY0 + i * 3600);
        tt.add(t.hasKey(i) ? t[i] : 10);
        pp.add(p.hasKey(i) ? p[i] : 0);
    }
    return {"utc_offset_seconds" => 3600, "hourly" => {"time" => time, "temperature_2m" => tt, "precipitation" => pp}};
}

(:testOnly)
function rainData(wetHours as Dictionary) as RainData {
    var d = new RainData(RAIN_DAY0, RAIN_DAY0 + 15 * 3600, true);
    for (var i = 0; i < 48; i++) {
        d.mm[i] = wetHours.hasKey(i) ? wetHours[i] as Number : 0;
    }
    return d;
}

(:test)
function testRainParseShift(logger as Test.Logger) as Boolean {
    var d = Rain.parse(rainReply(72, {0 => 5.0, 1 => 0.7, 3 => 2, 13 => 9.5d, 48 => 1.2, 49 => 8.0, 5 => null},
                                 {0 => 7.6, 13 => 11.4d, 2 => null, 4 => -3.6}), RAIN_DAY0, RAIN_DAY0 + 100) as RainData;
    Test.assertEqualMessage(d.mm[0], 7, "hour 0 takes the value at index 1");
    Test.assertEqualMessage(d.mm[2], 20, "index 3 -> hour 2, a Number");
    Test.assertEqualMessage(d.mm[12], 95, "a Double");
    Test.assertEqualMessage(d.mm[47], 12, "the last hour takes index 48");
    Test.assertEqualMessage(d.mm[4], Rain.NONE, "null");
    Test.assertEqualMessage(d.temp[0], 8, "temperature takes its own index, rounded");
    Test.assertEqualMessage(d.temp[13], 11, "Double");
    Test.assertEqualMessage(d.temp[2], Rain.NO_TEMP, "null temperature");
    Test.assertEqualMessage(d.temp[4], -4, "below zero");
    Test.assertMessage(d.exact && d.at == RAIN_DAY0 + 100 && d.day == RAIN_DAY0, "stamps");
    var s = Rain.parse(rainReply(10, {}, {}), RAIN_DAY0, 0) as RainData;
    Test.assertMessage(s.mm[8] == 0 && s.mm[9] == Rain.NONE, "short reply: the rest is unknown");
    return true;
}

(:test)
function testRainParseGarbage(logger as Test.Logger) as Boolean {
    var bad = [null, "x", 5, {}, {"hourly" => 1}, {"hourly" => {"time" => [1]}},
               {"hourly" => {"time" => [RAIN_DAY0], "temperature_2m" => [1, 2], "precipitation" => [0]}},
               {"hourly" => {"time" => ["a"], "temperature_2m" => [1], "precipitation" => [0]}},
               {"hourly" => {"time" => [RAIN_DAY0], "temperature_2m" => ["1"], "precipitation" => [0]}},
               {"hourly" => {"time" => [RAIN_DAY0 + 3600], "temperature_2m" => [1], "precipitation" => [-2.0]}},
               {"hourly" => {"time" => [], "temperature_2m" => [], "precipitation" => []}},
               {"hourly" => {"time" => [5], "temperature_2m" => [1], "precipitation" => [0]}}] as Array;
    for (var i = 0; i < bad.size(); i++) {
        Test.assertMessage(Rain.parse(bad[i] as Object or Null, RAIN_DAY0, 0) == null, "garbage " + i);
    }
    return true;
}

(:test)
function testRainLevels(logger as Test.Logger) as Boolean {
    Test.assertMessage(!Rain.wet(0) && !Rain.wet(Rain.NONE) && Rain.wet(1), "0.1 mm is the first rain");
    Test.assertEqualMessage(Rain.level(24), Rain.LIGHT, "2.4");
    Test.assertEqualMessage(Rain.level(25), Rain.MID, "2.5");
    Test.assertEqualMessage(Rain.level(74), Rain.MID, "7.4");
    Test.assertEqualMessage(Rain.level(75), Rain.HEAVY, "7.5");
    Test.assertEqualMessage(Rain.barH(100, 70, 5), 70, "10 mm full");
    Test.assertEqualMessage(Rain.barH(400, 70, 5), 70, "clamped");
    Test.assertEqualMessage(Rain.barH(1, 70, 5), 7, "0.1 mm");
    Test.assertEqualMessage(Rain.barH(1, 27, 6), 6, "least height");
    Test.assertEqualMessage(Rain.mmText(4), "0.4", "under 1");
    Test.assertEqualMessage(Rain.mmText(95), "9.5", "one decimal");
    Test.assertEqualMessage(Rain.mmText(124), "12", "whole from 10 on");
    Test.assertEqualMessage(Rain.retryS(0), 3600, "hourly");
    Test.assertMessage(Rain.retryS(1) == 120 && Rain.retryS(2) == 300 && Rain.retryS(3) == 900 && Rain.retryS(9) == 900, "backoff");
    return true;
}

(:test)
function testRainConditions(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(Rain.nominal(Weather.CONDITION_DRIZZLE), 10, "drizzle");
    Test.assertEqualMessage(Rain.nominal(Weather.CONDITION_CHANCE_OF_THUNDERSTORMS), 10, "chance of = light");
    Test.assertEqualMessage(Rain.nominal(Weather.CONDITION_RAIN), 40, "rain");
    Test.assertEqualMessage(Rain.nominal(Weather.CONDITION_LIGHT_SNOW), 40, "snow kinds");
    Test.assertEqualMessage(Rain.nominal(Weather.CONDITION_HAIL), 90, "hail");
    Test.assertEqualMessage(Rain.nominal(Weather.CONDITION_CLOUDY), 0, "cloudy is dry");
    var h = 3600;
    var d = Rain.fromHourly(RAIN_DAY0, 1, [RAIN_DAY0 - h, RAIN_DAY0 + 15 * h, RAIN_DAY0 + 16 * h, null, RAIN_DAY0 + 48 * h] as Array,
                            [Weather.CONDITION_RAIN, Weather.CONDITION_HEAVY_RAIN, null, 3, 3] as Array,
                            [1, 12.6, 9, 1, 1] as Array) as RainData;
    Test.assertMessage(!d.exact && d.mm[15] == 90 && d.temp[15] == 13, "mapped");
    Test.assertMessage(d.mm[16] == Rain.NONE && d.temp[16] == 9 && d.mm[0] == Rain.NONE, "missing stays null");
    Test.assertMessage(Rain.fromHourly(RAIN_DAY0, 1, [] as Array, [] as Array, [] as Array) == null, "nothing");
    var next = Rain.fromHourly(RAIN_DAY0, 2, [RAIN_DAY0 + 16 * h] as Array, [Weather.CONDITION_CLEAR] as Array, [8] as Array) as RainData;
    Rain.keepEarlier(next, d);
    Test.assertMessage(!Rain.same(next, d) && Rain.same(next, next), "a new hour is a change");
    Test.assertMessage(next.mm[15] == 90 && next.mm[16] == 0 && next.temp[16] == 8, "the earlier reading fills the past");
    Test.assertMessage(Rain.wantsFallback(null, 0) && Rain.wantsFallback(d, 1), "no data / Garmin data: read Garmin");
    var a = rainData({});
    Test.assertMessage(!Rain.wantsFallback(a, a.at + Rain.STALE_S) && Rain.wantsFallback(a, a.at + Rain.STALE_S + 1), "6 h");
    return true;
}

(:test)
function testRainTodayFact(logger as Test.Logger) as Boolean {
    var w = rainData({0 => 60, 18 => 12, 19 => 40, 20 => 95});
    Test.assertEqualMessage(Rain.todayFact(w, 15.37)[0], "~2h 30m to rain", "ahead");
    Test.assertEqualMessage(Rain.todayFact(w, 17.6)[0], "~20 min to rain", "steps of 5");
    Test.assertEqualMessage(Rain.todayFact(w, 18.2)[0], "light rain now", "now light");
    Test.assertEqualMessage(Rain.todayFact(w, 19.0)[0], "rain now", "now");
    Test.assertEqualMessage(Rain.todayFact(w, 20.5)[0], "heavy rain now", "now heavy");
    var n = Rain.todayFact(rainData({16 => 10}), 14.4);
    Test.assertMessage(n[0].equals("~1h 30m to rain") && n[1], n[0]);
    n = Rain.todayFact(rainData({30 => 90}), 14.4);
    Test.assertMessage(n[0].equals("dry") && !n[1], "nothing within 12 h");
    Test.assertEqualMessage(Rain.todayFact(rainData({25 => 80}), 23.0)[0], "~2 h to rain", "across midnight");
    var u = new RainData(RAIN_DAY0, 0, false);
    Test.assertEqualMessage(Rain.todayFact(u, 14.4)[0], "no forecast", "nothing known");
    Test.assertEqualMessage(Rain.todayFact(null, 14.4)[0], "no forecast", "no data");
    u.mm[16] = 0;
    Test.assertEqualMessage(Rain.todayFact(u, 14.4)[0], "dry", "as far as known");
    return true;
}

(:test)
function testRainTomorrowFact(logger as Test.Logger) as Boolean {
    var f = Rain.tomorrowFact(rainData({30 => 5, 31 => 9, 32 => 28, 33 => 31, 34 => 7}));
    Test.assertMessage(f[0].equals("6:00-11:00 rain") && f[1], f[0]);
    Test.assertEqualMessage(Rain.tomorrowFact(rainData({26 => 5, 40 => 30, 41 => 30}))[0], "rain 3 of 24 h", "several runs: the wet hours");
    Test.assertEqualMessage(Rain.tomorrowFact(rainData({47 => 5}))[0], "23:00-24:00 rain", "to the end of the day");
    f = Rain.tomorrowFact(rainData({3 => 50}));
    Test.assertMessage(f[0].equals("dry") && !f[1], "today's rain is not tomorrow's");
    var u = new RainData(RAIN_DAY0, 0, false);
    Test.assertEqualMessage(Rain.tomorrowFact(u)[0], "no forecast", "nothing known");
    u.mm[24] = 0;
    Test.assertEqualMessage(Rain.tomorrowFact(u)[0], "", "partly known: no dry claim");
    Test.assertEqualMessage(Rain.tomorrowFact(null)[0], "no forecast", "no data");
    return true;
}

(:test)
function testRainTempRange(logger as Test.Logger) as Boolean {
    var d = new RainData(RAIN_DAY0, 0, false);
    Test.assertEqualMessage(Rain.tempRange(d, 0), "", "unknown");
    d.temp[3] = -2;
    d.temp[14] = 11;
    d.temp[30] = 4;
    Test.assertEqualMessage(Rain.tempRange(d, 0), "-2° 11°", "below zero: no dash next to the minus");
    Test.assertEqualMessage(Rain.tempRange(d, 24), "4°", "one value: no range");
    return true;
}

(:test)
function testRainPeaks(logger as Test.Logger) as Boolean {
    var d = rainData({0 => 60, 1 => 30, 12 => 32, 13 => 9, 19 => 40, 20 => 95, 21 => 95, 23 => 2, 24 => 7});
    var p = Rain.peaks(d.mm, 0, 24);
    Test.assertEqualMessage(p.size(), 4, "four runs");
    Test.assertMessage(p[0] == 0 && p[1] == 12 && p[2] == 20 && p[3] == 23, "first maximum of each");
    Test.assertEqualMessage(Rain.peaks(d.mm, 24, 48)[0], 24, "the second day on its own");
    Test.assertEqualMessage(Rain.peaks(rainData({}).mm, 0, 24).size(), 0, "dry");
    Test.assertEqualMessage(Rain.rainIn(d, 0, 24), 1, "rain");
    Test.assertEqualMessage(Rain.rainIn(d, 25, 48), 0, "dry");
    Test.assertEqualMessage(Rain.rainIn(new RainData(0, 0, true), 0, 24), -1, "unknown");
    return true;
}

(:test)
function testRainDayChange(logger as Test.Logger) as Boolean {
    var d = rainData({5 => 10, 30 => 44});
    d.temp[30] = 7;
    Test.assertMessage(Rain.onDay(d, RAIN_DAY0) == d, "same day");
    var n = Rain.onDay(d, RAIN_DAY0 + 86400) as RainData;
    Test.assertMessage(n.mm[6] == 44 && n.temp[6] == 7 && n.mm[5] == 0, "tomorrow is today");
    Test.assertMessage(n.mm[24] == Rain.NONE && n.temp[47] == Rain.NO_TEMP && n.day == RAIN_DAY0 + 86400, "no new tomorrow");
    Test.assertMessage(Rain.onDay(d, RAIN_DAY0 + 25 * 3600) != null, "summer time");
    Test.assertMessage(Rain.onDay(d, RAIN_DAY0 + 2 * 86400) == null, "two days: useless");
    Test.assertMessage(Rain.onDay(d, RAIN_DAY0 - 86400) == null, "clock set back");
    var r = Rain.restore(Rain.serialize(d), RAIN_DAY0) as RainData;
    Test.assertMessage(r.mm[30] == 44 && r.temp[30] == 7 && r.exact && r.at == d.at, "stored and read");
    Test.assertEqualMessage((Rain.restore(Rain.serialize(d), RAIN_DAY0 + 86400) as RainData).mm[6], 44, "read the next day");
    Test.assertMessage(Rain.restore(null, 0) == null && Rain.restore({"d" => 1}, 0) == null, "garbage");
    Test.assertMessage(Rain.hasToday(d) && !Rain.hasToday(null) && !Rain.hasToday(new RainData(0, 0, true)), "today known");
    return true;
}

(:test)
function testRainLayout(logger as Test.Logger) as Boolean {
    // TODAY | TOMORROW | BACK | status row, top to bottom
    var cap = 17;   // l23 cap height
    var top = RainLayout.TODAY_BASE - RainLayout.CHART_H - RainLayout.PEAK_BOX;
    Test.assertMessage(top >= RainLayout.TODAY_LABEL + 6, "the highest number clears TODAY");
    Test.assertMessage(RainLayout.TODAY_BASE + RainLayout.HOUR_DY < RainLayout.TOMORROW_LABEL - cap, "hours clear TOMORROW");
    Test.assertEqualMessage(RainLayout.TOMORROW_BASE - RainLayout.TOMORROW_LABEL, RainLayout.TODAY_BASE - RainLayout.TODAY_LABEL, "same shape");
    var back = RouteLayout.surfBack();
    Test.assertMessage(RainLayout.TOMORROW_BASE + RainLayout.HOUR_DY < back[1], "hours clear BACK");
    Test.assertMessage(back[1] + back[3] + 12 < RainLayout.TAP_TOP, "BACK and the status row are separate tap zones");
    Test.assertEqualMessage(RainLayout.X0 + 24 * RainLayout.STEP, 456, "24 h fill the width");
    // peak numbers: the highest first, four at most, apart, inside the chart
    var x = RainLayout.peakXs([0, 2, 6, 10, 14, 18, 23], [10, 30, 20, 25, 28, 15, 5], [34, 34, 34, 34, 34, 34, 34]);
    Test.assertMessage(x[0] < 0, "too close to a higher one");
    Test.assertMessage(x[1] >= 0 && x[3] >= 0 && x[4] >= 0 && x[2] >= 0, "the four highest that have room");
    Test.assertMessage(x[5] < 0 && x[6] < 0, "no more than four");
    var e = RainLayout.peakXs([0, 23], [10, 20], [34, 34]);
    Test.assertMessage(e[0] - 17 == 24 && e[1] + 17 == 456, "inside the chart");
    Test.assertMessage(RainLayout.statusHit(240, 728) && !RainLayout.statusHit(240, 727)
                       && RainLayout.statusHit(120, 799) && !RainLayout.statusHit(119, 760), "tap zone: the weather, not the clock");
    return true;
}

// 48 km on 480 px, the rider at 12 km (x 120), 10 km/h: an hour is 100 px.
(:test)
function testRainAhead(logger as Test.Logger) as Boolean {
    var v = 10.0 / 3.6;
    var d = rainData({15 => 10, 16 => 90, 17 => 90, 19 => 40});
    var s = Rain.ahead(d, 12000, 48000, v, 14.5, 480);
    Test.assertEqualMessage(s.size(), 2, "one stretch per level, the dry and the far hours out");
    Test.assertMessage((s[0][0] - 170).abs() <= 1 && (s[0][1] - 270).abs() <= 1 && s[0][2] == Rain.LIGHT, "light");
    Test.assertMessage(s[1][0] == s[0][1] && (s[1][1] - 470).abs() <= 1 && s[1][2] == Rain.HEAVY, "two heavy hours in one");
    Test.assertEqualMessage(Rain.aheadText(d, s, 14.5), "~30 min to rain", "the time to it");
    var fast = Rain.ahead(d, 12000, 48000, 2 * v, 14.5, 480);
    Test.assertMessage(fast[0][0] > s[0][0], "faster: the rain is met further on");
    var slow = Rain.ahead(d, 12000, 48000, v / 2, 14.5, 480);
    Test.assertMessage(slow[0][0] < s[0][0] && slow.size() == 3, "slower: closer, the third stretch comes in");
    Test.assertEqualMessage(Rain.ahead(d, 12000, 48000, null, 14.5, 480)[0][0], 210, "5 m/s while unknown");
    Test.assertEqualMessage(Rain.ahead(rainData({}), 12000, 48000, v, 14.5, 480).size(), 0, "dry: nothing");
    Test.assertEqualMessage(Rain.ahead(null, 12000, 48000, v, 14.5, 480).size(), 0, "no data");
    var wetNow = Rain.ahead(d, 12000, 48000, v, 15.5, 480);
    Test.assertMessage(wetNow[0][0] == 120 && Rain.aheadText(d, wetNow, 15.5) == null, "raining: hatched from the rider, no text");
    Test.assertEqualMessage(Rain.aheadText(d, Rain.ahead(d, 12000, 48000, v, 14.95, 480), 14.95), "<5 min to rain", "almost there");
    return true;
}

(:test)
function testRainOneTodayRange(logger as Test.Logger) as Boolean {
    var d = new RainData(0, 0, true);
    d.temp[3] = 11;
    d.temp[14] = 13;
    d.temp[30] = 20;
    var r = Rain.today(d, 12, 11, 12);
    Test.assertMessage(r[0] == 11 && r[1] == 13, "the forecast of the rain screen, not Garmin's");
    r = Rain.today(d, 15, 11, 12);
    Test.assertEqualMessage(r[1], 15, "never contradicts the temperature now");
    r = Rain.today(null, 12, 8, 15);
    Test.assertMessage(r[0] == 8 && r[1] == 15, "no forecast: Garmin's day");
    r = Rain.today(new RainData(0, 0, false), 12, null, null);
    Test.assertMessage(r[0] == null && r[1] == null, "nothing known");
    return true;
}
