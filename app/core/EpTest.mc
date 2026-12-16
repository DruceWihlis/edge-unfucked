import Toybox.Lang;
import Toybox.Test;

// Unit tests (stripped from normal builds). Run: make test-mc (see README). Sun references come from independent
// implementations (PyEphem 4.2.1 and Astral 3.2), not from SunTimes: Girona (41.98 N, 2.82 E), 6 Dec 2026 (UTC+1):
// civil dawn 7:30, sunrise 8:02, sunset 17:17, civil dusk 17:49; 21 Jun 2026 (UTC+2): sunrise 6:13, sunset 21:28.
function near(a as Float, b as Float, tol as Float) as Boolean {
    var d = a - b;
    return (d < 0.0 ? -d : d) <= tol;
}

(:test)
function testSunGirona(logger as Test.Logger) as Boolean {
    var s = new SunTimes();
    Test.assertMessage(s.compute(41.98, 2.82, 2026, 12, 6, 1.0), "valid");
    logger.debug("dawn " + Fmt.hm(s.dawn) + " rise " + Fmt.hm(s.rise) + " set " + Fmt.hm(s.set) + " dusk " + Fmt.hm(s.dusk));
    Test.assertMessage(near(s.rise, 8.0 + 2.0 / 60.0, 2.0 / 60.0), "sunrise " + Fmt.hm(s.rise));
    Test.assertMessage(near(s.set, 17.0 + 17.0 / 60.0, 2.0 / 60.0), "sunset " + Fmt.hm(s.set));
    Test.assertMessage(near(s.dusk, 17.0 + 49.0 / 60.0, 2.0 / 60.0), "dusk " + Fmt.hm(s.dusk));
    Test.assertMessage(near(s.dawn, 7.0 + 30.0 / 60.0, 2.0 / 60.0), "dawn " + Fmt.hm(s.dawn));
    return true;
}

(:test)
function testSunSummerAndPolar(logger as Test.Logger) as Boolean {
    var s = new SunTimes();
    // Girona, 21 Jun (CEST, UTC+2): sunrise 06:13, sunset 21:28 local.
    Test.assertMessage(s.compute(41.98, 2.82, 2026, 6, 21, 2.0), "june valid");
    Test.assertMessage(near(s.rise, 6.225, 0.05) && near(s.set, 21.46, 0.05), "june " + Fmt.hm(s.rise) + " " + Fmt.hm(s.set));
    // Tromso, midsummer: midnight sun -> no events.
    Test.assertMessage(!s.compute(69.65, 18.96, 2026, 6, 21, 2.0), "polar day invalid");
    return true;
}

(:test)
function testSunBeforeText(logger as Test.Logger) as Boolean {
    var s = new SunTimes();
    s.rise = 8.5;
    s.set = 17.5;
    Test.assertEqualMessage(s.beforeText(15.75), "1h 45m before sunset", "day");
    Test.assertEqualMessage(s.beforeText(8.5), "9h 0m before sunset", "at sunrise");
    Test.assertEqualMessage(s.beforeText(17.5), "15h 0m before sunrise", "at sunset");
    Test.assertEqualMessage(s.beforeText(18.0), "14h 30m before sunrise", "evening");
    Test.assertEqualMessage(s.beforeText(26.0), "6h 30m before sunrise", "after midnight (eta > 24)");
    Test.assertEqualMessage(s.beforeText(5.0), "3h 30m before sunrise", "before dawn");
    Test.assertEqualMessage(s.beforeText(34.0), "7h 30m before sunset", "next day");
    return true;
}

(:test)
function testSunNote(logger as Test.Logger) as Boolean {
    var s = new SunTimes();
    Test.assertEqualMessage(s.note(12.0), "", "no sun times");
    s.valid = true;
    s.dawn = 7.5;
    s.rise = 8.0 + 28.0 / 60.0;
    s.set = 17.0 + 18.0 / 60.0;
    s.dusk = 18.0 + 8.0 / 60.0;
    Test.assertEqualMessage(s.note(14.4), "17:18 sunset · 2h 54m of sun", "day");
    Test.assertEqualMessage(s.note(17.5), "18:08 last light", "dusk");
    Test.assertEqualMessage(s.note(22.0), "8:28 sunrise · in 10h 28m", "evening");
    Test.assertEqualMessage(s.note(0.4), "8:28 sunrise · in 8h 4m", "after midnight");
    Test.assertEqualMessage(s.note(22.43), "8:28 sunrise · in 10h 2m", "night");
    return true;
}

