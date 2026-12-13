import Toybox.Lang;
import Toybox.System;

// Time / number formatting shared by all screens. Hours are Floats (local hours of the day or durations).
module Fmt {
    // Whole minutes from hours, rounded; never negative.
    function minutes(hours as Numeric) as Number {
        var m = (hours * 60.0 + 0.5).toNumber();
        return (m < 0) ? 0 : m;
    }

    // Hour of the day 0..24 from local hours that may run past midnight (26.0 -> 2.0).
    function dayHour(hours as Float) as Float {
        var h = hours;
        while (h >= 24.0) {
            h -= 24.0;
        }
        return h;
    }

    // "H:MM" clock time of day (wraps at 24 h).
    function hm(hours as Numeric) as String {
        var m = minutes(hours + 24.0) % 1440; // +24: tolerate small negative values
        return (m / 60).format("%d") + ":" + (m % 60).format("%02d");
    }

    // "HH:MM:SS" for log lines.
    function hmsOf(h as Number, m as Number, s as Number) as String {
        return h.format("%02d") + ":" + m.format("%02d") + ":" + s.format("%02d");
    }

    function hms() as String {
        var c = System.getClockTime();
        return hmsOf(c.hour, c.min, c.sec);
    }

    // Time of day for the clock: "22:41" (24 h) or "10:41" (device set to 12 h).
    function clock(hours as Numeric) as String {
        var m = minutes(hours + 24.0) % 1440;
        var h = m / 60;
        if (!System.getDeviceSettings().is24Hour) {
            h = (h % 12 == 0) ? 12 : h % 12;
        }
        return h.format("%d") + ":" + (m % 60).format("%02d");
    }

    // "H:MM" duration.
    function dur(hours as Numeric) as String {
        var m = minutes(hours);
        return (m / 60).format("%d") + ":" + (m % 60).format("%02d");
    }

    // Ride timer, always with seconds: "02:05", from an hour on "1:07:59".
    function timer(ms as Number) as String {
        var s = (ms < 0) ? 0 : ms / 1000;
        if (s < 3600) {
            return (s / 60).format("%02d") + ":" + (s % 60).format("%02d");
        }
        return (s / 3600).format("%d") + ":" + (s / 60 % 60).format("%02d") + ":" + (s % 60).format("%02d");
    }

    // "3h 17m" / "47m" / "0m" from whole minutes.
    function durTxtMin(m as Number) as String {
        var h = m / 60;
        return ((h > 0) ? h.format("%d") + "h " : "") + (m % 60).format("%d") + "m";
    }

    function durTxt(hours as Numeric) as String {
        return durTxtMin(minutes(hours));
    }

    // Note under the riding bar: "89% riding · 9m stopped · 1h 24m total" ("--%" before any time has passed).
    function ridingNote(timerMs as Number, elapsedMs as Number) as String {
        var share = "--%";
        if (elapsedMs > 0) {
            var p = (timerMs * 100.0 / elapsedMs + 0.5).toNumber();
            share = ((p > 100) ? 100 : p).format("%d") + "%";
        }
        return share + " riding · " + durTxt((elapsedMs - timerMs) / 3600000.0) + " stopped · "
            + durTxt(elapsedMs / 3600000.0) + " total";
    }

    // "~15:51 finish" ("-- finish" while unknown); hours may run past midnight.
    function finishNote(eta as Float or Null) as String {
        return ((eta != null) ? "~" + hm(eta) : "--") + " finish";
    }

    function km1(meters as Numeric) as String {
        return (meters / 1000.0).format("%.1f");
    }
}
