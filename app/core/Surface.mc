import Toybox.Lang;

// Road surface of the matched route, from the server string "s1;A120R30A150G35T105..." = format version, then runs of a
// category letter (A asphalt, R cobbles, G gravel, T trail, U unknown) + the run length in 10 m units from the route start,
// along the same distance axis as the elevation profile. Pure functions; the drawing is in RouteView, the colours in Gfx.
// Memory-lean: two small arrays (category and end in metres per run).
class Surface {
    static const ASPHALT = 0;
    static const COBBLES = 1;
    static const GRAVEL = 2;
    static const TRAIL = 3;
    static const UNKNOWN = 4;
    static const LETTERS = "ARGTU";   // category letters; "R" = cobbles (rough paved), index = category
    static const NAMES = ["asphalt", "cobbles", "gravel", "trail", "unknown"] as Array<String>;
    static const WINDOW = 20000;      // m, the "next 20 km" strip
    static const TOLERANCE = 0.02;    // the runs must add up to the route length within 2 %

    var cat as Array<Number> = [] as Array<Number>;   // category per run
    var endM as Array<Number> = [] as Array<Number>;  // end of each run, m from the route start
    var n as Number = 0;

    // Parse and validate against the route length (m); null = missing or invalid (treated as "no surface data").
    static function parse(text as String or Null, lengthM as Number) as Surface or Null {
        if (text == null || lengthM <= 0 || text.length() > 600) {
            return null;
        }
        var parts = splitString(text, ";");
        if (parts.size() != 2 || !parts[0].equals("s1")) {
            return null;
        }
        var chars = parts[1].toCharArray();
        var s = new Surface();
        var c = -1;
        var units = 0;     // digits of the current run
        var total = 0;     // end of the previous runs, 10 m units
        var have = false;
        for (var i = 0; i <= chars.size(); i++) {
            var ch = (i < chars.size()) ? chars[i] : 'A';
            var k = (i < chars.size()) ? LETTERS.find(ch.toString()) : 0;
            if (i == chars.size() || k != null) {
                if (c >= 0) {
                    if (!have || units <= 0) {
                        return null;
                    }
                    total += units;
                    s.cat.add(c);
                    s.endM.add(total * 10);
                }
                if (i == chars.size()) {
                    break;
                }
                c = k as Number;
                units = 0;
                have = false;
            } else {
                var d = ch.toNumber() - 48;   // Char.toNumber() is the code point
                if (c < 0 || d < 0 || d > 9) {
                    return null;
                }
                units = units * 10 + d;
                have = true;
            }
        }
        s.n = s.cat.size();
        if (s.n == 0) {
            return null;
        }
        var diff = s.endM[s.n - 1] - lengthM;
        diff = (diff < 0) ? -diff : diff;
        if (diff > lengthM * TOLERANCE) {
            return null;
        }
        return s;
    }

    function total() as Number {
        return endM[n - 1];
    }

    function startM(i as Number) as Number {
        return (i > 0) ? endM[i - 1] : 0;
    }

    // Index of the run at position pos (m); clamped to the route.
    function runAt(pos as Number) as Number {
        for (var i = 0; i < n - 1; i++) {
            if (pos < endM[i]) {
                return i;
            }
        }
        return n - 1;
    }

    // Metres left in the run at pos.
    function leftIn(pos as Number) as Number {
        var l = endM[runAt(pos)] - pos;
        return (l < 0) ? 0 : l;
    }

    // Index of the next run after the one at pos, -1 at the last run.
    function nextRun(pos as Number) as Number {
        var i = runAt(pos);
        return (i + 1 < n) ? i + 1 : -1;
    }

    function lengthOf(i as Number) as Number {
        return endM[i] - startM(i);
    }

    // Metres of each category on the whole route (index = category).
    function lengths() as Array<Number> {
        var m = [0, 0, 0, 0, 0] as Array<Number>;
        for (var i = 0; i < n; i++) {
            m[cat[i]] += lengthOf(i);
        }
        return m;
    }

    // Whole percents of these lengths that add up to 100 (the largest remainders are rounded up). Never 100 while there is anything
    // else; a category that is there with 0 is shown as "<1".
    static function percents(m as Array<Number>) as Array<Number> {
        var sum = 0;
        for (var i = 0; i < m.size(); i++) {
            sum += m[i];
        }
        var p = [0, 0, 0, 0, 0] as Array<Number>;
        if (sum <= 0) {
            return p;
        }
        var rest = [0.0, 0.0, 0.0, 0.0, 0.0] as Array<Float>;
        var left = 100;
        for (var i = 0; i < 5; i++) {
            var x = 100.0 * m[i] / sum;
            p[i] = x.toNumber();
            rest[i] = x - p[i];
            left -= p[i];
        }
        while (left > 0) {
            var k = 0;
            for (var i = 1; i < 5; i++) {
                k = (rest[i] > rest[k]) ? i : k;
            }
            p[k]++;
            rest[k] = -1.0;
            left--;
        }
        for (var i = 0; i < 5; i++) {
            p[i] = (p[i] == 100 && m[i] < sum) ? 99 : p[i];
        }
        return p;
    }

    // Category with the most metres.
    static function most(m as Array<Number>) as Number {
        var k = 0;
        for (var i = 1; i < m.size(); i++) {
            k = (m[i] > m[k]) ? i : k;
        }
        return k;
    }

    // Run i on a band of w px that shows the stretch [from, from + len] of the route: [x1, x2] in px from its left end, null when
    // outside. The last run goes on to the end of the stretch (the runs may add up to a little less than the route).
    function span(i as Number, from as Number, len as Number, w as Number) as Array<Number> or Null {
        var a = startM(i) - from;
        var b = (i == n - 1 && endM[i] - from < len) ? len : endM[i] - from;
        a = (a < 0) ? 0 : a;
        b = (b > len) ? len : b;
        if (len <= 0 || b <= a) {
            return null;
        }
        return [a * w / len, b * w / len] as Array<Number>;
    }

    static const MIN_PX = 4;          // a narrower piece of a band reads as dirt: not drawn, its neighbour goes on

    // The pieces to draw on a band (see span): [category, x1, x2], without gaps over 0..w. Pieces under MIN_PX are left out.
    function pieces(from as Number, len as Number, w as Number) as Array<Array<Number>> {
        var out = [] as Array<Array<Number>>;
        for (var i = 0; i < n; i++) {
            var s = span(i, from, len, w);
            if (s == null || s[1] - s[0] < MIN_PX) {
                continue;
            }
            var k = out.size() - 1;
            if (k >= 0 && out[k][0] == cat[i]) {
                out[k][2] = s[1];
                continue;
            }
            if (k >= 0) {
                out[k][2] = s[0];
            }
            out.add([cat[i], (k >= 0) ? s[0] : 0, s[1]] as Array<Number>);
        }
        if (out.size() > 0) {
            out[out.size() - 1][2] = w;
        } else if (len > 0) {   // nothing but crumbs: what is under the start of the stretch
            out.add([cat[runAt(from)], 0, w] as Array<Number>);
        }
        return out;
    }

    // Run i clipped to the window [pos, pos + win]: [from, to] in m from pos, null when outside.
    function clipped(i as Number, pos as Number, win as Number) as Array<Number> or Null {
        var a = startM(i);
        var b = endM[i];
        a = (a < pos) ? pos : a;
        b = (b > pos + win) ? pos + win : b;
        if (b <= a) {
            return null;
        }
        return [a - pos, b - pos] as Array<Number>;
    }
}
