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

(:test)
function testClimbLayouts(logger as Test.Logger) as Boolean {
    var c = RouteLayout.climbTops(76);
    var h = [RouteLayout.HDR_H, RouteLayout.CLIMB_PROFILE_H + RouteLayout.CLIMB_LINE_GAP + RouteLayout.LINE_H, RouteLayout.halvesH(76), RouteLayout.GRADE_H] as Array<Number>;
    var g1 = c[1] - (c[0] + h[0]);
    var g2 = c[2] - (c[1] + h[1]);
    var g4 = c[3] - (c[2] + h[2]);
    var g3 = RouteLayout.STATUS_TOP - (c[3] + h[3]);
    Test.assertMessage(g1 >= 16 && (g1 - g3).abs() <= 1 && (g2 - g3).abs() <= 1 && (g4 - g3).abs() <= 1, "climb screen: equal gaps");
    Test.assertEqualMessage(c[0], 16, "header at the top");
    var l = RouteLayout.listTops(6, true);
    Test.assertEqualMessage(l.size(), 4, "list with a pager: four blocks");
    var a = l[1] - (l[0] + RouteLayout.HDR_H);
    var b = l[2] - (l[1] + RouteLayout.STRIP_H);
    var d = l[3] - (l[2] + RouteLayout.tableH(6));
    var e = RouteLayout.STATUS_TOP - (l[3] + RouteLayout.PAGER_H);
    Test.assertMessage(a >= 16 && (a - e).abs() <= 1 && (b - e).abs() <= 1 && (d - e).abs() <= 1, "list: equal gaps");
    Test.assertEqualMessage(RouteLayout.listTops(4, false).size(), 3, "no pager: three blocks");
    Test.assertEqualMessage(RouteLayout.rowTop(100, 2) - RouteLayout.rowTop(100, 1), 70, "row pitch");
    Test.assertMessage(RouteLayout.pillHit(82, 34) && RouteLayout.pillHit(2, 2) && RouteLayout.pillHit(160, 60), "pill zone incl. the margin");
    Test.assertMessage(!RouteLayout.pillHit(170, 34) && !RouteLayout.pillHit(82, 80), "outside the pill zone");
    Test.assertEqualMessage(RouteLayout.tabHit(30, 34), 0, "tab ROUTE");
    Test.assertEqualMessage(RouteLayout.tabHit(130, 34), 1, "tab CLIMB");
    Test.assertEqualMessage(RouteLayout.tabHit(340, 60), 2, "tab ALL, grown vertically");
    Test.assertEqualMessage(RouteLayout.tabHit(350, 34), -1, "right of the bar");
    Test.assertEqualMessage(RouteLayout.tabHit(130, 70), -1, "below the bar");
    var tt = RouteLayout.listTops(6, true)[2];
    Test.assertEqualMessage(RouteLayout.rowAt(RouteLayout.rowTop(tt, 0) + 10, tt, 6), 0, "row 0");
    Test.assertEqualMessage(RouteLayout.rowAt(RouteLayout.rowTop(tt, 5) + 40, tt, 6), 5, "row 5");
    Test.assertEqualMessage(RouteLayout.rowAt(RouteLayout.rowTop(tt, 3) - 15, tt, 6), 2, "the gap above row 3 is row 2's");
    Test.assertEqualMessage(RouteLayout.rowAt(tt + 5, tt, 6), -1, "column heads");
    Test.assertEqualMessage(RouteLayout.rowAt(RouteLayout.rowTop(tt, 3) + 10, tt, 3), -1, "below the last row of a short page");
    Test.assertEqualMessage(RouteLayout.pagerHit(80, 680, 660), 0, "UP");
    Test.assertEqualMessage(RouteLayout.pagerHit(380, 680, 660), 1, "DOWN");
    Test.assertEqualMessage(RouteLayout.pagerHit(240, 680, 660), -1, "between");
    return true;
}
