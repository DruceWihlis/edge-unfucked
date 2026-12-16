import Toybox.Lang;
import Toybox.Time;
import Toybox.UserProfile;

// Heart-rate zones and the "ride type so far" verdict.
module Zones {
    const COLORS = [0x9aa8b8, 0x33ccff, 0x22e06a, 0xff8f1f, 0xff3b30] as Array<Number>;
    const NAMES = ["RECOVERY", "ENDURANCE", "TEMPO", "THRESHOLD", "MAX"] as Array<String>;

    // Verdict kinds
    const V_NONE = 0;
    const V_PUNCHY = 1;
    const V_THRESHOLD = 2;
    const V_TEMPO = 3;
    const V_RECOVERY = 4;
    const V_ENDURANCE = 5;

    const MIN_RIDE_MS = 1200000;  // 20 min of riding before a verdict is shown
    const SURGE_MS = 60000;       // HR in Z4+ for this long = one hard surge
    const SURGES_FOR_PUNCHY = 5;

    // [z1Min, z1Max, z2Max, z3Max, z4Max, z5Max] from the Garmin user profile (cycling zones).
    function loadBounds() as Array<Number> {
        var b = null;
        try {
            b = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_BIKING);
        } catch (e) {
            b = null;
        }
        if (b == null || b.size() < 6 || b[5] <= b[0]) {
            return fallbackBounds(maxHrFor(birthYear(), Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT).year));
        }
        return b;
    }

    function birthYear() as Number or Null {
        try {
            return UserProfile.getProfile().birthYear;
        } catch (e) {
            return null;
        }
    }

    // Max HR when the profile has no zones: 220 minus age, or 185 when the birth year is unknown or absurd.
    function maxHrFor(birthYear as Number or Null, year as Number) as Number {
        if (birthYear == null) {
            return 185;
        }
        var age = year - birthYear;
        return (age >= 10 && age <= 100) ? 220 - age : 185;
    }

    // Used only if the profile has no zones: 50/60/70/80/90/100 % of max HR.
    function fallbackBounds(maxHr as Number) as Array<Number> {
        return [maxHr / 2, maxHr * 6 / 10, maxHr * 7 / 10, maxHr * 8 / 10, maxHr * 9 / 10, maxHr] as Array<Number>;
    }

    // Zone index 0..4 (Z1..Z5). Upper bounds are inclusive, anything above z4Max is Z5.
    function zoneOf(hr as Number, b as Array<Number>) as Number {
        if (hr <= b[1]) {
            return 0;
        } else if (hr <= b[2]) {
            return 1;
        } else if (hr <= b[3]) {
            return 2;
        } else if (hr <= b[4]) {
            return 3;
        }
        return 4;
    }

    // Ride type from zone times (ms per zone Z1..Z5), hard-surge count and riding time. Checked top-down.
    function verdictKind(zoneMs as Array<Number>, surges as Number, ridingMs as Number) as Number {
        var total = zoneMs[0] + zoneMs[1] + zoneMs[2] + zoneMs[3] + zoneMs[4];
        if (ridingMs < MIN_RIDE_MS || total <= 0) {
            return V_NONE;
        }
        if (surges >= SURGES_FOR_PUNCHY) {
            return V_PUNCHY;
        }
        if ((zoneMs[3] + zoneMs[4]) * 100 >= total * 20) {
            return V_THRESHOLD;
        }
        if ((zoneMs[2] + zoneMs[3] + zoneMs[4]) * 100 >= total * 30) {
            return V_TEMPO;
        }
        if (zoneMs[0] * 100 >= total * 70) {
            return V_RECOVERY;
        }
        return V_ENDURANCE;
    }

    // "120 avg · 168 max" (0 = no data yet).
    function hrNote(avg as Number, max as Number) as String {
        return ((avg > 0) ? avg.format("%d") : "--") + " avg · " + ((max > 0) ? max.format("%d") : "--") + " max";
    }

    function verdictName(kind as Number) as String {
        switch (kind) {
            case V_PUNCHY: return "Punchy ride";
            case V_THRESHOLD: return "Threshold ride";
            case V_TEMPO: return "Tempo ride";
            case V_RECOVERY: return "Recovery ride";
            case V_ENDURANCE: return "Endurance ride";
        }
        return "—";
    }

    function verdictWhy(kind as Number, surges as Number) as String {
        switch (kind) {
            case V_PUNCHY: return surges.format("%d") + " hard surges";
            case V_THRESHOLD: return "long hard efforts";
            case V_TEMPO: return "steady, comfortably hard";
            case V_RECOVERY: return "very easy spinning";
            case V_ENDURANCE: return "easy aerobic riding";
        }
        return "";   // no verdict yet: the "—" above says it all
    }
}
