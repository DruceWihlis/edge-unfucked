import Toybox.Lang;
import Toybox.Test;

// Unit tests of Battery (stripped from normal builds). Times are epoch seconds, one sample per minute.

// Feed `minutes` samples (one per minute, from t0) falling or rising by `perHour` %/h from `start`; returns the last result.
(:testOnly)
function feed(b as Battery, t0 as Number, minutes as Number, start as Float, perHour as Float, plugged as Boolean,
              hoursLeft as Float or Null) as Void {
    for (var i = 0; i <= minutes; i++) {
        b.update(t0 + i * 60, start + perHour * i / 60.0, plugged, hoursLeft);
    }
}

(:test)
function testBatteryMeasuring(logger as Test.Logger) as Boolean {
    var b = new Battery();
    b.update(1000, 71.0, false, 1.45);
    Test.assertEqualMessage(b.state, Battery.MEASURING, "first sample");
    Test.assertEqualMessage(b.measureMin, 20, "20 min to go");
    Test.assertEqualMessage(b.forecastText(), "~20 min to forecast", "right text");
    Test.assertEqualMessage(b.label("BATTERY"), "BATTERY 71%", "level now");
    feed(b, 1000, 6, 71.0, -10.0, false, 1.45);   // 6 min: 14 min to go -> rounded up to 15
    Test.assertEqualMessage(b.measureMin, 15, "rounded up to 5");
    feed(b, 1000, 18, 71.0, -10.0, false, 1.45);  // 18 min: 2 min to go -> at least 5
    Test.assertEqualMessage(b.measureMin, 5, "at least 5");
    return true;
}

(:test)
function testBatteryDrainThresholds(logger as Test.Logger) as Boolean {
    var b = new Battery();
    feed(b, 0, 19, 80.0, -20.0, false, 1.0);   // 19 min, 6.3 % down: span too short
    Test.assertEqualMessage(b.state, Battery.MEASURING, "19 min is not enough");
    b.update(20 * 60, 80.0 - 20.0 * 20 / 60.0, false, 1.0);
    Test.assertEqualMessage(b.state, Battery.OK, "20 min is enough");
    Test.assertMessage(b.rate != null && near(b.rate as Float, 20.0, 0.1), "rate 20 %/h");
    var c = new Battery();
    feed(c, 0, 30, 80.0, -3.0, false, 1.0);   // 30 min but only 1.5 % down
    Test.assertEqualMessage(c.state, Battery.MEASURING, "under 2 % is not enough");
    feed(c, 0, 40, 80.0, -3.3, false, 1.0);   // 40 min, 2.2 % down
    Test.assertEqualMessage(c.state, Battery.OK, "2 % is enough");
    return true;
}

(:test)
function testBatteryForecastStates(logger as Test.Logger) as Boolean {
    var b = new Battery();
    feed(b, 0, 30, 71.0, -25.0, false, 1.5);   // 71 - 12.5 = 58.5 now; 25 %/h * 1.5 h = 37.5 -> 21 % at the finish
    Test.assertEqualMessage(b.state, Battery.OK, "21 % at the finish");
    Test.assertEqualMessage(b.forecastText(), "~21% at finish", "forecast");
    Test.assertEqualMessage(b.label("BATTERY"), "BATTERY 59%", "label with the charge now");
    b.update(30 * 60 + 60, 58.1, false, 1.6);   // 1.6 h -> 58.1 - 40 = 18 %
    Test.assertEqualMessage(b.state, Battery.TIGHT, "under 20 %");
    Test.assertEqualMessage(b.forecastText(), "~18% at finish", "tight text");
    b.update(30 * 60 + 120, 57.7, false, 2.0);   // 57.7 - 50: still not empty
    Test.assertEqualMessage(b.state, Battery.TIGHT, "forecast >= 0");
    b.update(30 * 60 + 180, 57.3, false, 2.4);   // 57.3 - 60 < 0
    Test.assertEqualMessage(b.state, Battery.EMPTY, "dies before the finish");
    Test.assertEqualMessage(b.label("BATTERY"), "BATTERY 57%", "label");
    Test.assertEqualMessage(b.forecastText(), "~2h 18m left", "time left");
    var e = b.hoursToEmpty;
    Test.assertMessage(e != null && near(e, 57.3 / 25.0, 0.1), "hours to empty");
    var s = new Battery();
    feed(s, 0, 30, 38.0, -40.7, false, 2.0);   // 17.7 % now, 40.7 %/h: 26 min left
    Test.assertEqualMessage(s.state, Battery.EMPTY, "empty");
    Test.assertEqualMessage(s.forecastText(), "~26 min left", "minutes left");
    var l = new Battery();
    feed(l, 0, 30, 50.0, -20.0, false, 5.0);   // 40 % now, 20 %/h: 2 h
    Test.assertEqualMessage(l.forecastText(), "~2h left", "whole hours left");
    var h = new Battery();
    feed(h, 0, 30, 50.0, -25.0, false, 5.0);   // 37.5 % now, 25 %/h: 1.5 h
    Test.assertEqualMessage(h.forecastText(), "~1h 30m left", "hours and minutes left");
    return true;
}

