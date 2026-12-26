import Toybox.Lang;
import Toybox.Test;

// ClimbNav on the golden climbs: climb 0 = 3200..5300, climb 1 = 12800..16800.
(:test)
function testClimbNavWindow(logger as Test.Logger) as Boolean {
    var rc = RouteClimbs.parse(GOLDEN_CLIMBS) as RouteClimbs;
    Test.assertEqualMessage(ClimbNav.windowAt(rc, 2899, -1), -1, "before the approach");
    Test.assertEqualMessage(ClimbNav.windowAt(rc, 2900, -1), 0, "300 m before the start");
    Test.assertEqualMessage(ClimbNav.windowAt(rc, 4000, -1), 0, "on the climb");
    Test.assertEqualMessage(ClimbNav.windowAt(rc, 5299, -1), 0, "just under the top");
    Test.assertEqualMessage(ClimbNav.windowAt(rc, 5300, -1), -1, "at the top: back to the route");
    Test.assertEqualMessage(ClimbNav.windowAt(rc, 4000, 0), -1, "dismissed climb");
    Test.assertEqualMessage(ClimbNav.windowAt(rc, 12600, -1), 1, "second approach");
    return true;
}

(:test)
function testClimbNavAuto(logger as Test.Logger) as Boolean {
    var rc = RouteClimbs.parse(GOLDEN_CLIMBS) as RouteClimbs;
    var n = new ClimbNav();
    Test.assertEqualMessage(n.resolve(rc, 1000, false, false), ClimbNav.ROUTE, "far from a climb");
    Test.assertEqualMessage(n.resolve(rc, 3000, false, false), ClimbNav.CLIMB, "approach");
    Test.assertEqualMessage(n.index, 0, "climb 0");
    Test.assertEqualMessage(n.resolve(rc, 3000, false, true), ClimbNav.ROUTE, "no auto-switch off route");
    Test.assertEqualMessage(n.resolve(rc, 3000, true, false), ClimbNav.ROUTE, "no auto-switch before the start");
    Test.assertEqualMessage(n.resolve(rc, 3000, false, false), ClimbNav.CLIMB, "back on route");
    n.go(ClimbNav.ROUTE);
    Test.assertEqualMessage(n.resolve(rc, 3500, false, false), ClimbNav.ROUTE, "dismissed for this climb");
    Test.assertEqualMessage(n.resolve(rc, 12800, false, false), ClimbNav.CLIMB, "the next climb comes up again");
    Test.assertEqualMessage(n.index, 1, "climb 1");
    Test.assertEqualMessage(n.resolve(null, 3500, false, false), ClimbNav.ROUTE, "no climbs data");
    var none = RouteClimbs.parse("c1;50;") as RouteClimbs;
    Test.assertEqualMessage(n.resolve(none, 3500, false, false), ClimbNav.ROUTE, "empty list");
    n.go(ClimbNav.LIST);
    Test.assertEqualMessage(n.resolve(none, 3500, false, false), ClimbNav.ROUTE, "empty list: nothing to open");
    return true;
}

