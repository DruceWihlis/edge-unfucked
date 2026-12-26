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
    Test.assertEqualMessage(a[0], RouteLayout.PROFILE_TOP, "profile at the top of the shared box");
    Test.assertEqualMessage(RouteLayout.lineBase(true) - RouteLayout.lineBase(false), 29 - 13, "the band is the only difference");
    Test.assertMessage(735 - (b[1] + RouteLayout.TOGO_H) >= 0, "no surface: fits");
    Test.assertEqualMessage(b[0], a[0], "no surface: same box");
    // no jump between the tabs: the graphic of all three screens starts at the same y (its height is the one PROFILE_H)
    Test.assertEqualMessage(RouteLayout.listTops(3, false, false, false)[1], a[0], "list, few climbs: same box");
    Test.assertEqualMessage(RouteLayout.listTops(4, true, false, false)[1], a[0], "list with a pager: same box");
    Test.assertEqualMessage(RouteLayout.climbTops(76, false)[1], a[0], "climb: same box");
    Test.assertEqualMessage(RouteLayout.climbTopsAhead(51, false)[1], a[0], "climb not ridden: same box");
    var small = RouteLayout.tops(true, RouteLayout.TOGO_H - 17);
    Test.assertMessage(small[1] != a[1] || small[2] != a[2], "a shorter block moves the blocks");
    var one = RouteLayout.spread(24, 735, [100] as Array<Number>);
    Test.assertEqualMessage(one[0], 24, "one block stays at the top");
    return true;
}

