import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.Weather;

// Weather for the bottom status row: Garmin's phone-synced forecast (Toybox.Weather,
// @since 3.2.0). Current temperature, today's low / high, chance of rain (highest in the next 3 h) and a condition icon.
module Wx {
    const SUN = 0;
    const PARTLY = 1;
    const CLOUD = 2;
    const RAIN = 3;
    const SNOW = 4;
    const RAIN_AHEAD_S = 3 * 3600;
    const MAX_AGE_S = 3 * 3600;   // stored reading is trusted for 3 h

    // Refresh the model's weather; keeps the last values when the device has none right now. Returns where the wind
    // came from ("wind-cur" | "wind-hour" | "wind-none") for the log, null when there was no reading at all.
    function read(m as RideModel) as String or Null {
        var cc = null;
        try {
            cc = Weather.getCurrentConditions();
        } catch (e) {
            cc = null;
        }
        if (cc == null) {
            return null;
        }
        m.wTemp = rnd(cc.temperature);
        m.wLo = rnd(cc.lowTemperature);
        m.wHi = rnd(cc.highTemperature);
        m.wKind = kindOf(cc.condition);
        var rain = cc.precipitationChance;
        var hf = null;
        try {
            hf = Weather.getHourlyForecast();
        } catch (e) {
            hf = null;
        }
        if (hf != null) {
            var lim = Time.now().value() + RAIN_AHEAD_S;
            for (var i = 0; i < hf.size(); i++) {
                var t = hf[i].forecastTime;
                var p = hf[i].precipitationChance;
                if (t != null && p != null && t.value() <= lim && (rain == null || p > rain)) {
                    rain = p;
                }
            }
        }
        m.wRain = rain;
        var src = pickWind(cc, hf, m);
        try {
            Application.Storage.setValue("wx", {"t" => m.wTemp, "lo" => m.wLo, "hi" => m.wHi, "r" => m.wRain,
                                                "k" => m.wKind, "ws" => m.wWind, "wb" => m.wFrom,
                                                "at" => Time.now().value()});
        } catch (e) {
        }
        return src;
    }

    // Wind speed and bearing, always from one source: the current conditions, else the hourly forecast entry
    // nearest in time (some devices report no current wind). Sets the model; returns the source name.
    function pickWind(cc as Weather.CurrentConditions, hf as Array<Weather.HourlyForecast> or Null,
                      m as RideModel) as String {
        var s = cc.windSpeed;
        var b = cc.windBearing;
        if (s != null && b != null) {
            m.wWind = s;
            m.wFrom = b % 360;
            return "wind-cur";
        }
        if (hf != null) {
            var times = [] as Array<Number>;
            for (var i = 0; i < hf.size(); i++) {
                var t = hf[i].forecastTime;
                times.add((t != null && hf[i].windSpeed != null && hf[i].windBearing != null) ? t.value() : -1);
            }
            var k = Wind.nearest(times, Time.now().value(), Wind.HOUR_MAX_S);
            if (k >= 0) {
                s = hf[k].windSpeed;
                b = hf[k].windBearing;
                if (s != null && b != null) {
                    m.wWind = s;
                    m.wFrom = b % 360;
                    return "wind-hour";
                }
            }
        }
        m.wWind = null;
        m.wFrom = null;
        return "wind-none";
    }

    // Reload the last stored reading (the field is re-created e.g. when a course is chosen; the phone-synced
    // forecast may not be readable right away). Ignored when older than MAX_AGE_S.
    function restore(m as RideModel) as Void {
        var d = null;
        try {
            d = Application.Storage.getValue("wx");
        } catch (e) {
            d = null;
        }
        if (!(d instanceof Dictionary) || !(d["at"] instanceof Number) || !(d["k"] instanceof Number)) {
            return;
        }
        if (!fresh(d["at"] as Number, Time.now().value())) {
            return;
        }
        m.wTemp = (d["t"] instanceof Number) ? d["t"] as Number : null;
        m.wLo = (d["lo"] instanceof Number) ? d["lo"] as Number : null;
        m.wHi = (d["hi"] instanceof Number) ? d["hi"] as Number : null;
        m.wRain = (d["r"] instanceof Number) ? d["r"] as Number : null;
        m.wKind = d["k"] as Number;
        var ws = d["ws"];
        var wb = d["wb"];
        var ok = (ws instanceof Float || ws instanceof Number) && wb instanceof Number;   // older entries lack them
        m.wWind = ok ? (ws as Numeric).toFloat() : null;
        m.wFrom = ok ? wb as Number : null;
    }

    // A stored reading taken at `at` is still usable at `now` (epoch seconds).
    function fresh(at as Number, now as Number) as Boolean {
        var age = now - at;
        return age >= 0 && age <= MAX_AGE_S;
    }

    function rnd(v as Numeric or Null) as Number or Null {
        return (v != null) ? Math.round(v.toFloat()).toNumber() : null;
    }

    function kindOf(c as Number or Null) as Number {
        if (c == null) {
            return -1;
        }
        switch (c) {
            case Weather.CONDITION_CLEAR:
            case Weather.CONDITION_MOSTLY_CLEAR:
            case Weather.CONDITION_FAIR:
                return SUN;
            case Weather.CONDITION_PARTLY_CLOUDY:
            case Weather.CONDITION_PARTLY_CLEAR:
            case Weather.CONDITION_THIN_CLOUDS:
                return PARTLY;
            case Weather.CONDITION_SNOW:
            case Weather.CONDITION_LIGHT_SNOW:
            case Weather.CONDITION_HEAVY_SNOW:
            case Weather.CONDITION_FLURRIES:
            case Weather.CONDITION_CHANCE_OF_SNOW:
            case Weather.CONDITION_CLOUDY_CHANCE_OF_SNOW:
            case Weather.CONDITION_ICE_SNOW:
                return SNOW;
            case Weather.CONDITION_RAIN:
            case Weather.CONDITION_LIGHT_RAIN:
            case Weather.CONDITION_HEAVY_RAIN:
            case Weather.CONDITION_SHOWERS:
            case Weather.CONDITION_LIGHT_SHOWERS:
            case Weather.CONDITION_HEAVY_SHOWERS:
            case Weather.CONDITION_SCATTERED_SHOWERS:
            case Weather.CONDITION_CHANCE_OF_SHOWERS:
            case Weather.CONDITION_DRIZZLE:
            case Weather.CONDITION_THUNDERSTORMS:
            case Weather.CONDITION_SCATTERED_THUNDERSTORMS:
            case Weather.CONDITION_CHANCE_OF_THUNDERSTORMS:
            case Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN:
            case Weather.CONDITION_FREEZING_RAIN:
            case Weather.CONDITION_UNKNOWN_PRECIPITATION:
            case Weather.CONDITION_RAIN_SNOW:
            case Weather.CONDITION_LIGHT_RAIN_SNOW:
            case Weather.CONDITION_HEAVY_RAIN_SNOW:
            case Weather.CONDITION_CHANCE_OF_RAIN_SNOW:
            case Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN_SNOW:
            case Weather.CONDITION_WINTRY_MIX:
            case Weather.CONDITION_SLEET:
            case Weather.CONDITION_HAIL:
                return RAIN;
        }
        return CLOUD;   // cloudy, fog, haze, wind, ... and anything unknown
    }
}