(:test)
function testClimbNavManual(logger as Test.Logger) as Boolean {
    var rc = RouteClimbs.parse(GOLDEN_CLIMBS) as RouteClimbs;
    var n = new ClimbNav();
    n.resolve(rc, 1000, false, false);
    n.go(ClimbNav.LIST);
    Test.assertEqualMessage(n.resolve(rc, 1000, false, false), ClimbNav.LIST, "the middle tab: the list");
    Test.assertEqualMessage(n.resolve(rc, 3000, false, false), ClimbNav.LIST, "stays on the list when a climb comes");
    n.go(ClimbNav.ROUTE);
    n.resolve(rc, 3000, false, false);
    n.go(ClimbNav.CLIMB);
    Test.assertEqualMessage(n.resolve(rc, 4000, false, false), ClimbNav.CLIMB, "the right tab on a climb: its screen");
    Test.assertEqualMessage(n.index, 0, "the climb ridden");
    Test.assertEqualMessage(n.resolve(rc, 8000, false, false), ClimbNav.ROUTE, "over its top: the route again");
    n.go(ClimbNav.CLIMB);
    Test.assertEqualMessage(n.resolve(rc, 8000, false, false), ClimbNav.CLIMB, "opened between climbs: stays");
    Test.assertEqualMessage(n.index, 1, "between climbs: the next one");
    Test.assertEqualMessage(n.tabIndex, 1, "the tab says #2 between climbs");
    Test.assertEqualMessage(n.resolve(rc, 17000, false, true), ClimbNav.CLIMB, "also off route; all behind: the last");
    Test.assertEqualMessage(n.tabIndex, 1, "#2 when everything is behind");
    n.go(ClimbNav.LIST);
    Test.assertEqualMessage(n.resolve(rc, 4000, false, false), ClimbNav.LIST, "the list on a climb, by hand");
    Test.assertEqualMessage(n.tabIndex, 0, "the tab names the climb ridden");
    n.go(ClimbNav.ROUTE);
    Test.assertEqualMessage(n.resolve(rc, 4000, false, false), ClimbNav.ROUTE, "ROUTE in the window: dismissed");
    return true;
}

(:test)
function testClimbNavPick(logger as Test.Logger) as Boolean {
    var rc = RouteClimbs.parse(GOLDEN_CLIMBS) as RouteClimbs;
    var n = new ClimbNav();
    n.go(ClimbNav.LIST);
    n.resolve(rc, 1000, false, false);
    n.pick(1);
    Test.assertEqualMessage(n.resolve(rc, 1000, false, false), ClimbNav.CLIMB, "a row opens the climb screen");
    Test.assertEqualMessage(n.index, 1, "the picked climb");
    Test.assertEqualMessage(n.tabIndex, 1, "#2 for a picked climb");
    Test.assertEqualMessage(n.resolve(rc, 4000, false, false), ClimbNav.CLIMB, "stays on the picked climb while riding another");
    Test.assertEqualMessage(n.index, 1, "still the picked one");
    n.go(ClimbNav.CLIMB);
    n.resolve(rc, 4000, false, false);
    Test.assertEqualMessage(n.index, 0, "the CLIMB tab: the climb ridden");
    n.go(ClimbNav.LIST);
    Test.assertEqualMessage(n.resolve(rc, 4000, false, false), ClimbNav.LIST, "ALL tab");
    return true;
}

(:test)
function testClimbNavPaging(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(ClimbNav.initialFirst(0, 10), 0, "nothing done");
    Test.assertEqualMessage(ClimbNav.initialFirst(3, 10), 2, "done - 1");
    Test.assertEqualMessage(ClimbNav.initialFirst(9, 10), 6, "kept inside the list");
    Test.assertEqualMessage(ClimbNav.initialFirst(5, 4), 0, "short list");
    Test.assertEqualMessage(ClimbNav.pageFirst(3, 10, 1), 6, "down: the last page is full");
    Test.assertEqualMessage(ClimbNav.pageFirst(3, 10, -1), 0, "up");
    Test.assertEqualMessage(ClimbNav.pageFirst(0, 14, 1), 4, "a whole page");
    Test.assertEqualMessage(ClimbNav.pageFirst(0, 4, 1), 0, "one page: no move");
    Test.assertMessage(!ClimbNav.canUp(0) && ClimbNav.canUp(1), "up at the top");
    Test.assertMessage(ClimbNav.canDown(1, 10) && !ClimbNav.canDown(6, 10) && !ClimbNav.canDown(0, 4), "down at the end");
    Test.assertEqualMessage(ClimbNav.rows(4, 10), 4, "full page");
    Test.assertEqualMessage(ClimbNav.rows(8, 10), 2, "short page");
    var rc = RouteClimbs.parse(GOLDEN_CLIMBS) as RouteClimbs;
    var n = new ClimbNav();
    n.go(ClimbNav.LIST);
    n.resolve(rc, 17000, false, false);
    Test.assertEqualMessage(n.first, 0, "opens at the start page");
    Test.assertEqualMessage(ClimbNav.gradeIdx(1.9), 0, "green");
    Test.assertEqualMessage(ClimbNav.gradeIdx(4.9), 1, "lime");
    Test.assertEqualMessage(ClimbNav.gradeIdx(5.0), 2, "yellow");
    Test.assertEqualMessage(ClimbNav.gradeIdx(8.0), 3, "orange");
    Test.assertEqualMessage(ClimbNav.gradeIdx(15.0), 4, "15 %: red");
    Test.assertEqualMessage(ClimbNav.gradeIdx(18.0), 5, "pink");
    Test.assertEqualMessage(ClimbNav.gradeIdx(25.0), 5, "25 %: pink");
    return true;
}

