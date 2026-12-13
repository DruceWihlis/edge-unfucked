import Toybox.Lang;
import Toybox.Math;

// Sunrise / sunset / civil twilight from position and date (NOAA / "sunrise equation" approximation, ~1 min accuracy).
// Float maths only: the Julian day is split into an integer day number n (days since J2000) and a small fraction,
// because 32-bit Floats cannot hold JD + minutes.
// All results are local hours of the day (0..24), -1.0 = no such event (polar day/night).
class SunTimes {
    const ZENITH_SUN = 90.833;
    const ZENITH_CIVIL = 96.0;

    var valid as Boolean = false;
    var dawn as Float = -1.0;  // civil dawn (sun 6 deg below horizon)
    var rise as Float = -1.0;
    var set as Float = -1.0;
    var dusk as Float = -1.0;  // civil dusk

    // True if all four events exist.
    function compute(lat as Float, lon as Float, year as Number, month as Number, day as Number, tzHours as Float) as Boolean {
        var n = dayNumber(year, month, day);
        dawn = event(lat, lon, n, ZENITH_CIVIL, true, tzHours);
        rise = event(lat, lon, n, ZENITH_SUN, true, tzHours);
        set = event(lat, lon, n, ZENITH_SUN, false, tzHours);
        dusk = event(lat, lon, n, ZENITH_CIVIL, false, tzHours);
        valid = dawn >= 0.0 && rise >= 0.0 && set >= 0.0 && dusk >= 0.0;
        return valid;
    }

    // Time from t (local hours, may exceed 24) to the next sunset / sunrise: "1h 46m before sunset" while the sun is up,
    // "14h 24m before sunrise" otherwise (evening and night). Only when valid.
    function beforeText(t as Float) as String {
        var h = wrap(t, 24.0);
        if (h >= rise && h < set) {
            return Fmt.durTxt(set - h) + " before sunset";
        }
        return Fmt.durTxt(rise - h + ((h >= set) ? 24.0 : 0.0)) + " before sunrise";
    }

    // Grey line of the daylight strip: "17:18 sunset · 2h 54m of sun" by day, "18:08 last light" after sunset, at night /
    // before sunrise the next sunrise "8:28 sunrise · in 10h 2m" (after dusk it is tomorrow's). "" unless valid.
    function note(now as Float) as String {
        if (!valid) {
            return "";
        }
        if (now < rise || now > dusk) {
            return Fmt.hm(rise) + " sunrise · in " + Fmt.durTxt(rise - now + ((now > dusk) ? 24.0 : 0.0));
        }
        return (now < set) ? Fmt.hm(set) + " sunset · " + Fmt.durTxt(set - now) + " of sun" : Fmt.hm(dusk) + " last light";
    }

    // Days since J2000.0 (noon-based Julian day number of the calendar date minus 2451545).
    function dayNumber(y as Number, m as Number, d as Number) as Number {
        var a = (14 - m) / 12;
        var y2 = y + 4800 - a;
        var m2 = m + 12 * a - 3;
        var jdn = d + (153 * m2 + 2) / 5 + 365 * y2 + y2 / 4 - y2 / 100 + y2 / 400 - 32045;
        return jdn - 2451545;
    }

    private function wrap(x as Float, period as Float) as Float {
        return x - period * Math.floor(x / period).toFloat();
    }

    private function sin(x as Float) as Float {
        return Math.sin(x).toFloat();
    }

    private function cos(x as Float) as Float {
        return Math.cos(x).toFloat();
    }

    private function rad(deg as Float) as Float {
        return Math.toRadians(deg).toFloat();
    }

    function event(lat as Float, lon as Float, n as Number, zenith as Float, rising as Boolean, tzHours as Float) as Float {
        var f = -lon / 360.0;                       // fraction of a day (east longitudes are earlier)
        var jstar = n.toFloat() + f;
        var mDeg = wrap(357.5291 + 0.98560028 * jstar, 360.0);
        var mRad = rad(mDeg);
        var c = 1.9148 * sin(mRad) + 0.02 * sin(2.0 * mRad) + 0.0003 * sin(3.0 * mRad);
        var lambda = rad(wrap(mDeg + c + 180.0 + 102.9372, 360.0));
        var sinDec = sin(lambda) * 0.39777;         // sin(23.4397 deg)
        var cosDec = Math.sqrt(1.0 - sinDec * sinDec).toFloat();
        var latRad = rad(lat);
        var cosW = (cos(rad(zenith)) - sin(latRad) * sinDec) / (cos(latRad) * cosDec);
        if (cosW < -1.0 || cosW > 1.0) {
            return -1.0;
        }
        var w = Math.toDegrees(Math.acos(cosW)).toFloat() / 15.0; // hour angle in hours
        // Solar transit, UT hours: noon + longitude fraction + equation-of-time terms.
        var transit = 12.0 + 24.0 * (f + 0.0053 * sin(mRad) - 0.0069 * sin(2.0 * lambda));
        var t = (rising ? transit - w : transit + w) + tzHours;
        return wrap(t, 24.0);
    }
}
