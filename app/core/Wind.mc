import Toybox.Lang;
import Toybox.Math;

// Wind relative to the rider (pure functions; screens only draw). Bearings are degrees, 0 = north / straight ahead.
// Weather.windBearing is the direction the wind comes FROM (docs/platform-notes.md), so wind from straight ahead
// has relative angle 0 and is a headwind.
module Wind {
    const NONE = 0;
    const TAIL = 1;
    const HEAD = -1;
    const ON_KMH = 8;        // a colour appears from this component along the ride (km/h) ...
    const OFF_KMH = 6;       // ... and goes only below this
    const STEP = 10;         // arrow angle step, degrees
    const MIN_SPEED = 1.5;   // m/s: slower than this the heading is not trusted
    const TAU_MS = 5000;     // heading smoothing time constant
    const HOUR_MAX_S = 5400; // the hourly forecast stands in for the current wind within 90 min

    // Where the wind comes from relative to the heading (0 = in the face, 90 = from the right), 0..359.
    function rel(from as Number, heading as Number) as Number {
        return ((from - heading) % 360 + 360) % 360;
    }

    // Component along the ride in km/h: positive = tailwind, negative = headwind.
    function along(kmh as Float, relFrom as Number) as Float {
        return -kmh * Math.cos(relFrom * Math.PI / 180.0).toFloat();
    }

    // Colour state with hysteresis: a state is entered at ON_KMH and left only below OFF_KMH.
    function state(comp as Float, prev as Number) as Number {
        if (comp >= ON_KMH) {
            return TAIL;
        } else if (comp <= -ON_KMH) {
            return HEAD;
        }
        if (prev == TAIL && comp >= OFF_KMH) {
            return TAIL;
        } else if (prev == HEAD && comp <= -OFF_KMH) {
            return HEAD;
        }
        return NONE;
    }

    // Arrow angle clockwise from "up" (= tailwind: the wind blows ahead), in STEP steps, 0..350.
    function arrow(relFrom as Number) as Number {
        return ((relFrom + 180 + STEP / 2) / STEP * STEP) % 360;
    }

    // One smoothing step of a vector component over dtMs (first-order filter, time constant TAU_MS).
    function blend(old as Float, v as Float, dtMs as Number) as Float {
        return old + (v - old) * dtMs / (TAU_MS + dtMs);
    }

    // Compass bearing of a vector (x = east, y = north), 0..359.
    function bearing(x as Float, y as Float) as Number {
        var d = Math.round(Math.atan2(x, y) * 180.0 / Math.PI).toNumber();
        return (d + 360) % 360;
    }

    function kmh(ms as Float) as Float {
        return ms * 3.6;
    }

    // Index of the entry closest to `now` (epoch s) within maxS; times hold -1 for entries without wind. -1 = none.
    function nearest(times as Array<Number>, now as Number, maxS as Number) as Number {
        var best = -1;
        var bestD = maxS + 1;
        for (var i = 0; i < times.size(); i++) {
            var d = times[i] - now;
            d = (d < 0) ? -d : d;
            if (times[i] >= 0 && d < bestD) {
                best = i;
                bestD = d;
            }
        }
        return best;
    }
}
