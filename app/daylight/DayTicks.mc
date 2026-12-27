import Toybox.Lang;

// Ticks on the day strip (Daylight, design-principles 26b): where each one stands and how much of the height it takes. Every tick
// owns one half for good: upper = now, Edge battery empty; lower = finish, phone battery empty. Alone it is full height. Ticks closer
// than NEAR px form a group: there each keeps to its own half; if nobody in the group owns the other half, they stay full height.
// Two ticks in the same half keep NEAR px, the later one moves (never more than NEAR). Pure (DayTicksTest); the instance only
// remembers the groups, so a tick does not flicker while a forecast moves around the limit.
class DayTicks {
    static const NOW = 0;      // also the order of ticks with the same x
    static const EDGE = 1;
    static const PHONE = 2;
    static const FINISH = 3;

    static const FULL = 0;
    static const UPPER = 1;
    static const LOWER = 2;

    static const NEAR = 6;     // px between two centres: 4 px tick + 2 px black
    static const APART = 8;    // a group splits again only from here

    var x as Array<Number> = [-1, -1, -1, -1] as Array<Number>;   // centre, -1 = no such tick
    var part as Array<Number> = [FULL, FULL, FULL, FULL] as Array<Number>;
    private var _group as Array<Number> = [-1, -1, -1, -1] as Array<Number>;   // group of the last run

    static function half(i as Number) as Number {
        return (i == NOW || i == EDGE) ? UPPER : LOWER;
    }

    // at = the true x of the four ticks (-1 = none), maxX = right end of the strip.
    function place(at as Array<Number>, maxX as Number) as Void {
        var ord = [] as Array<Number>;          // the ticks from left to right
        for (var i = 0; i < 4; i++) {
            x[i] = at[i];
            part[i] = FULL;
            if (at[i] < 0) {
                continue;
            }
            var k = ord.size();
            ord.add(i);
            while (k > 0 && at[ord[k - 1]] > at[i]) {
                ord[k] = ord[k - 1];
                k--;
            }
            ord[k] = i;
        }
        var g = [-1, -1, -1, -1] as Array<Number>;
        var a = 0;
        while (a < ord.size()) {
            var b = a + 1;
            while (b < ord.size() && at[ord[b]] - at[ord[b - 1]] < limit(ord[b - 1], ord[b])) {
                b++;
            }
            // a tick moved aside may come too close to the next one: then that one belongs to the group too
            while (arrange(ord.slice(a, b) as Array<Number>, at, maxX) && b < ord.size() && at[ord[b]] - right(ord.slice(a, b) as Array<Number>) < NEAR) {
                b++;
            }
            for (var k = a; k < b; k++) {
                g[ord[k]] = a;
            }
            a = b;
        }
        _group = g;
    }

    private function limit(i as Number, j as Number) as Number {
        return (_group[i] >= 0 && _group[i] == _group[j]) ? APART : NEAR;
    }

    private function right(ids as Array<Number>) as Number {
        var m = -1;
        for (var k = 0; k < ids.size(); k++) {
            m = (x[ids[k]] > m) ? x[ids[k]] : m;
        }
        return m;
    }

    // Halves and places inside one group (ids from left to right, at = their true x). false = a tick on its own, nothing to do.
    private function arrange(ids as Array<Number>, at as Array<Number>, maxX as Number) as Boolean {
        if (ids.size() < 2) {
            return false;
        }
        var first = [-1, -1] as Array<Number>;   // the left one of each half
        var both = false;
        for (var k = 1; k < ids.size(); k++) {
            both = both || half(ids[k]) != half(ids[0]);
        }
        for (var k = 0; k < ids.size(); k++) {
            var i = ids[k];
            var h = half(i);
            x[i] = at[i];
            part[i] = both ? h : FULL;
            var l = first[h - 1];
            if (l < 0) {
                first[h - 1] = i;
            } else if (x[i] - x[l] < NEAR) {
                x[i] = x[l] + NEAR;
                if (x[i] > maxX) {        // no room on the right: the left one gives way
                    x[i] = maxX;
                    x[l] = maxX - NEAR;
                }
            }
        }
        return true;
    }
}
