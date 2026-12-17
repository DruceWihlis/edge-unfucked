import Toybox.Lang;

// Vertical layout (480x800), shared by the three screens (design-principles 11a): the blocks of a screen share the free
// black space equally, including the gap between the last block and the status row; the top margin is the minimum.
// The Route screen has three blocks: profile (+ surface band) + grey line, TO GO / TO CLIMB, NEXT 20 KM; the surface
// parts exist only when the matched route has surface data. Pure and device independent (RouteLayoutTest).
class RouteLayout {
    static const PROFILE_TOP = 17;      // the profile graphic starts here (text starts at y 24 elsewhere)
    static const PROFILE_H = 260;       // with the surface band + SURFACE block
    static const PROFILE_H_PLAIN = 360; // without surface data the profile takes that room (redrawn, never stretched)
    static const STATUS_TOP = 735;      // first ink of the status row (clock + weather)
    static const BAND_GAP = 8;          // profile -> surface band
    static const BAND_H = 10;
    static const LINE_H = 16;           // ink height of the grey "49% done" line (cap top .. baseline)
    static const LINE_GAP_BAND = 11;    // surface band -> the grey line
    static const LINE_GAP_PLAIN = 13;   // profile -> the grey line when there is no band
    static const TOGO_H = 150;          // TO GO / TO CLIMB block (icon top .. baseline of the note)
    static const NEXT_H = 94;           // SURFACE block (label top .. descender of the names under the strip)

    // Tops of consecutive blocks with equal gaps: `top` = first ink of the first block, `end` = first ink of what follows
    // (the status row). n blocks -> n gaps (the last one above `end`); the remainder pixels go to the lower gaps.
    static function spread(top as Number, end as Number, heights as Array<Number>) as Array<Number> {
        var n = heights.size();
        var sum = 0;
        for (var i = 0; i < n; i++) {
            sum += heights[i];
        }
        var free = end - top - sum;
        var tops = new [n] as Array<Number>;
        var acc = top;
        for (var i = 0; i < n; i++) {
            tops[i] = acc + (i * free) / n;
            acc += heights[i];
        }
        return tops;
    }

    // Height of the first Route block: profile + grey line, with the surface band between them when surf.
    static function profileH(surf as Boolean) as Number {
        return surf ? PROFILE_H : PROFILE_H_PLAIN;
    }

    static function firstH(surf as Boolean) as Number {
        return profileH(surf) + (surf ? BAND_GAP + BAND_H + LINE_GAP_BAND : LINE_GAP_PLAIN) + LINE_H;
    }

    // Tops [profile, to go, surface] of the Route blocks (the last one is only there with surface data). togoH = height
    // of the TO GO block: TOGO_H, less what a smaller numeral loses (the inner gaps stay 16 px, rule 11b).
    static function tops(surf as Boolean, togoH as Number) as Array<Number> {
        var h = [firstH(surf), togoH] as Array<Number>;
        if (surf) {
            h.add(NEXT_H);
        }
        return spread(PROFILE_TOP, STATUS_TOP, h);
    }

    // Baseline of the grey "49% done" line.
    static function lineBase(surf as Boolean) as Number {
        return PROFILE_TOP + firstH(surf);
    }

    // Top of the surface band.
    static function bandTop() as Number {
        return PROFILE_TOP + PROFILE_H + BAND_GAP;
    }

    // [x, y, w, h] of the profile area while no route is matched (the placeholder / checklist; also its tap area).
    static function profileRect() as Array<Number> {
        return [24, PROFILE_TOP, 432, PROFILE_H_PLAIN] as Array<Number>;
    }