(:test)
function testBatteryForecastClamped(logger as Test.Logger) as Boolean {
    var b = new Battery();
    feed(b, 0, 30, 71.0, -25.0, false, 0.0);   // at the finish already
    var f = b.forecast;
    Test.assertMessage(f != null && near(f, b.pct, 0.01), "forecast is the level now");
    b.update(1900, b.pct, false, -0.2);        // finish passed
    f = b.forecast;
    Test.assertMessage(f != null && f <= b.pct + 0.001, "never above the level now");
    return true;
}

(:test)
function testBatteryNoRoute(logger as Test.Logger) as Boolean {
    var b = new Battery();
    feed(b, 0, 30, 71.0, -25.0, false, null);
    Test.assertEqualMessage(b.state, Battery.NOROUTE, "no finish");
    Test.assertEqualMessage(b.forecastText(), "", "nothing on the right without a route");
    Test.assertEqualMessage(b.label("BATTERY"), "BATTERY 59%", "level now");
    return true;
}

(:test)
function testBatteryCharging(logger as Test.Logger) as Boolean {
    var b = new Battery();
    b.update(0, 50.0, true, null);
    Test.assertEqualMessage(b.state, Battery.CHARGING, "charging");
    Test.assertEqualMessage(b.forecastText(), "charging…", "rate unknown");
    Test.assertEqualMessage(b.label("BATTERY"), "BATTERY 50%", "label while charging");
    feed(b, 0, 4, 50.0, 60.0, true, null);   // 4 min, 4 % up: span too short
    Test.assertEqualMessage(b.forecastText(), "charging…", "4 min is not enough");
    feed(b, 0, 5, 50.0, 60.0, true, null);   // 5 min, 5 % up
    Test.assertMessage(b.rate != null && near(b.rate as Float, 60.0, 0.5), "rate 60 %/h");
    // 55 %: 25 % at 60 %/h + 20 % at 30 %/h = 25 + 40 min = 65 min
    Test.assertEqualMessage(b.minToFull as Number, 65, "taper counts half");
    Test.assertEqualMessage(b.forecastText(), "~1h 5m to full", "text");
    Test.assertEqualMessage(b.label("BATTERY"), "BATTERY 55%", "level now");
    var c = new Battery();
    feed(c, 0, 10, 80.0, 60.0, true, null);   // 90 % now, 10 % left at 30 %/h = 20 min
    Test.assertEqualMessage(c.minToFull as Number, 20, "above 80 % at half rate");
    Test.assertEqualMessage(c.forecastText(), "~20 min to full", "minutes");
    Test.assertEqualMessage(Battery.hoursToFull(88.0, 144.0) > 0.16, true, "88 % at 144 %/h");
    var d = new Battery();
    d.update(0, 99.5, true, null);
    Test.assertMessage(d.full, "99.5 % is full");
    Test.assertEqualMessage(d.forecastText(), "full", "full text");
    var f = new Battery();
    feed(f, 0, 6, 94.0, 60.0, true, null);   // rate ready, reaches 100 %
    Test.assertMessage(f.full, "100 % while charging");
    Test.assertEqualMessage(f.forecastText(), "full", "full text");
    Test.assertEqualMessage(Battery.durText(120), "2h", "whole hours");
    Test.assertEqualMessage(Battery.durText(70), "1h 10m", "hours and minutes");
    Test.assertEqualMessage(Battery.durText(56), "56 min", "minutes");
    return true;
}

