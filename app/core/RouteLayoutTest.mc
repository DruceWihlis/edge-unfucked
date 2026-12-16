import Toybox.Lang;
import Toybox.Test;

// RouteLayout.spread: equal gaps between the blocks and above the status row, nothing overlaps.
(:test)
function testSpreadEqualGaps(logger as Test.Logger) as Boolean {
    var h = [305, 153, 94] as Array<Number>;
    var t = RouteLayout.spread(17, 735, h);
    Test.assertEqualMessage(t[0], 17, "first block at the top");
    var g1 = t[1] - (t[0] + h[0]);
    var g2 = t[2] - (t[1] + h[1]);
    var g3 = 735 - (t[2] + h[2]);
    Test.assertMessage(g1 >= 0 && g2 >= 0 && g3 >= 0, "no overlap");
    Test.assertMessage((g1 - g3).abs() <= 1 && (g2 - g3).abs() <= 1 && (g1 - g2).abs() <= 1, "gaps equal within 1 px");
    Test.assertEqualMessage(g1 + g2 + g3, 735 - 17 - 552, "all free space used");
    return true;
}

(:test)
function testRouteTops(logger as Test.Logger) as Boolean {
    var a = RouteLayout.tops(true, RouteLayout.TOGO_H);
    var b = RouteLayout.tops(false, RouteLayout.TOGO_H);
    Test.assertEqualMessage(a.size(), 3, "surface: three blocks");
    Test.assertEqualMessage(b.size(), 2, "no surface: two blocks");
    Test.assertEqualMessage(a[0], 17, "profile at y 17");
    Test.assertEqualMessage(RouteLayout.lineBase(true) - RouteLayout.lineBase(false), 260 + 29 - 360 - 13, "band + shorter profile");
    Test.assertMessage(735 - (b[1] + RouteLayout.TOGO_H) >= 0, "no surface: fits");
    Test.assertEqualMessage(RouteLayout.profileH(false), 360, "no surface: taller profile");
    var small = RouteLayout.tops(true, RouteLayout.TOGO_H - 17);
    Test.assertMessage(small[1] != a[1] || small[2] != a[2], "a shorter block moves the blocks");
    var one = RouteLayout.spread(24, 735, [100] as Array<Number>);
    Test.assertEqualMessage(one[0], 24, "one block stays at the top");
    return true;
}

(:test)
function testRouteTopsBare(logger as Test.Logger) as Boolean {
    var t = RouteLayout.topsBare(RouteLayout.TOGO_H);
    var g1 = t[0] - 17;
    var g2 = t[1] - (t[0] + RouteLayout.LINE_H);
    var g3 = 735 - (t[1] + RouteLayout.TOGO_H);
    Test.assertMessage(g1 + g2 + g3 == 735 - 17 - RouteLayout.LINE_H - RouteLayout.TOGO_H, "all free space used");
    Test.assertMessage(g1 == 0 && g3 - g2 >= 0 && g3 - g2 <= 1, "hint at the top, equal gaps below each block (rule 11a)");
    Test.assertMessage(Steps.bare(Steps.VIEW_NOPROFILE) && Steps.bare(Steps.VIEW_ADD_BAR), "course without data: one hint line, no bar");
    Test.assertMessage(!Steps.bare(Steps.VIEW_STEPS) && !Steps.bare(Steps.VIEW_NOROUTE) && !Steps.bare(Steps.VIEW_ADD)
                       && !Steps.bare(Steps.VIEW_MATCHLINE) && !Steps.bare(Steps.VIEW_SETUP), "the other views keep their content");
    return true;
}