(:test)
function testClimbLayouts(logger as Test.Logger) as Boolean {
    var c = RouteLayout.climbTops(76, false);
    var h = [RouteLayout.HDR_H, RouteLayout.stripH(false), RouteLayout.halvesH(76) + RouteLayout.HALVES_NOTE_H, RouteLayout.GRADE_H] as Array<Number>;
    var g2 = c[2] - (c[1] + h[1]);
    var g4 = c[3] - (c[2] + h[2]);
    var g3 = RouteLayout.STATUS_TOP - (c[3] + h[3]);
    Test.assertMessage(g2 > 16 && (g2 - g3).abs() <= 1 && (g4 - g3).abs() <= 1, "climb screen: equal gaps");
    Test.assertEqualMessage(c[0], RouteLayout.HDR_TOP, "header at the top");
    Test.assertMessage(RouteLayout.HDR_TOP + RouteLayout.HDR_H < RouteLayout.PROFILE_TOP, "the bar ends above the graphic");
    var l = RouteLayout.listTops(4, true, false, false);
    Test.assertEqualMessage(l.size(), 4, "list with a pager: four blocks");
    var b = l[2] - (l[1] + RouteLayout.PROFILE_H);
    var d = l[3] - (l[2] + RouteLayout.tableH(4));
    var e = RouteLayout.STATUS_TOP - (l[3] + RouteLayout.PAGER_H);
    Test.assertMessage(b > 16 && (b - e).abs() <= 1 && (d - e).abs() <= 1, "list: equal gaps");
    Test.assertEqualMessage(RouteLayout.ROWS_PAGE, ClimbNav.ROWS, "layout and paging agree on a page");
    var l2 = RouteLayout.listTops(2, true, false, false);
    Test.assertMessage(l2[2] == l[2] && l2[3] == l[3], "last page with fewer rows: table and pager do not move");
    for (var n = 1; n <= 4; n++) {
        var f = RouteLayout.listTops(n, false, false, false);
        Test.assertEqualMessage(f.size(), 3, "no pager: three blocks");
        var fb = f[2] - (f[1] + RouteLayout.PROFILE_H);
        var fe = RouteLayout.STATUS_TOP - (f[2] + RouteLayout.tableH(n));
        Test.assertMessage(fb > 16 && (fb - fe).abs() <= 1, "no pager: equal gaps (rule 11a)");
    }
    Test.assertEqualMessage(RouteLayout.rowTop(100, 2) - RouteLayout.rowTop(100, 1), 66, "row pitch");
    Test.assertEqualMessage(RouteLayout.tabHit(0, 0), 0, "ROUTE reaches the corner of the screen");
    Test.assertEqualMessage(RouteLayout.tabHit(167, 41), 0, "last pixel of ROUTE");
    Test.assertEqualMessage(RouteLayout.tabHit(168, 41), 1, "n CLIMBS");
    Test.assertEqualMessage(RouteLayout.tabHit(311, RouteLayout.PROFILE_TOP - 1), 1, "last pixel of n CLIMBS, down to the graphic");
    Test.assertEqualMessage(RouteLayout.tabHit(312, 20), 2, "#k");
    Test.assertEqualMessage(RouteLayout.tabHit(479, 41), 2, "#k reaches the screen edge");
    Test.assertEqualMessage(RouteLayout.tabHit(100, RouteLayout.PROFILE_TOP), -1, "on the graphic");
    Test.assertEqualMessage(RouteLayout.tabHit(100, -1), -1, "above the screen");
    Test.assertMessage(RouteLayout.tabPos(ClimbNav.ROUTE) == 0 && RouteLayout.tabPos(ClimbNav.LIST) == 1 && RouteLayout.tabPos(ClimbNav.CLIMB) == 2,
                       "ROUTE | n CLIMBS | #k");
    Test.assertMessage(RouteLayout.tabMode(0) == ClimbNav.ROUTE && RouteLayout.tabMode(1) == ClimbNav.LIST && RouteLayout.tabMode(2) == ClimbNav.CLIMB,
                       "position back to mode");
    Test.assertEqualMessage(ClimbHeader.tap(ClimbNav.CLIMB, 240, 41), ClimbNav.LIST, "tap on the middle tab from CLIMB: the list");
    Test.assertEqualMessage(ClimbHeader.tap(ClimbNav.ROUTE, 240, 41), ClimbNav.LIST, "from ROUTE: the middle tab opens the list");
    Test.assertEqualMessage(ClimbHeader.tap(ClimbNav.ROUTE, 400, 41), ClimbNav.CLIMB, "from ROUTE: the right tab opens the climb");
    Test.assertEqualMessage(ClimbHeader.tap(ClimbNav.LIST, 240, 41), -1, "tap on the current tab: nothing");
    Test.assertEqualMessage(ClimbHeader.tap(ClimbNav.LIST, 400, 41), ClimbNav.CLIMB, "tap on #k from the list");
    Test.assertEqualMessage(RouteLayout.pagerX(0), RouteLayout.PILL_X, "pagers use the same left edge");
    Test.assertEqualMessage(RouteLayout.pagerX(1) + RouteLayout.PILL_W, 456, "DOWN ends on the safe line");
    Test.assertEqualMessage(RouteLayout.PILL_X + RouteLayout.TAB_W, 456, "the bar ends on the safe line");
    Test.assertEqualMessage(3 * RouteLayout.TAB_SEG, RouteLayout.TAB_W, "three equal segments");
    var tt = RouteLayout.listTops(4, true, false, false)[2];
    Test.assertEqualMessage(RouteLayout.rowAt(RouteLayout.rowTop(tt, 0) + 10, tt, 4), 0, "row 0");
    Test.assertEqualMessage(RouteLayout.rowAt(RouteLayout.rowTop(tt, 3) + 40, tt, 4), 3, "row 3");
    Test.assertEqualMessage(RouteLayout.rowAt(RouteLayout.rowTop(tt, 3) - 15, tt, 4), 2, "the gap above row 3 is row 2's");
    Test.assertEqualMessage(RouteLayout.rowAt(tt + 5, tt, 4), -1, "column heads");
    Test.assertEqualMessage(RouteLayout.rowAt(RouteLayout.rowTop(tt, 3) + 10, tt, 3), -1, "below the last row of a short page");
    Test.assertEqualMessage(RouteLayout.pagerHit(80, 680, 660), 0, "UP");
    Test.assertEqualMessage(RouteLayout.pagerHit(380, 680, 660), 1, "DOWN");
    Test.assertEqualMessage(RouteLayout.pagerHit(240, 680, 660), -1, "between");
    return true;
}