    // ---- Climbs screens (docs/spec-climbs.md). Same equal-gap rule (11a) on both.
    // ONE geometry for every pill and button (rule 8c): the yellow "Off route" pill, "N CLIMBS", the tab bar, UP / DOWN.
    static const HDR_TOP = 24;          // top y of the header line (24 px from the top, rule 11)
    static const HDR_H = 34;            // height of every pill
    static const PILL_X = 24;           // left x (24 px from the edge)
    static const PILL_W = 132;          // "N CLIMBS" / UP / DOWN
    static const PILL_R = 8;            // corner radius
    static const PILL_PAD = 14;         // inner padding each side of a text-sized pill (the Off route pill)
    static const PILL_TEXT = 24;        // baseline of the text below the pill top (cap 16 centred in 34, like Gfx.offRoute)
    static const PILL_TEXT_S = 22;      // the same for l19 (cap 13), the font of every climbs button: equal space above and below
    static const TAB_INSET = 3;         // the active tab segment sits this far inside the bar
    static const TAB_R = 5;             // ... with this corner radius (PILL_R - TAB_INSET)
    static const TAB_GAP = 12;          // the tab bar ends at least this far left of the Off route pill
    static const HIT_PAD = 16;          // tap zones are the buttons grown by this much
    static const CLIMB_PROFILE_H = 320; // climb profile (never scaled: the dot stays round)
    static const CLIMB_LINE_GAP = 13;   // climb profile -> the grey line under it
    static const STRIP_H = 96;          // whole-route strip of the list
    static const HEAD_CAP = 15;         // cap height of the column heads (s22)
    static const HEAD_GAP = 16;         // heads baseline -> first row's ink
    static const ROW_H = 70;
    static const BAR_H = 42;            // ink height of one row (the colour bar)
    static const PAGER_H = 34;
    static const ROWS_PAGE = 6;         // rows of a full page of the list

    // Height of the TO TOP / GAIN LEFT block for a numeral of cap height capH: label cap (16) + 16 + numeral (no notes).
    static function halvesH(capH as Number) as Number {
        return 32 + capH;
    }

    static const GRADE_H = 62;          // GRADE: label cap (16) + 16 + the 30 px strip, like SURFACE

    // Tops [header, climb profile + grey line, TO TOP / GAIN LEFT, GRADE].
    static function climbTops(capH as Number) as Array<Number> {
        return spread(HDR_TOP, STATUS_TOP, [HDR_H, CLIMB_PROFILE_H + CLIMB_LINE_GAP + LINE_H, halvesH(capH), GRADE_H] as Array<Number>);
    }

    static const CLIMB_LINE2 = 29;      // baseline step to the second grey line ("7.7% avg · 10% max") of a climb not being ridden

    // Tops [header, climb profile + two grey lines, LENGTH / GAIN] of a climb not being ridden (no GRADE strip: its grades are
    // the second grey line).
    static function climbTopsAhead(capH as Number) as Array<Number> {
        return spread(HDR_TOP, STATUS_TOP, [HDR_H, CLIMB_PROFILE_H + CLIMB_LINE_GAP + LINE_H + CLIMB_LINE2, halvesH(capH)] as Array<Number>);
    }

    // Height of the table (column heads + rows) of the list with n rows, first ink = head cap top.
    static function tableH(n as Number) as Number {
        return HEAD_CAP + HEAD_GAP + (n - 1) * ROW_H + BAR_H;
    }

    static const STRIP_MAX = 260;       // the whole-route strip never grows beyond this

    // The list always uses the gaps of a full page (6 rows + pager, fixed: rows sit right under the column heads, the pager
    // stays put on every page). Fewer rows (no pager) leave free height, which goes into the strip (STRIP_H .. STRIP_MAX).
    static function listGap() as Number {
        return (STATUS_TOP - HDR_TOP - (HDR_H + STRIP_H + tableH(6) + PAGER_H)) / 4;
    }

    static function stripH(rows as Number, pager as Boolean) as Number {
        if (pager) {
            return STRIP_H;
        }
        var h = STATUS_TOP - HDR_TOP - HDR_H - tableH(rows) - 3 * listGap();
        return (h < STRIP_H) ? STRIP_H : ((h > STRIP_MAX) ? STRIP_MAX : h);
    }

