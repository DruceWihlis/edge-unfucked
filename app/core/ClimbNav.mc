import Toybox.Lang;

// Which screen of the Route field shows: ROUTE (the profile), CLIMB (one climb) or LIST (all climbs). Pure state + decisions,
// no drawing (docs/spec-climbs.md). The tab bar (ClimbHeader) only calls go() / pick(); everything else stays when it changes.
// Auto-switch: from APPROACH_M before a climb's start to AFTER_M after its top the CLIMB screen shows by itself, then ROUTE
// comes back; go(ROUTE) inside that window dismisses it for that climb only. Never automatic off route / before the start.
// Opened by hand (go(CLIMB) / go(LIST) / go(OPEN)) the screen stays until ROUTE is chosen. CLIMB shows, in this order: the
// climb picked in the list, the climb the rider is on (or 300 m from), the next climb, the last one. Memory only (not stored).
class ClimbNav {
    static const ROUTE = 0;
    static const CLIMB = 1;
    static const LIST = 2;
    static const OPEN = 3;            // go() only: the Route pill = CLIMB when the rider is on a climb, else LIST
    static const APPROACH_M = 300;
    static const AFTER_M = 200;
    static const ROWS = 6;            // climbs per page of the list

    var want as Number = ROUTE;       // opened by hand: CLIMB / LIST, ROUTE = not opened
    var picked as Number = -1;        // climb picked in the list (shown by CLIMB until the CLIMB tab is chosen)
    var dismissed as Number = -1;     // climb whose auto window the rider closed
    var first as Number = 0;          // first climb shown in the list
    var index as Number = -1;         // climb shown in CLIMB mode (set by resolve)
    var tabIndex as Number = -1;      // climb named by the middle tab (set by resolve)
    var tabNext as Boolean = false;   // the middle tab says NEXT (between climbs) instead of CLIMB
    private var _mode as Number = ROUTE;
    private var _focus as Number = -1;

    // Grade colour index 0..5 for a grade in % (the thresholds of the route profile: 2 / 4 / 6 / 8 / 11).
    static function gradeIdx(g as Float) as Number {
        return (g < 2.0) ? 0 : ((g < 4.0) ? 1 : ((g < 6.0) ? 2 : ((g < 8.0) ? 3 : ((g < 11.0) ? 4 : 5))));
    }

    // The climb whose window contains pos (the climb the rider is on first, then the first window), never `skip`; -1 = none.
    static function windowAt(rc as RouteClimbs, pos as Numeric, skip as Number) as Number {
        var a = rc.at(pos);
        if (a >= 0 && a != skip) {
            return a;
        }
        for (var i = 0; i < rc.count(); i++) {
            if (i != skip && pos >= rc.start(i) - APPROACH_M && pos < rc.start(i) + rc.len(i) + AFTER_M) {
                return i;
            }
        }
        return -1;
    }

    // First climb of the list when it opens: two before the first one not done, kept inside the list.
    static function initialFirst(done as Number, count as Number) as Number {
        var hi = (count > ROWS) ? count - ROWS : 0;
        var f = done - 2;
        return (f < 0) ? 0 : ((f > hi) ? hi : f);
    }

    // First climb after a page up (dir < 0) or down (dir > 0): one page of ROWS, the last page is a full one.
    static function pageFirst(first as Number, count as Number, dir as Number) as Number {
        var hi = (count > ROWS) ? count - ROWS : 0;
        var f = first + dir * ROWS;
        return (f < 0) ? 0 : ((f > hi) ? hi : f);
    }

    static function canUp(first as Number) as Boolean {
        return first > 0;
    }

    static function canDown(first as Number, count as Number) as Boolean {
        return first + ROWS < count;
    }

    // Rows on the page starting at first.
    static function rows(first as Number, count as Number) as Number {
        var n = count - first;
        return (n > ROWS) ? ROWS : ((n < 0) ? 0 : n);
    }

    // The screen to show now. rc null / no climbs: always ROUTE. Sets index (CLIMB), the middle tab and the list's start page.
    function resolve(rc as RouteClimbs or Null, pos as Numeric, pre as Boolean, off as Boolean) as Number {
        var m = ROUTE;
        index = -1;
        tabIndex = -1;
        tabNext = false;
        _focus = -1;
        if (rc != null && rc.count() > 0) {
            _focus = windowAt(rc, pos, -1);
            var nx = rc.next(pos);
            // what the middle tab names: the climb the rider is on, else the next one, else the last
            tabIndex = (_focus >= 0) ? _focus : ((nx >= 0) ? nx : rc.count() - 1);
            tabNext = _focus < 0 && nx >= 0;
            if (want == CLIMB) {
                m = CLIMB;
                index = (picked >= 0) ? picked : tabIndex;
            } else if (want == LIST) {
                m = LIST;
            } else if (!pre && !off) {
                var a = windowAt(rc, pos, dismissed);
                if (a >= 0) {
                    m = CLIMB;
                    index = a;
                }
            }
            if (m == CLIMB) {
                tabIndex = index;
                tabNext = tabNext && index == nx;
            }
            if (m == LIST && _mode != LIST) {
                first = initialFirst(rc.done(pos), rc.count());
            }
        }
        _mode = m;
        return m;
    }

    // The rider chose a screen. ROUTE closes the hand-opened view and dismisses the auto window the rider is in.
    function go(target as Number) as Void {
        if (target == ROUTE) {
            if (_focus >= 0) {
                dismissed = _focus;
            }
            want = ROUTE;
            picked = -1;
        } else if (target == LIST) {
            want = LIST;
        } else {   // CLIMB: the current / next climb; OPEN: that, or the list between climbs
            want = (target == OPEN && _focus < 0) ? LIST : CLIMB;
            picked = -1;
        }
    }

    // A row of the list was tapped: show that climb.
    function pick(i as Number) as Void {
        want = CLIMB;
        picked = i;
    }

    function page(dir as Number, count as Number) as Void {
        first = pageFirst(first, count, dir);
    }

    function mode() as Number {
        return _mode;
    }
}
