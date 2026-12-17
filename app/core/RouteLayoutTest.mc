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
function testClimbLayouts(logger as Test.Logger) as Boolean {
    var c = RouteLayout.climbTops(76);
    var h = [RouteLayout.HDR_H, RouteLayout.CLIMB_PROFILE_H + RouteLayout.CLIMB_LINE_GAP + RouteLayout.LINE_H, RouteLayout.halvesH(76), RouteLayout.GRADE_H] as Array<Number>;
    var g1 = c[1] - (c[0] + h[0]);
    var g2 = c[2] - (c[1] + h[1]);
    var g4 = c[3] - (c[2] + h[2]);
    var g3 = RouteLayout.STATUS_TOP - (c[3] + h[3]);
    Test.assertMessage(g1 >= 16 && (g1 - g3).abs() <= 1 && (g2 - g3).abs() <= 1 && (g4 - g3).abs() <= 1, "climb screen: equal gaps");
    Test.assertEqualMessage(c[0], 24, "header at the top (24 px, like the Off route pill)");
    var l = RouteLayout.listTops(6, true);
    Test.assertEqualMessage(l.size(), 4, "list with a pager: four blocks");
    var a = l[1] - (l[0] + RouteLayout.HDR_H);
    var b = l[2] - (l[1] + RouteLayout.STRIP_H);
    var d = l[3] - (l[2] + RouteLayout.tableH(6));
    var e = RouteLayout.STATUS_TOP - (l[3] + RouteLayout.PAGER_H);
    Test.assertMessage(a >= 16 && (a - e).abs() <= 1 && (b - e).abs() <= 1 && (d - e).abs() <= 1, "list: equal gaps");
    Test.assertEqualMessage(RouteLayout.listTops(4, false).size(), 3, "no pager: three blocks");
    // fewer rows: same gaps as a full page, the free height goes into the strip (capped)
    var f3 = RouteLayout.listTops(3, false);
    var s3 = RouteLayout.stripH(3, false);
    Test.assertMessage(s3 > RouteLayout.STRIP_H && s3 <= RouteLayout.STRIP_MAX, "3 rows: taller strip, capped");
    Test.assertMessage(f3[2] - (f3[1] + s3) >= RouteLayout.listGap(), "3 rows: gaps at least a full page's (the strip is capped, the rest is shared equally)");
    Test.assertEqualMessage(RouteLayout.stripH(6, true), RouteLayout.STRIP_H, "pager: strip stays");
    var p4 = RouteLayout.listTops(4, true);
    Test.assertEqualMessage(p4[3], l[3], "last page with fewer rows: the pager does not move");
    Test.assertEqualMessage(p4[2], l[2], "... nor the table");
    var f6 = RouteLayout.listTops(6, false);
    Test.assertMessage(RouteLayout.stripH(6, false) >= RouteLayout.STRIP_H && f6[0] == 24, "6 rows without a pager fit");
    var e3 = RouteLayout.STATUS_TOP - (f3[2] + RouteLayout.tableH(3));
    var a3 = f3[1] - (f3[0] + RouteLayout.HDR_H);
    Test.assertMessage((e3 - a3).abs() <= 1 && (f3[2] - (f3[1] + s3) - a3).abs() <= 1, "3 rows: equal gaps (rule 11a)");
    Test.assertEqualMessage(RouteLayout.rowTop(100, 2) - RouteLayout.rowTop(100, 1), 70, "row pitch");
    Test.assertMessage(RouteLayout.pillHit(90, 41) && RouteLayout.pillHit(8, 8) && RouteLayout.pillHit(170, 70), "pill zone incl. the margin");
    Test.assertMessage(!RouteLayout.pillHit(180, 41) && !RouteLayout.pillHit(90, 90), "outside the pill zone");
    RouteLayout.tabWs[0] = 80;
    RouteLayout.tabWs[1] = 120;
    RouteLayout.tabWs[2] = 72;
    var x0 = RouteLayout.PILL_X;
    Test.assertEqualMessage(RouteLayout.tabHit(x0 + 5, 41), 0, "tab ROUTE");
    Test.assertEqualMessage(RouteLayout.tabHit(x0 + 79, 41), 0, "last pixel of ROUTE");
    Test.assertEqualMessage(RouteLayout.tabHit(x0 + 80, 41), 1, "tab n CLIMBS");
    Test.assertEqualMessage(RouteLayout.tabHit(x0 + 250, 66), 2, "tab #k, grown vertically");
    Test.assertEqualMessage(RouteLayout.tabHit(x0 + 272, 41), -1, "right of the bar");
    Test.assertEqualMessage(RouteLayout.tabHit(x0 + 5, 80), -1, "below the bar");
    Test.assertEqualMessage(RouteLayout.tabHit(x0 - 1, 41), -1, "left of the bar");
    Test.assertMessage(RouteLayout.tabSegW(10) == 72 && RouteLayout.tabSegW(100) == 128, "segment = text + 28, at least 72");
    Test.assertMessage(RouteLayout.tabPos(ClimbNav.ROUTE) == 0 && RouteLayout.tabPos(ClimbNav.LIST) == 1 && RouteLayout.tabPos(ClimbNav.CLIMB) == 2,
                       "ROUTE | n CLIMBS | #k");
    Test.assertMessage(RouteLayout.tabMode(0) == ClimbNav.ROUTE && RouteLayout.tabMode(1) == ClimbNav.LIST && RouteLayout.tabMode(2) == ClimbNav.CLIMB,
                       "position back to mode");
    Test.assertEqualMessage(ClimbHeader.tap(ClimbNav.CLIMB, x0 + 100, 41), ClimbNav.LIST, "tap on the middle tab from CLIMB: the list");
    Test.assertEqualMessage(ClimbHeader.tap(ClimbNav.LIST, x0 + 100, 41), -1, "tap on the current tab: nothing");
    Test.assertEqualMessage(ClimbHeader.tap(ClimbNav.LIST, x0 + 250, 41), ClimbNav.CLIMB, "tap on #k from the list");
    Test.assertEqualMessage(RouteLayout.pagerX(0), RouteLayout.PILL_X, "pagers use the same left edge");
    Test.assertEqualMessage(RouteLayout.pagerX(1) + RouteLayout.PILL_W, 456, "DOWN ends on the safe line");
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