// The top ends the live screen, opened by itself or by hand; GPS noise there does not bring it back.
(:test)
function testClimbNavTop(logger as Test.Logger) as Boolean {
    var rc = RouteClimbs.parse(GOLDEN_CLIMBS) as RouteClimbs;
    var n = new ClimbNav();
    Test.assertEqualMessage(n.resolve(rc, 5290, false, false), ClimbNav.CLIMB, "near the top");
    Test.assertEqualMessage(n.resolve(rc, 5300, false, false), ClimbNav.ROUTE, "the top");
    Test.assertEqualMessage(n.resolve(rc, 5270, false, false), ClimbNav.ROUTE, "a few metres back: stays done");
    Test.assertMessage(n.isDone(rc, 0) && !n.isLive(rc, 0), "done");
    Test.assertEqualMessage(n.resolve(rc, 5200, false, false), ClimbNav.CLIMB, "really turned back: live again");
    n.go(ClimbNav.ROUTE);
    n.resolve(rc, 5200, false, false);
    n.go(ClimbNav.CLIMB);
    Test.assertEqualMessage(n.resolve(rc, 5250, false, false), ClimbNav.CLIMB, "opened by hand while riding it");
    Test.assertEqualMessage(n.resolve(rc, 5310, false, false), ClimbNav.ROUTE, "closed at the top too");
    Test.assertEqualMessage(n.resolve(rc, 5250, false, false), ClimbNav.ROUTE, "and not reopened by noise");
    n.pick(0);
    Test.assertEqualMessage(n.resolve(rc, 5400, false, false), ClimbNav.CLIMB, "a done climb can be looked at");
    Test.assertEqualMessage(n.resolve(rc, 6000, false, false), ClimbNav.CLIMB, "and stays");
    Test.assertMessage(n.isDone(rc, 0) && !n.isDone(rc, 1) && !n.isLive(rc, 1), "one done, one ahead");
    n.go(ClimbNav.ROUTE);
    Test.assertEqualMessage(n.resolve(rc, 12500, false, false), ClimbNav.CLIMB, "the next approach opens as usual");
    Test.assertEqualMessage(n.index, 1, "climb 1");
    return true;
}

// The table of design-principles 20b.
(:test)
function testClimbColour(logger as Test.Logger) as Boolean {
    var gain = [114, 120, 80, 180, 374, 666, 800, 1120] as Array<Number>;
    var avg = [19.0, 11.0, 3.0, 6.0, 6.0, 7.4, 4.0, 8.1] as Array<Float>;
    var col = [5, 3, 1, 2, 3, 4, 4, 5] as Array<Number>;   // pink, orange, lime, yellow, orange, red, red, pink
    for (var i = 0; i < gain.size(); i++) {
        Test.assertEqualMessage(ClimbNav.climbIdx(gain[i], avg[i]), col[i], "row " + i);
    }
    Test.assertEqualMessage(ClimbNav.climbIdx(80, 1.9), 0, "8000 is not above 8000");
    Test.assertEqualMessage(ClimbNav.climbIdx(81, 1.9), 1, "above it");
    Test.assertEqualMessage(ClimbNav.climbIdx(801, 1.9), 5, "above 80000");
    return true;
}