(:test)
function testNotes(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(Fmt.ridingNote(4480000, 5080000), "88% riding · 10m stopped · 1h 25m total", "riding");
    Test.assertEqualMessage(Fmt.ridingNote(0, 0), "--% riding · 0m stopped · 0m total", "start");
    Test.assertEqualMessage(Fmt.ridingNote(1000, 5000), "20% riding · 0m stopped · 0m total", "short");
    Test.assertEqualMessage(Fmt.ridingNote(45240000, 62460000), "72% riding · 4h 47m stopped · 17h 21m total", "longest");
    Test.assertEqualMessage(Fmt.finishNote(15.85), "~15:51 finish", "finish");
    Test.assertEqualMessage(Fmt.finishNote(26.5), "~2:30 finish", "after midnight");
    Test.assertEqualMessage(Fmt.finishNote(null), "-- finish", "unknown finish");
    Test.assertEqualMessage(Zones.hrNote(120, 168), "120 avg · 168 max", "heart note");
    Test.assertEqualMessage(Zones.hrNote(0, 0), "-- avg · -- max", "no heart data");
    return true;
}

(:test)
function testFmt(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(Fmt.hm(17.6166), "17:37", "hm");
    Test.assertEqualMessage(Fmt.hm(25.5), "1:30", "hm wraps");
    Test.assertEqualMessage(Fmt.hm(14.4), "14:24", "hm always 24 h");
    Test.assertMessage(near(Fmt.dayHour(15.5), 15.5, 0.001) && near(Fmt.dayHour(26.0), 2.0, 0.001)
                       && near(Fmt.dayHour(24.0), 0.0, 0.001), "dayHour wraps");
    Test.assertEqualMessage(Fmt.dur(1.3333), "1:20", "dur");
    Test.assertEqualMessage(Fmt.timer(0), "00:00", "timer 0");
    Test.assertEqualMessage(Fmt.timer(125000), "02:05", "timer mm:ss");
    Test.assertEqualMessage(Fmt.timer(82000), "01:22", "timer 01:22");
    Test.assertEqualMessage(Fmt.timer(5000), "00:05", "timer 00:05");
    Test.assertEqualMessage(Fmt.timer(43500000), "12:05:00", "timer 12:05 h");
    Test.assertEqualMessage(Fmt.timer(3599000), "59:59", "timer under 1h");
    Test.assertEqualMessage(Fmt.timer(3600000), "1:00:00", "timer 1h");
    Test.assertEqualMessage(Fmt.timer(4079000), "1:07:59", "timer h:mm");
    Test.assertEqualMessage(Fmt.durTxt(3.2833), "3h 17m", "durTxt");
    Test.assertEqualMessage(Fmt.durTxt(0.75), "45m", "durTxt <1h");
    Test.assertEqualMessage(Fmt.durTxt(0.0), "0m", "durTxt zero");
    return true;
}

(:test)
function testZones(logger as Test.Logger) as Boolean {
    var b = [95, 114, 133, 152, 171, 190] as Array<Number>;
    Test.assertEqualMessage(Zones.zoneOf(60, b), 0, "below Z1");
    Test.assertEqualMessage(Zones.zoneOf(114, b), 0, "Z1 upper bound inclusive");
    Test.assertEqualMessage(Zones.zoneOf(115, b), 1, "Z2");
    Test.assertEqualMessage(Zones.zoneOf(152, b), 2, "Z3 top");
    Test.assertEqualMessage(Zones.zoneOf(153, b), 3, "Z4");
    Test.assertEqualMessage(Zones.zoneOf(172, b), 4, "Z5");
    Test.assertEqualMessage(Zones.zoneOf(220, b), 4, "above max");
    Test.assertEqualMessage(Zones.maxHrFor(1986, 2026), 180, "max HR 220 - age");
    Test.assertEqualMessage(Zones.maxHrFor(null, 2026), 185, "max HR without birth year");
    Test.assertEqualMessage(Zones.maxHrFor(2025, 2026), 185, "max HR for an absurd age");
    var fb = Zones.fallbackBounds(185);
    Test.assertEqualMessage(fb[5], 185, "fallback max");
    return true;
}

