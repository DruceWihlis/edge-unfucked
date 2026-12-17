import Toybox.Lang;

// Edge battery at the finish (Daylight screen). Pure logic: feed it the time, the level, the charging flag and the
// hours left to the estimated finish; it keeps a sliding window of one sample per minute (at most one hour), derives
// the drain (or charging) rate from it and says what to show. Persistence is by serialize() / restore() (the view
// stores the window in Application.Storage), so everything here is testable.
class Battery {
    // States (what the screen shows, see docs/spec-battery.md)
    static const OK = 0;         // forecast at the finish >= 20 %
    static const TIGHT = 1;      // 0 <= forecast < 20 %
    static const EMPTY = 2;      // dies before the finish
    static const CHARGING = 3;   // plugged in
    static const MEASURING = 4;  // drain rate not known yet
    static const NOROUTE = 5;    // no finish estimate: only the level now

    static const SAMPLE_S = 60;          // one sample per minute
    static const WINDOW_S = 3600;        // window length (at most 61 samples)
    static const DRAIN_SPAN_S = 1200;    // drain rate is ready after 20 min ...
    static const CHARGE_SPAN_S = 300;    // ... charging rate after 5 min
    static const MIN_DELTA = 2.0;        // ... and a change of at least 2 %
    static const TIGHT_PCT = 20.0;
    static const FULL_PCT = 99.5;
    static const TAPER_PCT = 80.0;       // above this level charging runs at half the rate
    static const RESTORE_S = 600;        // a stored window older than 10 min is dropped
    static const RISE_RESET = 1.0;       // a rise of more than this while not charging = new window

    var state as Number = NOROUTE;
    var pct as Float = 0.0;                    // level now
    var charging as Boolean = false;
    var rate as Float or Null = null;          // %/h (drain, or charging while plugged in); null = not known yet
    var forecast as Float or Null = null;      // level at the finish (OK / TIGHT)
    var hoursToEmpty as Float or Null = null;  // EMPTY: hours until 0 %
    var minToFull as Number or Null = null;    // CHARGING with a known rate
    var full as Boolean = false;               // CHARGING and at 100 %
    var measureMin as Number = 20;             // MEASURING: minutes until the rate can be known (rounded up to 5)
    private var _t as Array<Number> = [] as Array<Number>;   // sample times, epoch s
    private var _p as Array<Float> = [] as Array<Float>;     // sample levels, %
    private var _chg as Boolean = false;                     // charging flag of the window

    // One reading. hoursLeft = hours to the estimated finish, null without a route. Returns true when a sample was
    // added to the window (the caller stores it then).
    function update(now as Number, level as Float, plugged as Boolean, hoursLeft as Float or Null) as Boolean {
        var n = _t.size();
        if (n > 0 && (plugged != _chg || now < _t[n - 1] || (!plugged && level > _p[n - 1] + RISE_RESET))) {
            _t = [] as Array<Number>;
            _p = [] as Array<Float>;
            n = 0;
        }
        _chg = plugged;
        var sampled = false;
        if (n == 0 || now - _t[n - 1] >= SAMPLE_S) {
            _t.add(now);
            _p.add(level);
            while (now - _t[0] > WINDOW_S) {
                _t = _t.slice(1, null) as Array<Number>;
                _p = _p.slice(1, null) as Array<Float>;
            }
            sampled = true;
        }
        pct = level;
        charging = plugged;
        derive(hoursLeft);
        return sampled;
    }

    private function span() as Number {
        var n = _t.size();
        return (n > 1) ? _t[n - 1] - _t[0] : 0;
    }

    // Least-squares slope of the window in %/h (0 with fewer than two samples).
    private function slope() as Float {
        var n = _t.size();
        if (n < 2) {
            return 0.0;
        }
        var sx = 0.0;
        var sy = 0.0;
        var sxy = 0.0;
        var sxx = 0.0;
        for (var i = 0; i < n; i++) {
            var x = (_t[i] - _t[0]) / 3600.0;
            var y = _p[i];
            sx += x;
            sy += y;
            sxy += x * y;
            sxx += x * x;
        }
        var den = n * sxx - sx * sx;
        return (den > 0.0) ? (n * sxy - sx * sy) / den : 0.0;
    }

    private function derive(hoursLeft as Float or Null) as Void {
        rate = null;
        forecast = null;
        hoursToEmpty = null;
        minToFull = null;
        full = false;
        var n = _t.size();
        var s = slope();
        var sp = span();
        if (charging) {
            if (n > 1 && sp >= CHARGE_SPAN_S && _p[n - 1] - _p[0] >= MIN_DELTA && s > 0.0) {
                rate = s;
            }
        } else if (n > 1 && sp >= DRAIN_SPAN_S && _p[0] - _p[n - 1] >= MIN_DELTA && s < 0.0) {
            rate = -s;
        }
        var r = rate;
        if (charging) {
            state = CHARGING;
            full = pct >= FULL_PCT;
            if (!full && r != null) {
                minToFull = Fmt.minutes(hoursToFull(pct, r));
            }
            return;
        }
        if (hoursLeft == null) {
            state = NOROUTE;
            return;
        }
        if (r == null) {
            state = MEASURING;
            var steps = (DRAIN_SPAN_S - sp + SAMPLE_S * 5 - 1) / (SAMPLE_S * 5);
            measureMin = ((steps < 1) ? 1 : steps) * 5;
            return;
        }
        var left = (hoursLeft < 0.0) ? 0.0 : hoursLeft;
        var fc = pct - r * left;
        if (fc > pct) {
            fc = pct;
        }
        if (fc < 0.0) {
            state = EMPTY;
            hoursToEmpty = pct / r;
        } else {
            forecast = fc;
            state = (fc < TIGHT_PCT) ? TIGHT : OK;
        }
    }

