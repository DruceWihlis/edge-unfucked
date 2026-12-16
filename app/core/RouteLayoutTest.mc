import Toybox.Lang;
import Toybox.Test;

// RouteLayout: the four combinations of the two optional blocks.
(:test)
function testRouteLayoutNumbers(logger as Test.Logger) as Boolean {
    var all = new RouteLayout(true, true);
    Test.assertEqualMessage(all.profileH(), 210, "both shown: the design profile");
    Test.assertEqualMessage(all.dy(RouteLayout.B_LINE), 0, "both shown: line stays");
    Test.assertEqualMessage(all.dy(RouteLayout.B_TOGO), 0, "both shown: to go stays");
    Test.assertEqualMessage(all.dy(RouteLayout.B_RIDING), 0, "both shown: riding stays");
    var noRide = new RouteLayout(false, true);
    Test.assertEqualMessage(noRide.profileH(), 210 + 167, "no riding: profile + 167");
    Test.assertEqualMessage(noRide.dy(RouteLayout.B_TOGO), 167, "no riding: to go takes the riding slot (note at 613)");
    Test.assertEqualMessage(noRide.dy(RouteLayout.B_DAYLIGHT), 0, "no riding: daylight stays");
    var noDay = new RouteLayout(true, false);
    Test.assertEqualMessage(noDay.profileH(), 210 + 89, "no daylight: profile + 89");
    Test.assertEqualMessage(noDay.dy(RouteLayout.B_RIDING), 89, "no daylight: riding takes the daylight slot (note at 702)");
    Test.assertEqualMessage(noDay.dy(RouteLayout.B_TOGO), 89, "no daylight: to go follows");
    var none = new RouteLayout(false, false);
    Test.assertEqualMessage(none.profileH(), 210 + 167 + 89, "both hidden: profile gets both heights");
    Test.assertEqualMessage(none.dy(RouteLayout.B_TOGO), 256, "both hidden: to go note lands on 702");
    Test.assertEqualMessage(446 + none.dy(RouteLayout.B_TOGO), RouteLayout.DAYLIGHT_END, "both hidden: last block ends where daylight ended");
    return true;
}

(:test)
function testRouteLayoutNoOverlap(logger as Test.Logger) as Boolean {
    for (var m = 0; m < 4; m++) {
        var l = new RouteLayout((m & 1) == 0, (m & 2) == 0);
        var prevBottom = -1000;
        var prevB = -1;
        for (var b = 0; b < 6; b++) {
            if (!l.shown(b)) {
                continue;
            }
            Test.assertMessage(l.top(b) < l.bottom(b), "block " + b + " has a size");
            Test.assertMessage(l.top(b) >= prevBottom, "case " + m + ": block " + b + " overlaps block " + prevB);
            if (b == RouteLayout.B_PROFILE) {
                Test.assertEqualMessage(l.top(b), 18, "profile top is fixed");
            }
            prevBottom = l.bottom(b);
            prevB = b;
        }
        Test.assertEqualMessage(l.top(RouteLayout.B_STATUS), 728, "case " + m + ": status row fixed");
        Test.assertEqualMessage(l.bottom(RouteLayout.B_STATUS), 768, "case " + m + ": status row bottom fixed");
        Test.assertEqualMessage(l.top(RouteLayout.B_DAYLIGHT), 646, "case " + m + ": daylight block fixed");
    }
    return true;
}

(:test)
function testRouteLayoutGrowth(logger as Test.Logger) as Boolean {
    var base = new RouteLayout(true, true);
    for (var m = 1; m < 4; m++) {
        var l = new RouteLayout((m & 1) == 0, (m & 2) == 0);
        var freed = (l.showRiding ? 0 : 167) + (l.showDaylight ? 0 : 89);
        Test.assertEqualMessage(l.profileH() - base.profileH(), freed, "case " + m + ": profile grows by the freed height");
        Test.assertEqualMessage(l.bottom(RouteLayout.B_PROFILE) + (RouteLayout.BLOCK_TOP[RouteLayout.B_LINE] - 228),
                                l.top(RouteLayout.B_LINE), "case " + m + ": the grey line keeps its distance to the profile");
        Test.assertEqualMessage(l.profileRect()[3], l.profileH(), "tap area = profile");
        // the last block above the status row / daylight block ends where the slot above it ended in the design
        var last = l.showRiding ? RouteLayout.B_RIDING : RouteLayout.B_TOGO;
        if (l.showDaylight) {
            var gapBase = base.top(RouteLayout.B_DAYLIGHT) - base.bottom(RouteLayout.B_RIDING);
            Test.assertEqualMessage(l.top(RouteLayout.B_DAYLIGHT) - l.bottom(last), gapBase, "case " + m + ": gap to daylight is the design gap");
        } else {
            Test.assertEqualMessage(l.bottom(last), base.bottom(RouteLayout.B_DAYLIGHT), "case " + m + ": last block ends where the daylight block ended");
        }
    }
    return true;
}
