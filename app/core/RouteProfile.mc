import Toybox.Lang;

// Route ascent profile (see tools/gpx2profile.py).
// Format v1: "v1;<L m>;<step m>;<data>", data = per-step ascent in whole metres, N = ceil(L/step) values:
//   0..62 -> one char of A-Za-z0-9-_ (index = value); '_' + 2 chars (hi*64+lo) -> 63..4095.
// A plain number ("850") is accepted as total planned ascent (fallback, no profile).
// All parsing happens in load(); the query functions use integer maths only and never allocate.
// String.split() is not available on older firmware (Edge 1050 fw 31.33 runs Connect IQ 6.0.4 -> crash).
// Uses only find/substring (API 1.0+).
function splitString(text as String, sep as String) as Array<String> {
    var out = [] as Array<String>;
    var rest = text;
    var idx = rest.find(sep);
    while (idx != null) {
        out.add(rest.substring(0, idx) as String);
        rest = rest.substring(idx + sep.length(), rest.length()) as String;
        idx = rest.find(sep);
    }
    out.add(rest);
    return out;
}

class RouteProfile {
    static const CHUNK = 64;
    private var _length as Number = 0;   // route length, m (0 = no profile)
    private var _step as Number = 0;     // m
    private var _cum as ByteArray = []b;  // cumulative ascent at i*step, N+1 entries of 2 bytes (an array of Numbers costs 3x)
    private var _planned as Number = 0;  // fallback: total planned ascent, m (0 = none)

    // Parse a profile string. Returns true if a usable profile or planned-ascent number was loaded.
    function load(text as String or Null) as Boolean {
        _length = 0;
        _step = 0;
        _cum = []b;
        _planned = 0;
        if (text == null || text.length() == 0) {
            return false;
        }
        if (text.find(";") == null) {
            var n = text.toNumber();
            if (n != null && n > 0) {
                _planned = n;
                return true;
            }
            return false;
        }
        var parts = splitString(text, ";");
        if (parts.size() != 4 || !parts[0].equals("v1")) {
            return false;
        }
        var length = parts[1].toNumber();
        var step = parts[2].toNumber();
        if (length == null || step == null || length <= 0 || step <= 0) {
            return false;
        }
        var steps = (length + step - 1) / step;
        // The data is read in small pieces: one array of all its characters would not fit beside a long route.
        var data = parts[3];
        var size = data.length();
        var chars = [] as Array<Char>;
        var from = 0;        // index of chars[0] in data
        var cum = new [2 * (steps + 1)]b;
        var total = 0;
        var count = 0;
        var i = 0;
        while (i < size && count < steps) {
            if (i - from + 3 > chars.size()) {
                from = i;
                chars = (data.substring(i, (i + CHUNK < size) ? i + CHUNK : size) as String).toCharArray();
            }
            var v = decodeChar(chars[i - from]);
            if (v < 0) {
                return false;
            }
            if (v == 63) {
                if (i + 2 >= size) {
                    return false;
                }
                var hi = decodeChar(chars[i - from + 1]);
                var lo = decodeChar(chars[i - from + 2]);
                if (hi < 0 || lo < 0) {
                    return false;
                }
                v = hi * 64 + lo;
                i += 2;
            }
            total = (total + v > 65535) ? 65535 : total + v;
            count++;
            cum[2 * count] = total >> 8;
            cum[2 * count + 1] = total & 0xff;
            i++;
        }
        if (count != steps || i != size) {
            return false; // truncated (e.g. cut by a settings limit) or trailing garbage
        }
        _length = length;
        _step = step;
        _cum = cum;
        return true;
    }

    private function cumAt(i as Number) as Number {
        return (_cum[2 * i] << 8) | _cum[2 * i + 1];
    }

    // Alphabet index of a profile character, -1 if invalid.
    private function decodeChar(c as Char) as Number {
        var x = c.toNumber();
        if (x >= 65 && x <= 90) {        // A-Z
            return x - 65;
        } else if (x >= 97 && x <= 122) { // a-z
            return x - 97 + 26;
        } else if (x >= 48 && x <= 57) {  // 0-9
            return x - 48 + 52;
        } else if (x == 45) {             // -
            return 62;
        } else if (x == 95) {             // _
            return 63;
        }
        return -1;
    }

    function hasProfile() as Boolean {
        return _length > 0;
    }

    function plannedAscent() as Number {
        return _planned;
    }

    function length() as Number {
        return _length;
    }

    function totalAscent() as Number {
        return (_length > 0) ? cumAt(_cum.size() / 2 - 1) : 0;
    }

    // Cumulative ascent (m) at distance s (m) along the route, linearly interpolated; s clamped to [0, L].
    function ascentAt(s as Number) as Number {
        if (_length <= 0) {
            return 0;
        }
        if (s <= 0) {
            return 0;
        }
        if (s >= _length) {
            return totalAscent();
        }
        var i = s / _step;
        var segStart = i * _step;
        var segLen = _length - segStart;
        if (segLen > _step) {
            segLen = _step;
        }
        var base = cumAt(i);
        return base + ((cumAt(i + 1) - base) * (s - segStart)) / segLen;
    }

    // Ascent still to climb when `distToDest` metres remain (null/invalid handled by the caller).
    function remainingAscent(distToDest as Number) as Number {
        var s = _length - distToDest;
        return totalAscent() - ascentAt(s);
    }
}

// Off-course estimate of the remaining distance : the last on-course remaining distance minus what was
// ridden since then, never below 0. All values in metres.
function estimateRemaining(remainingLast as Numeric, elapsedLast as Numeric, elapsedNow as Numeric) as Numeric {
    var est = remainingLast - (elapsedNow - elapsedLast);
    return (est > 0) ? est : 0;
}
