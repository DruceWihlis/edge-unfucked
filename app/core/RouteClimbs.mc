import Toybox.Lang;
import Toybox.Math;

// Climbs of the matched route, from the server string "c1;<U>;<climb>;<climb>..." (see docs/spec-climbs.md).
// U = metres per distance unit (decimal). Numbers use the 64-char alphabet A-Za-z0-9-_ (RouteTrack.b64): 1 char = 0..63,
// 2 chars = idx(a) * 64 + idx(b). A climb = start(2, units of U) len(2, units) gain(2, m) max(1, %) bins(N, grade % + 8).
// The list may be empty ("c1;50;"): "no climbs", as opposed to null = "unknown". Pure functions, no drawing here.
// Memory-lean: parallel Number arrays plus ONE flat array of all bins with per-climb offsets (no dictionaries).
class RouteClimbs {
    static const BIN_BIAS = 8;
    static const MAX_CHARS = 600;     // the server caps the string at 500

    var _start as Array<Number> = [] as Array<Number>;   // m from the route start
    var _len as Array<Number> = [] as Array<Number>;     // m
    var _gain as Array<Number> = [] as Array<Number>;    // m
    var _max as Array<Number> = [] as Array<Number>;     // max grade, %
    var _off as Array<Number> = [0] as Array<Number>;    // offsets into _bins, count + 1 entries
    var _bins as Array<Number> = [] as Array<Number>;    // grade % of every bin of every climb

    // null for null / garbage / unknown version.
    static function parse(text as String or Null) as RouteClimbs or Null {
        if (text == null || text.length() > MAX_CHARS) {
            return null;
        }
        var parts = splitString(text, ";");
        if (parts.size() < 3 || !parts[0].equals("c1")) {
            return null;
        }
        var u = parts[1].toNumber();
        if (u == null || u <= 0 || u > 1000) {
            return null;
        }
        var rc = new RouteClimbs();
        for (var i = 2; i < parts.size(); i++) {
            var chars = parts[i].toCharArray();
            if (chars.size() == 0 && i == parts.size() - 1) {
                break;   // the empty tail of "c1;50;" or a trailing ';'
            }
            if (chars.size() < 8) {   // 7 header chars + at least one bin
                return null;
            }
            var v = [] as Array<Number>;
            for (var k = 0; k < chars.size(); k++) {
                var x = RouteTrack.b64(chars[k]);
                if (x < 0) {
                    return null;
                }
                v.add(x);
            }
            var len = (v[2] * 64 + v[3]) * u;
            if (len <= 0) {
                return null;
            }
            rc._start.add((v[0] * 64 + v[1]) * u);
            rc._len.add(len);
            rc._gain.add(v[4] * 64 + v[5]);
            rc._max.add(v[6]);
            for (var k = 7; k < v.size(); k++) {
                rc._bins.add(v[k] - BIN_BIAS);
            }
            rc._off.add(rc._bins.size());
        }
        return rc;
    }

    function count() as Number {
        return _start.size();
    }

    function start(i as Number) as Number {
        return _start[i];
    }

    function len(i as Number) as Number {
        return _len[i];
    }

    function gain(i as Number) as Number {
        return _gain[i];
    }

    function maxGrade(i as Number) as Number {
        return _max[i];
    }

    // Average grade, %.
    function avg(i as Number) as Float {
        return _gain[i].toFloat() / _len[i] * 100.0;
    }

    // Grades (%) of the equal parts of climb i; a copy.
    function bins(i as Number) as Array<Number> {
        return _bins.slice(_off[i], _off[i + 1]) as Array<Number>;
    }

    // Index of the climb with start <= d < start + len, else -1.
    function at(d as Numeric) as Number {
        for (var i = 0; i < _start.size(); i++) {
            if (d >= _start[i] && d < _start[i] + _len[i]) {
                return i;
            }
        }
        return -1;
    }

    // First climb with start > d, else -1.
    function next(d as Numeric) as Number {
        for (var i = 0; i < _start.size(); i++) {
            if (_start[i] > d) {
                return i;
            }
        }
        return -1;
    }

    // Number of climbs that are over at d (end <= d).
    function done(d as Numeric) as Number {
        var n = 0;
        for (var i = 0; i < _start.size(); i++) {
            if (_start[i] + _len[i] <= d) {
                n++;
            }
        }
        return n;
    }

    // Metres to the top of climb i from d, never negative.
    function toTop(i as Number, d as Numeric) as Number {
        var m = _start[i] + _len[i] - d;
        return (m < 0) ? 0 : m.toNumber();
    }

    // Metres of gain still to climb at d: gain * positive rise of the bins after d (current bin pro rata) / positive rise of all bins.
    function gainLeft(i as Number, d as Numeric) as Number {
        var a = _off[i];
        var n = _off[i + 1] - a;
        var total = 0;
        for (var k = 0; k < n; k++) {
            total += (_bins[a + k] > 0) ? _bins[a + k] : 0;
        }
        var pos = (d - _start[i]).toFloat() / _len[i] * n;   // position in bins
        if (pos <= 0.0) {
            return _gain[i];
        }
        if (pos >= n || total == 0) {
            return 0;
        }
        var cur = pos.toNumber();
        var left = 0.0;
        for (var k = cur; k < n; k++) {
            var g = (_bins[a + k] > 0) ? _bins[a + k] : 0;
            left += (k == cur) ? g * (1.0 - (pos - cur)) : g;
        }
        return Math.round(_gain[i] * left / total).toNumber();
    }
}