    // Tops [header, strip, table, pager]; the pager only when there is more than one page (4 entries then, else 3). With a pager
    // the table is always laid out as 6 rows (the last page may have fewer).
    static function listTops(rows as Number, pager as Boolean) as Array<Number> {
        var h = [HDR_H, stripH(rows, pager), tableH(pager ? ROWS_PAGE : rows)] as Array<Number>;
        if (pager) {
            h.add(PAGER_H);
        }
        return spread(HDR_TOP, STATUS_TOP, h);
    }

    // Ink top of row k (0-based on the page) given the table top.
    static function rowTop(tableTop as Number, k as Number) as Number {
        return tableTop + HEAD_CAP + HEAD_GAP + k * ROW_H;
    }

    // x of the left edge of the pager pill: 0 = UP (left), 1 = DOWN (right).
    static function pagerX(side as Number) as Number {
        return (side == 0) ? PILL_X : 324;
    }

    static function inBox(x as Number, y as Number, bx as Number, by as Number, bw as Number, bh as Number) as Boolean {
        return x >= bx - HIT_PAD && x < bx + bw + HIT_PAD && y >= by - HIT_PAD && y < by + bh + HIT_PAD;
    }

    // Tap on the header pill (top left).
    static function pillHit(x as Number, y as Number) as Boolean {
        return inBox(x, y, PILL_X, HDR_TOP, PILL_W, HDR_H);
    }

    static const TAB_PAD = 10;          // tab zones are grown vertically by this much (they touch sideways)
    static const TAB_MIN_W = 72;        // a tab segment is its text + 2 * TAB_SIDE wide, at least this
    static const TAB_SIDE = 14;
    // Widths of the three tab segments left to right (ROUTE | n CLIMBS | #k), set by ClimbHeader.draw() from the text widths
    // (a tap has no Dc). Until the first draw: the minimum.
    static var tabWs as Array<Number> = [TAB_MIN_W, TAB_MIN_W, TAB_MIN_W] as Array<Number>;

    // Segment width of a tab label of text width tw.
    static function tabSegW(tw as Number) as Number {
        var w = tw + 2 * TAB_SIDE;
        return (w < TAB_MIN_W) ? TAB_MIN_W : w;
    }

    // The tab bar reads left to right: the whole road, all climbs, one climb. Position of a ClimbNav mode in it and back.
    static function tabPos(mode as Number) as Number {
        return (mode == ClimbNav.ROUTE) ? 0 : ((mode == ClimbNav.LIST) ? 1 : 2);
    }

    static function tabMode(pos as Number) as Number {
        return (pos == 0) ? ClimbNav.ROUTE : ((pos == 1) ? ClimbNav.LIST : ClimbNav.CLIMB);
    }

    // Tap on the tab bar: segment position 0 = ROUTE, 1 = n CLIMBS, 2 = #k; -1 = none.
    static function tabHit(x as Number, y as Number) as Number {
        if (x < PILL_X || y < HDR_TOP - TAB_PAD || y >= HDR_TOP + HDR_H + TAB_PAD) {
            return -1;
        }
        var e = PILL_X;
        for (var i = 0; i < 3; i++) {
            e += tabWs[i];
            if (x < e) {
                return i;
            }
        }
        return -1;
    }

    // Row (0-based on the page) at screen y of a table with `rows` rows, -1 = none. A row spans its 70 px pitch (the
    // separator is in the middle of the gap between two rows' ink).
    static function rowAt(y as Number, tableTop as Number, rows as Number) as Number {
        var d = y - (rowTop(tableTop, 0) - (ROW_H - BAR_H) / 2);
        if (d < 0) {
            return -1;
        }
        var k = d / ROW_H;
        return (k < rows) ? k : -1;
    }

    // Tap on a pager pill: 0 = UP, 1 = DOWN, -1 = none. top = top of the pager.
    static function pagerHit(x as Number, y as Number, top as Number) as Number {
        for (var s = 0; s < 2; s++) {
            if (inBox(x, y, pagerX(s), top, PILL_W, PAGER_H)) {
                return s;
            }
        }
        return -1;
    }
}