    // Hours until 100 % at charging rate r; the part above 80 % runs at half the rate (the charger tapers off).
    static function hoursToFull(level as Float, r as Float) as Float {
        if (level >= 100.0) {
            return 0.0;
        }
        if (level >= TAPER_PCT) {
            return (100.0 - level) / (r / 2.0);
        }
        return (TAPER_PCT - level) / r + (100.0 - TAPER_PCT) / (r / 2.0);
    }

    // ---- what to show
    private function whole(v as Float) as String {
        var n = (v + 0.5).toNumber();
        n = (n < 0) ? 0 : ((n > 100) ? 100 : n);
        return n.format("%d") + "%";
    }

    // The charge now goes into the label whenever the big value is not the charge now (ok / tight / empty before the
    // finish): "BATTERY 71%". Charging says CHARGING; measuring / no route keep the plain label.
    function label() as String {
        if (state == CHARGING) {
            return "CHARGING";
        }
        return (state == OK || state == TIGHT || state == EMPTY) ? "BATTERY " + whole(pct) : "BATTERY";
    }

    // The big value without the "~": the forecast at the finish (ok / tight), the charge now otherwise. Empty before the
    // finish: "" (the time left is in emptyParts).
    function big() as String {
        var f = forecast;
        if (f != null) {
            return whole(f);
        }
        return (state == EMPTY) ? "" : whole(pct);
    }

    // Empty before the finish: the time left as [number, unit] or [hours, "h", minutes, "m"], e.g. ["56", "min"] /
    // ["8", "h", "10", "m"] / ["2", "h"]; the view draws the units small.
    function emptyParts() as Array<String> {
        var e = hoursToEmpty;
        var m = (e != null) ? Fmt.minutes(e) : 0;
        if (m < 60) {
            return [m.format("%d"), "min"] as Array<String>;
        }
        if (m % 60 == 0) {
            return [(m / 60).format("%d"), "h"] as Array<String>;
        }
        return [(m / 60).format("%d"), "h", (m % 60).format("%d"), "m"] as Array<String>;
    }

    // The big value is an estimate (drawn with the tilde).
    function approx() as Boolean {
        return state == OK || state == TIGHT || state == EMPTY;
    }

    // Small grey line under the big value.
    function note() as String {
        var m = minToFull;
        if (state == OK || state == TIGHT) {
            return "at finish";
        } else if (state == EMPTY) {
            return "not enough to finish";
        } else if (state == CHARGING) {
            return full ? "full" : ((m != null) ? "~" + durText(m) + " to full" : "charging");
        } else if (state == MEASURING) {
            return "now · ~" + measureMin.format("%d") + "m to forecast";
        }
        return "";   // no finish to forecast for: the charge now speaks for itself
    }

    // "56 min" / "1h 10m" / "2h" from whole minutes.
    static function durText(m as Number) as String {
        if (m < 60) {
            return m.format("%d") + " min";
        }
        return (m / 60).format("%d") + "h" + ((m % 60 > 0) ? " " + (m % 60).format("%d") + "m" : "");
    }

    // ---- persistence (Application.Storage "bat")
    function serialize() as Dictionary {
        return {"c" => _chg, "t" => _t, "p" => _p};
    }

    // Take a stored window back if it is not older than 10 min and was recorded with the same charging flag.
    function restore(d as Object or Null, now as Number, plugged as Boolean) as Boolean {
        if (!(d instanceof Dictionary)) {
            return false;
        }
        var c = d["c"];
        var t = d["t"];
        var p = d["p"];
        if (!(c instanceof Boolean) || c != plugged || !(t instanceof Array) || !(p instanceof Array)
                || t.size() == 0 || t.size() != p.size() || t.size() > WINDOW_S / SAMPLE_S + 1) {
            return false;
        }
        var tt = [] as Array<Number>;
        var pp = [] as Array<Float>;
        for (var i = 0; i < t.size(); i++) {
            var a = t[i];
            var b = p[i];
            if (!(a instanceof Number || a instanceof Long) || !(b instanceof Float || b instanceof Number)) {
                return false;
            }
            tt.add(a as Number);
            pp.add((b as Numeric).toFloat());
        }
        var last = tt[tt.size() - 1];
        if (now < last || now - last >= RESTORE_S) {
            return false;
        }
        _t = tt;
        _p = pp;
        _chg = plugged;
        return true;
    }

    function samples() as Number {
        return _t.size();
    }
}