(:test)
function testVerdict(logger as Test.Logger) as Boolean {
    var min = 60000;
    // total 100 min unless noted
    Test.assertEqualMessage(Zones.verdictKind([10, 10, 0, 0, 0] as Array<Number>, 0, 19 * min), Zones.V_NONE, "under 20 min");
    Test.assertEqualMessage(Zones.verdictKind([0, 0, 0, 0, 0] as Array<Number>, 0, 30 * min), Zones.V_NONE, "no hr data");
    Test.assertEqualMessage(Zones.verdictKind([90 * min, 10 * min, 0, 0, 0] as Array<Number>, 5, 30 * min), Zones.V_PUNCHY, "5 surges wins");
    Test.assertEqualMessage(Zones.verdictKind([90 * min, 10 * min, 0, 0, 0] as Array<Number>, 4, 30 * min), Zones.V_RECOVERY, "4 surges no");
    Test.assertEqualMessage(Zones.verdictKind([40 * min, 20 * min, 20 * min, 15 * min, 5 * min] as Array<Number>, 0, 30 * min), Zones.V_THRESHOLD, "Z4+Z5 20%");
    Test.assertEqualMessage(Zones.verdictKind([40 * min, 20 * min, 20 * min, 10 * min, 9 * min] as Array<Number>, 0, 30 * min), Zones.V_TEMPO, "Z3+ 39%");
    Test.assertEqualMessage(Zones.verdictKind([70 * min, 10 * min, 10 * min, 5 * min, 5 * min] as Array<Number>, 0, 30 * min), Zones.V_RECOVERY, "Z3+ only 20% is not tempo, Z1 70% is recovery");
    Test.assertEqualMessage(Zones.verdictKind([70 * min, 20 * min, 5 * min, 5 * min, 0] as Array<Number>, 0, 30 * min), Zones.V_RECOVERY, "Z1 70%");
    Test.assertEqualMessage(Zones.verdictKind([40 * min, 40 * min, 15 * min, 5 * min, 0] as Array<Number>, 0, 30 * min), Zones.V_ENDURANCE, "endurance");
    return true;
}

(:test)
function testModelHrAndSurges(logger as Test.Logger) as Boolean {
    var m = new RideModel();
    m.bounds = [95, 114, 133, 152, 171, 190] as Array<Number>;
    var t = 0;
    // 3 surges of 70 s in Z4, separated by 30 s in Z2; a 50 s effort does not count
    for (var k = 0; k < 4; k++) {
        var len = (k == 3) ? 50 : 70;
        for (var i = 0; i < len; i++) {
            t += 1000;
            m.update(t, t, t, 0, null, 160, 12.0);
        }
        for (var i = 0; i < 30; i++) {
            t += 1000;
            m.update(t, t, t, 0, null, 120, 12.0);
        }
    }
    Test.assertEqualMessage(m.surges, 3, "surges");
    Test.assertEqualMessage(m.hrMax, 160, "max");
    Test.assertMessage(m.zoneMs[3] == 259000, "Z4 time " + m.zoneMs[3] + " (the very first sample has no dt)");
    Test.assertMessage(m.zoneMs[1] == 120000, "Z2 time " + m.zoneMs[1]);
    var avg = m.hrAvg();
    Test.assertMessage(avg >= 146 && avg <= 148, "avg " + avg);
    Test.assertMessage(m.sparkN > 0 && m.sparkN <= 120, "spark filled " + m.sparkN);
    // paused timer: no accumulation
    var z = m.zoneMs[3];
    m.update(t, t + 60000, t, 0, null, 160, 12.0);
    Test.assertEqualMessage(m.zoneMs[3], z, "no time while the timer is stopped");
    return true;
}

(:test)
function testSparkCompaction(logger as Test.Logger) as Boolean {
    var m = new RideModel();
    m.bounds = [95, 114, 133, 152, 171, 190] as Array<Number>;
    var t = 0;
    for (var i = 0; i < 4000; i++) { // 4000 s: first 1200 s fill 120 points at 10 s, then halving
        t += 1000;
        m.update(t, t, t, 0, null, 100 + (i % 50), 12.0);
    }
    Test.assertMessage(m.sparkN > 0 && m.sparkN <= 120, "spark size " + m.sparkN);
    Test.assertMessage(m.sparkN > 60, "spark keeps >60 points " + m.sparkN);
    return true;
}

