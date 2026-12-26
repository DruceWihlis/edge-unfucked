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

    // The surfaces of the win metres from pos, in the order of the road, each once: "gravel, trail" (at most four: the room on screen).
    function namesIn(pos as Number, win as Number) as String {
        var seen = [false, false, false, false, false] as Array<Boolean>;
        var s = "";
        var k = 0;
        for (var i = runAt(pos); i < n && startM(i) < pos + win && k < 4; i++) {
            var c = cat[i];
            if (!seen[c]) {
                seen[c] = true;
                k++;
                s += ((s.length() > 0) ? ", " : "") + NAMES[c];
            }
        }
        return s;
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

    // The strip of the shares, w px wide: x and width per category ([x0, w0, x1, w1, ...], width 0 = not there). 2 px between the
    // pieces, a small one at least 4 px; the largest gives and takes the difference.
    static function shareWidths(m as Array<Number>, w as Number) as Array<Number> {
        var sum = 0;
        for (var i = 0; i < 5; i++) {
            sum += m[i];
        }
        var r = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] as Array<Number>;
        if (sum <= 0) {
            return r;
        }
        var used = -2;
        for (var i = 0; i < 5; i++) {
            if (m[i] > 0) {
                var x = (w.toFloat() * m[i] / sum).toNumber() - 2;
                r[2 * i + 1] = (x < 4) ? 4 : x;
                used += r[2 * i + 1] + 2;
            }
        }
        r[2 * most(m) + 1] += w - used;
        var at = 0;
        for (var i = 0; i < 5; i++) {
            r[2 * i] = at;
            at += (r[2 * i + 1] > 0) ? r[2 * i + 1] + 2 : 0;
        }
        return r;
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