// The surface band under the graphic of the climbs screens: the graphic stays, the rest shares what is left equally.
(:test)
function testClimbLayoutsWithBand(logger as Test.Logger) as Boolean {
    var c = RouteLayout.climbTops(76, true);
    Test.assertEqualMessage(c[1], RouteLayout.PROFILE_TOP, "climb: same box with the band");
    var g1 = c[2] - (c[1] + RouteLayout.stripH(true));
    var g2 = c[3] - (c[2] + RouteLayout.halvesH(76) + RouteLayout.HALVES_NOTE_H);
    var g3 = RouteLayout.STATUS_TOP - (c[3] + RouteLayout.PAIR_H);
    Test.assertMessage(g1 > 16 && (g1 - g3).abs() <= 1 && (g2 - g3).abs() <= 1, "climb: equal gaps with band and strip");
    Test.assertEqualMessage(RouteLayout.PAIR_H, RouteLayout.PAIR_ROW + RouteLayout.PAIR_STRIP_Y + 30 + 32, "two equal rows");
    Test.assertMessage(RouteLayout.PAIR_ROW - RouteLayout.PAIR_STRIP_Y - 30 < g1, "the rows are closer than the blocks");
    var n = RouteLayout.listTops(3, false, true, true);
    var n1 = n[2] - (n[1] + RouteLayout.stripH(true) + RouteLayout.MINMAX_H);
    var n2 = RouteLayout.STATUS_TOP - (n[2] + RouteLayout.tableH(3));
    Test.assertMessage(n.size() == 3 && n1 > 16 && (n1 - n2).abs() <= 1, "list without a pager: the line is part of the graphic");
    var full = RouteLayout.listTops(4, true, true, true);
    Test.assertMessage(full[2] > full[1] + RouteLayout.stripH(true) + RouteLayout.MINMAX_H, "a full page with everything still fits");
    Test.assertMessage(RouteLayout.STATUS_TOP > full[3] + RouteLayout.PAGER_H, "... above the status row");
    var l = RouteLayout.listTops(4, true, true, false);
    Test.assertEqualMessage(l[1], RouteLayout.PROFILE_TOP, "list: same box with the band");
    var b = l[2] - (l[1] + RouteLayout.stripH(true));
    var d = l[3] - (l[2] + RouteLayout.tableH(4));
    var e = RouteLayout.STATUS_TOP - (l[3] + RouteLayout.PAGER_H);
    Test.assertMessage(b > 16 && (b - e).abs() <= 1 && (d - e).abs() <= 1, "list: equal gaps");
    return true;
}

// Daylight blocks: every on/off combination keeps the order, leaves hidden blocks out and shares the space equally.
(:test)
function daylightTopsAllCombinations(logger as Test.Logger) as Boolean {
    var h = [RouteLayout.DAY_SPEED_H, RouteLayout.DAY_RIDE_H, RouteLayout.DAY_SUN_H, 0, RouteLayout.DAY_BAT_H] as Array<Number>;
    Test.assertMessage(RouteLayout.daylightTops(false, false, false, false, true) == null, "daylight alone: full screen");
    for (var n = 1; n < 32; n++) {
        var phone = (n & 8) != 0;     // two rows in the battery block
        var rain = (n & 16) != 0;
        var on = [(n & 1) != 0, (n & 2) != 0, true, false, (n & 4) != 0] as Array<Boolean>;
        if ((n & 7) == 0 || (phone && !on[4])) {
            continue;
        }
        h[2] = RouteLayout.DAY_SUN_H + (rain ? RouteLayout.DAY_RAIN_ROW : 0);   // RAIN is the second row of the DAYLIGHT block
        h[4] = RouteLayout.DAY_BAT_H + (phone ? RouteLayout.DAY_BAT_ROW : 0);
        var t = RouteLayout.daylightTops(on[0], on[1], on[4], phone, rain) as Array<Number>;
        var first = t[on[0] ? 0 : (on[1] ? 1 : 2)];
        var end = 0;                                   // the screen top: the gap above the first block counts too
        var min = 1000;
        var max = -1000;
        Test.assertEqualMessage(t[3], rain ? t[2] + RouteLayout.DAY_RAIN_ROW : -1, "RAIN right under DAYLIGHT");
        for (var i = 0; i < 5; i++) {
            if (i == 3) {
                continue;
            }
            if (!on[i]) {
                Test.assertEqualMessage(t[i], -1, "hidden block");
                continue;
            }
            var g = t[i] - end;
            if (end > 0 || first > RouteLayout.FIELD_TOP) {   // a top held at FIELD_TOP is not one of the equal gaps
                min = (g < min) ? g : min;
                max = (g > max) ? g : max;
            }
            end = t[i] + h[i];
        }
        var last = RouteLayout.STATUS_TOP - end;   // a lone pair still has the gap above the status row
        min = (last < min) ? last : min;
        max = (last > max) ? last : max;
        Test.assertMessage(first >= RouteLayout.FIELD_TOP, "below the Off route label, mask " + n);
        Test.assertMessage(min >= 36 && max - min <= 1, "equal gaps, room for the tap zones, mask " + n);
    }
    return true;
}