(:test)
function testFinishEta(logger as Test.Logger) as Boolean {
    var m = new RideModel();
    Test.assertMessage(m.finishEta() == null, "no data");
    // 20 km in 1 h elapsed (stops included) -> 20 km/h; 10 km to go -> +0.5 h
    m.update(3000000, 3600000, 20000.0, 0, 10000.0, null, 14.0);
    var e = m.finishEta();
    Test.assertMessage(e != null && near(e, 14.5, 0.01), "eta 14:30");
    // no route -> no ETA
    var m2 = new RideModel();
    m2.update(3000000, 3600000, 20000.0, 0, null, null, 14.0);
    Test.assertMessage(m2.finishEta() == null, "no course -> --");
    // not moving yet -> no ETA
    var m3 = new RideModel();
    m3.update(10000, 30000, 20.0, 0, 10000.0, null, 14.0);
    Test.assertMessage(m3.finishEta() == null, "no movement -> --");
    return true;
}

(:test)
function testOffRouteModel(logger as Test.Logger) as Boolean {
    var m = new RideModel();
    m.update(100000, 120000, 10000.0, 0, 5000.0, null, 12.0);
    Test.assertMessage(!m.approx, "on route");
    m.update(160000, 180000, 11000.0, 0, null, null, 12.0);
    Test.assertMessage(m.approx, "off route");
    Test.assertEqualMessage((m.remaining as Numeric).toNumber(), 4000, "estimate 5000 - 1000");
    m.update(200000, 220000, 11500.0, 0, 3500.0, null, 12.0);
    Test.assertMessage(!m.approx, "back on route");
    return true;
}

(:test)
function testZeroToGoAtStart(logger as Test.Logger) as Boolean {
    var m = new RideModel();
    m.update(1000, 1000, 0.0, 0, 0.0, null, 12.0);
    Test.assertMessage(!m.hasCourse && m.remaining == null, "0 m to go at the start = course not known yet");
    m.update(2000, 2000, 5.0, 0, 46000.0, null, 12.0);
    Test.assertMessage(m.hasCourse, "course known");
    m.update(3000, 3000, 46000.0, 0, 0.0, null, 12.0);
    Test.assertMessage(m.approx && m.remaining != 0.0, "0 m to go = off the course, not the finish");
    m.update(4000, 4000, 41000.0, 0, 5000.0, null, 12.0);
    m.update(5000, 5000, 41100.0, 0, 0.0, null, 12.0);
    Test.assertMessage(m.hasCourse && m.approx && m.remaining == 4900.0, "positive then 0: approximation, not 0");
    return true;
}

(:test)
function testRouteShape(logger as Test.Logger) as Boolean {
    var s = new RouteShape();
    // 5 samples 100 / 100 / 160 / 160 / 100 m (each 2 chars hi*64+lo of ele+200 = 300, 300, 360, 360, 300)
    // 300 = 4*64+44 -> "E" "s"; 360 = 5*64+40 -> "F" "o"
    Test.assertMessage(s.load("e1;5;EsEsFoFoEs", 4000), "load");
    Test.assertEqualMessage(s.count, 5, "count");
    Test.assertEqualMessage(s.ele[2], 160, "ele");
    Test.assertMessage(s.minEle == 100 && s.maxEle == 160, "extremes of the samples");
    Test.assertEqualMessage(s.xs[4], 480, "x end");
    Test.assertMessage(s.ys[2] < s.ys[0], "higher elevation has smaller y");
    Test.assertEqualMessage(s.cols.size(), 4, "colours per interval");
    Test.assertMessage(!s.load("e1;5;EsEsFoFo", 4000), "truncated rejected");
    Test.assertMessage(!s.load("none", 4000), "none rejected");
    return true;
}

(:test)
function testWxFreshAndHms(logger as Test.Logger) as Boolean {
    Test.assertMessage(Wx.fresh(1000, 1000 + 3 * 3600), "3 h old is fresh");
    Test.assertMessage(!Wx.fresh(1000, 1000 + 3 * 3600 + 1), "older than 3 h is stale");
    Test.assertMessage(!Wx.fresh(2000, 1000), "future timestamp is stale");
    Test.assertEqualMessage(Fmt.hmsOf(7, 5, 9), "07:05:09", "hmsOf");
    return true;
}

