import Toybox.Lang;
import Toybox.Test;
import Toybox.Weather;

const RAIN_DAY0 = 1800000000;

// A reply with hours 0..71 from RAIN_DAY0; precipitation and temperature as given per time index.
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
function testRainHeadline(logger as Test.Logger) as Boolean {
    var w = rainData({0 => 60, 1 => 30, 18 => 12, 19 => 40, 20 => 95, 21 => 50, 22 => 10});
    var h = Rain.headline(w, 15.37);
    Test.assertEqualMessage(h[0], "~3 h to rain", "ahead");
    Test.assertEqualMessage(h[1], "5 h long, heavy at 20:00", "heavy part");
    Test.assertEqualMessage(Rain.headline(w, 17.6)[0], "<1 h to rain", "under half an hour");
    Test.assertEqualMessage(Rain.headline(w, 17.4)[0], "~1 h to rain", "rounded");
    Test.assertEqualMessage(Rain.headline(w, 18.2)[0], "light rain now", "now light");
    Test.assertEqualMessage(Rain.headline(w, 19.0)[0], "rain now", "now");
    Test.assertEqualMessage(Rain.headline(w, 20.5)[0], "heavy rain now", "now heavy");
    Test.assertEqualMessage(Rain.headline(w, 20.5)[1], "3 h long, dry after 23:00", "end");
    var l = rainData({14 => 3, 15 => 4, 16 => 2});
    Test.assertEqualMessage(Rain.headline(l, 15.37)[1], "2 h long, dry after 17:00", "light");
    l.mm[17] = Rain.NONE;
    Test.assertEqualMessage(Rain.headline(l, 15.37)[1], "2 h long", "end not known");
    Test.assertEqualMessage(Rain.headline(rainData({18 => 5}), 12.0)[1], "1 h long", "no heavy part");
    Test.assertEqualMessage(Rain.headline(rainData({}), 15.37)[0], "12 h dry", "dry");
    Test.assertEqualMessage(Rain.headline(rainData({}), 15.37)[1], "", "no note");
    Test.assertEqualMessage(Rain.headline(rainData({27 => 9}), 15.37)[0], "12 h dry", "rain beyond 12 h");
    // across midnight
    var n = rainData({25 => 80, 26 => 5});
    Test.assertEqualMessage(Rain.headline(n, 23.0)[0], "~2 h to rain", "tomorrow");
    Test.assertEqualMessage(Rain.headline(n, 23.0)[1], "2 h long, heavy at 1:00", "tomorrow's hour");
    var m = rainData({23 => 5, 24 => 5});
    Test.assertEqualMessage(Rain.headline(m, 23.5)[1], "2 h long, dry after 1:00", "run over midnight");
    // unknown hours
    var u = new RainData(RAIN_DAY0, 0, false);
    Test.assertEqualMessage(Rain.headline(u, 14.4)[0], "no forecast", "nothing known");
    Test.assertEqualMessage(Rain.headline(null, 14.4)[0], "no forecast", "no data");
    for (var i = 15; i < 22; i++) {
        u.mm[i] = 0;
    }
    Test.assertEqualMessage(Rain.headline(u, 14.4)[0], "7 h dry", "as far as known, the current hour may be missing");
    u.mm[16] = 10;
    Test.assertEqualMessage(Rain.headline(u, 14.4)[0], "~2 h to rain", "rain ahead");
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
    // title 62, headline 122, note 154 | TODAY | TOMORROW | BACK | status row, top to bottom
    var peakTop = RainLayout.TODAY_BASE - RainLayout.CHART_H - RainLayout.PEAK_BOX;
    Test.assertMessage(peakTop >= RainLayout.TODAY_LABEL + 6, "the highest number clears TODAY");
    var cap = 17;   // l23 cap height
    Test.assertMessage(RainLayout.TODAY_BASE + RainLayout.TEMP_DY < RainLayout.TOMORROW_LABEL - cap, "temperatures clear TOMORROW");
    Test.assertMessage(RainLayout.TOMORROW_BASE - RainLayout.CHART_H - RainLayout.PEAK_BOX >= RainLayout.TOMORROW_LABEL + 6, "same below");
    Test.assertEqualMessage(RainLayout.TOMORROW_BASE - RainLayout.TOMORROW_LABEL, RainLayout.TODAY_BASE - RainLayout.TODAY_LABEL, "same shape");
    var back = RouteLayout.surfBack();
    Test.assertMessage(RainLayout.TOMORROW_BASE + RainLayout.TEMP_DY < back[1], "temperatures clear BACK");
    Test.assertMessage(back[1] + back[3] + 12 < RainLayout.TAP_TOP, "BACK and the status row are separate tap zones");
    Test.assertEqualMessage(RainLayout.X0 + 24 * RainLayout.STEP, 456, "24 h fill the width");
    Test.assertEqualMessage(RainLayout.CORNER_X + RainLayout.CORNER_W, 456, "corner ends at the safe edge");
    Test.assertEqualMessage(24 * RainLayout.CORNER_STEP, RainLayout.CORNER_W, "3 px per hour");
    // peak numbers stay inside and apart
    var w = 34;
    var a = RainLayout.peakX(0, w, 24);
    Test.assertEqualMessage(a - w / 2, 24, "left edge");
    var b = RainLayout.peakX(2, w, a + w / 2 + 2);
    Test.assertMessage(b - w / 2 >= a + w / 2, "pushed off its neighbour");
    Test.assertEqualMessage(RainLayout.peakX(23, w, 24) + w / 2, 456, "right edge");
    Test.assertEqualMessage(RainLayout.peakX(23, w, 440), -1, "no room");
    Test.assertMessage(RainLayout.sameRows(70, 60) && !RainLayout.sameRows(70, 30), "only numbers at one height collide");
    Test.assertMessage(RainLayout.statusHit(240, 728) && !RainLayout.statusHit(240, 727), "tap zone");
    return true;
}