(:test)
function testBatteryReset(logger as Test.Logger) as Boolean {
    var b = new Battery();
    feed(b, 0, 30, 71.0, -25.0, false, 1.0);
    Test.assertEqualMessage(b.state, Battery.OK, "known");
    b.update(1900, 70.0, true, 1.0);
    Test.assertEqualMessage(b.samples(), 1, "plugged in: window reset");
    Test.assertEqualMessage(b.state, Battery.CHARGING, "charging");
    feed(b, 2000, 6, 70.0, 60.0, true, 1.0);
    Test.assertMessage(b.rate != null, "charging rate known");
    b.update(2000 + 7 * 60, 76.0, false, 1.0);
    Test.assertEqualMessage(b.samples(), 1, "unplugged: window reset");
    Test.assertEqualMessage(b.state, Battery.MEASURING, "measuring again");
    var c = new Battery();
    feed(c, 0, 25, 80.0, -20.0, false, 1.0);
    c.update(25 * 60 + 60, c.pct + 1.0, false, 1.0);   // exactly 1 % up: noise, no reset
    Test.assertMessage(c.samples() > 2, "1 % rise is kept");
    c.update(25 * 60 + 120, c.pct + 1.5, false, 1.0);  // more than 1 % up: reset
    Test.assertEqualMessage(c.samples(), 1, "rise of more than 1 %: window reset");
    return true;
}

(:test)
function testBatteryWindow(logger as Test.Logger) as Boolean {
    var b = new Battery();
    var n = 0;
    for (var i = 0; i < 200; i++) {
        if (b.update(i * 30, 90.0 - i * 0.05, false, 1.0)) {
            n++;
        }
    }
    Test.assertEqualMessage(n, 100, "one sample per 60 s");
    Test.assertMessage(b.samples() <= 61, "at most 61 samples: " + b.samples());
    Test.assertEqualMessage(b.samples(), 61, "an hour of samples");
    return true;
}

(:test)
function testBatteryRestore(logger as Test.Logger) as Boolean {
    var a = new Battery();
    feed(a, 1000, 25, 80.0, -20.0, false, 1.0);
    var d = a.serialize();
    var end = 1000 + 25 * 60;
    var b = new Battery();
    Test.assertMessage(b.restore(d, end + 299, false), "5 min old: restored");
    b.update(end + 300, a.pct - 1.5, false, 1.0);
    Test.assertEqualMessage(b.state, Battery.OK, "rate known at once");
    var c = new Battery();
    Test.assertMessage(!c.restore(d, end + 600, false), "10 min old: dropped");
    Test.assertMessage(!c.restore(d, end + 60, true), "charging flag differs: dropped");
    Test.assertMessage(!c.restore(null, end, false), "nothing stored");
    Test.assertMessage(!c.restore({"c" => false, "t" => [1, 2], "p" => [50.0]}, 100, false), "sizes differ");
    Test.assertMessage(!c.restore({"c" => false, "t" => ["x"], "p" => [50.0]}, 100, false), "bad types");
    Test.assertMessage(!c.restore(d, end - 600, false), "stored in the future: dropped");
    Test.assertEqualMessage(c.samples(), 0, "nothing taken over");
    return true;
}

// Before the first reading there is no level (the view shows "--", never 0 %); the first one, without a finish estimate yet,
// is already the real level.
(:test)
function batteryBeforeTheFirstSample(logger as Test.Logger) as Boolean {
    var b = new Battery();
    Test.assertEqualMessage(b.samples(), 0, "no level yet");
    Test.assertEqualMessage(b.forecastText(), "", "no forecast text");
    Test.assertMessage(b.hoursToEmpty == null && b.forecast == null, "no tick, no hatch");
    b.update(1000, 71.0, false, null);
    Test.assertMessage(b.samples() == 1 && b.label("BATTERY").equals("BATTERY 71%") && b.forecastText().equals(""), "real level");
    return true;
}

// A hole of 10 min or more in the readings (phone out of reach) starts a new window: no forecast across it.
(:test)
function batteryNoForecastAcrossGap(logger as Test.Logger) as Boolean {
    var b = new Battery();
    for (var i = 0; i <= 30; i++) {
        b.update(1000 + i * 60, 80.0 - i * 0.3, false, 2.0);
    }
    Test.assertMessage(b.forecast != null, "30 min of history: forecast");
    var last = 1000 + 1800;
    b.update(last + 599, 70.0, false, 2.0);
    Test.assertMessage(b.forecast != null && b.samples() > 1, "a shorter hole changes nothing");
    b.update(last + 599 + 600, 60.0, false, 2.0);
    Test.assertMessage(b.samples() == 1 && b.state == Battery.MEASURING && b.forecast == null && b.hoursToEmpty == null,
                       "10 min hole: measuring again");
    return true;
}