// A profile of `len` m with no ascent (200 m steps, all deltas 0 = "A").
function flatProfile(len as Number) as String {
    var s = "v1;" + len + ";200;";
    for (var i = 0; i < (len + 199) / 200; i++) {
        s += "A";
    }
    return s;
}

// Garmin navigates the rider to the course: dtd is the length of its temporary path, off stays truthful.
(:test)
function testDtdAwayFromCourse(logger as Test.Logger) as Boolean {
    // resume case: loop of 94449 m, rider ~400 m away, not started
    var m = new RideModel();
    m.loadRoute(flatProfile(94449), null, null, null);
    Test.assertEqualMessage(m.profile.length(), 94449, "profile length");
    m.offDist = 395.3;
    m.update(1000, 1000, 0.0, 0, 958.1, null, 12.0);
    Test.assertMessage(!m.hasCourse && !m.approx && m.remaining == null, "resume: not joined");
    Test.assertMessage(m.dtdRaw == 0, "resume: dtdRaw is 0, not " + m.dtdRaw);
    Test.assertMessage(m.dtdSeen != null && m.dtdSeen == 958.1, "the reported value is kept for the log");
    m.setRoutePos(0, true);
    Test.assertEqualMessage(m.routeFraction(), 0.0, "0% done");
    Test.assertMessage(m.remaining == 94449, "whole route ahead");
    // evening case: 2.6 km away, dtd looks like a position on the course
    var e = new RideModel();
    e.offDist = 2541.8;
    e.update(1000, 1000, 0.0, 0, 70130.0, null, 12.0);
    Test.assertMessage(!e.hasCourse && e.remaining == null, "evening: not joined");
    // a real join
    m.offDist = 20.0;
    m.update(2000, 2000, 10.0, 0, 94400.0, null, 12.0);
    Test.assertMessage(m.hasCourse && !m.approx, "joined");
    Test.assertMessage(m.remaining == 94400.0, "remaining " + m.remaining);
    return true;
}

(:test)
function testDtdDetourAfterJoin(logger as Test.Logger) as Boolean {
    var m = new RideModel();
    m.offDist = 5.0;
    m.update(1000, 1000, 40000.0, 0, 50000.0, null, 12.0);
    Test.assertMessage(m.hasCourse && !m.approx, "on course");
    m.offDist = 400.0;
    m.update(2000, 2000, 40500.0, 0, 700.0, null, 12.0);
    Test.assertMessage(m.approx && m.lastDtd() == 50000.0, "detour: frozen, estimate " + m.lastDtd());
    Test.assertMessage(m.remaining == 49500.0, "estimate " + m.remaining);
    m.offDist = 10.0;
    m.update(3000, 3000, 41000.0, 0, 49000.0, null, 12.0);
    Test.assertMessage(!m.approx && m.remaining == 49000.0, "back on the course: exact");
    return true;
}

(:test)
function testDtdTrustedHysteresis(logger as Test.Logger) as Boolean {
    var m = new RideModel();
    Test.assertMessage(m.dtdTrusted(1000.0, 80.0, true), "joined: 80 m is still on it");
    Test.assertMessage(!m.dtdTrusted(1000.0, 120.0, true), "joined: 120 m is away");
    Test.assertMessage(!m.dtdTrusted(1000.0, 80.0, false), "not joined: 80 m is not on it");
    Test.assertMessage(m.dtdTrusted(1000.0, 40.0, false), "not joined: 40 m is");
    Test.assertMessage(m.dtdTrusted(1000.0, null, false), "no off distance: trusted");
    Test.assertMessage(!m.dtdTrusted(0.0, 0.0, true) && !m.dtdTrusted(null, 0.0, true), "0 / null: nothing to trust");
    return true;
}

(:test)
function testUnjoin(logger as Test.Logger) as Boolean {
    var m = new RideModel();
    m.update(1000, 1000, 100.0, 0, 5000.0, null, 12.0);
    m.update(2000, 2000, 600.0, 0, 0.0, null, 12.0);
    Test.assertMessage(m.hasCourse && m.approx, "joined, then away");
    m.unjoin();
    Test.assertMessage(!m.hasCourse && !m.approx && m.remaining == null, "forgotten");
    Test.assertMessage(m.lastDtd() == 0, "last dtd 0");
    m.update(3000, 3000, 700.0, 0, 0.0, null, 12.0);
    Test.assertMessage(!m.hasCourse && m.remaining == null, "stays out until a new dtd");
    return true;
}