// The two modes of the battery block: one row (phone not in use) or EDGE + PHONE.
(:test)
function daylightTopsTwoModes(logger as Test.Logger) as Boolean {
    var a = RouteLayout.daylightTops(true, true, true, true, true) as Array<Number>;
    Test.assertMessage(a[0] >= RouteLayout.FIELD_TOP && a[4] + RouteLayout.DAY_BAT_H + RouteLayout.DAY_BAT_ROW < RouteLayout.STATUS_TOP, "two double rows fit");
    var c = RouteLayout.daylightTops(true, true, false, true, true) as Array<Number>;
    var d = RouteLayout.daylightTops(true, true, false, false, true) as Array<Number>;
    Test.assertMessage(c[0] == d[0] && c[2] == d[2] && c[3] == d[3], "no battery block: the phone changes nothing");
    Test.assertMessage(RouteLayout.dayHit(240, a[2] - 18, a[2], a[3]) == 1 && RouteLayout.dayHit(240, a[3] - 8, a[2], a[3]) == 1
                       && RouteLayout.dayHit(240, a[3] - 7, a[2], a[3]) == 2 && RouteLayout.dayHit(240, a[3] + 63, a[2], a[3]) == 2,
                       "DAYLIGHT and RAIN share the block, no dead strip between them");
    Test.assertMessage(RouteLayout.dayHit(240, a[2] - 19, a[2], a[3]) == 0 && RouteLayout.dayHit(240, a[3] + 64, a[2], a[3]) == 0
                       && RouteLayout.dayHit(240, a[2] + 64, a[2], -1) == 0 && RouteLayout.dayHit(240, 10, -1, -1) == 0, "outside");
    return true;
}

// Arc screen: arc, sun times and BACK do not touch, the free space is balanced.
(:test)
function testArcLayout(logger as Test.Logger) as Boolean {
    for (var i = 0; i < 2; i++) {
        var end = (i == 0) ? RouteLayout.STATUS_TOP : RouteLayout.surfBack()[1];
        var t = RouteLayout.arcTops(i == 1);
        var g2 = t[1] - (t[0] + RouteLayout.ARC_H + RouteLayout.ARC_LINE);
        var g3 = end - (t[1] + RouteLayout.SUN_ROW_H);
        Test.assertMessage(t[0] >= RouteLayout.FIELD_TOP && (t[0] - g2).abs() <= 1 && (g3 - g2).abs() <= 1, "equal gaps");
    }
    return true;
}

(:test)
function testSurfaceScreenLayout(logger as Test.Logger) as Boolean {
    var r = RouteLayout.surfBack();
    var above = r[1] - (RouteLayout.surfRow(4) + RouteLayout.SURF_SQUARE);
    Test.assertMessage(above > 16 && above == RouteLayout.STATUS_TOP - (r[1] + r[3]), "BACK: equal gaps");
    Test.assertMessage(r[3] >= 100, "BACK is big");
    Test.assertMessage(RouteLayout.surfBackHit(240, r[1] + 5) && !RouteLayout.surfBackHit(240, RouteLayout.surfRow(4)), "BACK tap");
    var top = RouteLayout.tops(true, RouteLayout.TOGO_H)[2];
    Test.assertMessage(RouteLayout.surfBlockHit(5, top + 40, top) && !RouteLayout.surfBlockHit(5, top - 20, top), "SURFACE tap");
    Test.assertMessage(top + RouteLayout.NEXT_H + 8 <= RouteLayout.STATUS_TOP, "the zone ends above the status row");
    return true;
}
