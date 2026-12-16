import Toybox.Lang;
import Toybox.Test;

// RouteLayout: the four combinations of the two optional blocks. The profile never changes; the freed height is shared
// equally between the gaps around the blocks that are left.
(:test)
function testRouteLayoutNumbers(logger as Test.Logger) as Boolean {
    var all = new RouteLayout(true, true);
    Test.assertEqualMessage(all.dy(RouteLayout.B_TOGO), 0, "both shown: to go stays");
    Test.assertEqualMessage(all.dy(RouteLayout.B_RIDING), 0, "both shown: riding stays");
    Test.assertEqualMessage(all.dy(RouteLayout.B_DAYLIGHT), 0, "both shown: daylight stays");
    var noRide = new RouteLayout(false, true);     // 167 freed, 3 gaps: 56 + 56 + 55
    Test.assertEqualMessage(noRide.dy(RouteLayout.B_TOGO), 56, "no riding: to go");
    Test.assertEqualMessage(noRide.dy(RouteLayout.B_DAYLIGHT), 56 + 56 - 167, "no riding: daylight moves up");
    var noDay = new RouteLayout(true, false);      // 89 freed, 3 gaps: 30 + 30 + 29
    Test.assertEqualMessage(noDay.dy(RouteLayout.B_TOGO), 30, "no daylight: to go");
    Test.assertEqualMessage(noDay.dy(RouteLayout.B_RIDING), 60, "no daylight: riding");
    var none = new RouteLayout(false, false);      // 256 freed, 2 gaps: 128 + 128
    Test.assertEqualMessage(none.dy(RouteLayout.B_TOGO), 128, "both hidden: to go in the middle");
    return true;
}

(:test)
function testRouteLayoutFixedAndEven(logger as Test.Logger) as Boolean {
    var base = new RouteLayout(true, true);
    for (var m = 0; m < 4; m++) {
        var l = new RouteLayout((m & 1) == 0, (m & 2) == 0);
        Test.assertEqualMessage(l.profileH(), 210, "case " + m + ": profile height fixed");
        Test.assertEqualMessage(l.top(RouteLayout.B_PROFILE), 18, "case " + m + ": profile top fixed");
        Test.assertEqualMessage(l.dy(RouteLayout.B_LINE), 0, "case " + m + ": grey line fixed");
        Test.assertEqualMessage(l.top(RouteLayout.B_STATUS), 728, "case " + m + ": status row fixed");
        Test.assertEqualMessage(l.profileRect()[3], 210, "case " + m + ": tap area = profile");
        // gaps between consecutive shown blocks from the grey line to the status row: each is its design gap plus
        // the same extra (within 1 px), and nothing overlaps
        var minExtra = 10000;
        var maxExtra = -10000;
        var prev = RouteLayout.B_LINE;
        for (var b = RouteLayout.B_TOGO; b <= RouteLayout.B_STATUS; b++) {
            if (!l.shown(b)) {
                continue;
            }
            Test.assertMessage(l.top(b) >= l.bottom(prev), "case " + m + ": block " + b + " overlaps " + prev);
            var designGap = base.top(b) - base.bottom(b - 1);   // gap above b in the full design
            var extra = (l.top(b) - l.bottom(prev)) - designGap;
            minExtra = (extra < minExtra) ? extra : minExtra;
            maxExtra = (extra > maxExtra) ? extra : maxExtra;
            prev = b;
        }
        Test.assertMessage(maxExtra - minExtra <= 1, "case " + m + ": extra space shared evenly");
    }
    return true;
}
