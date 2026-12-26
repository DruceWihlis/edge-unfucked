import Toybox.Lang;

// Vertical layout (480x800), shared by the three screens (design-principles 11a): the blocks of a screen share the free
// black space equally, including the gap between the last block and the status row; the top margin is the minimum.
// The Route screen has three blocks: profile (+ surface band) + grey line, TO GO / TO CLIMB, NEXT 20 KM; the surface
// parts exist only when the matched route has surface data. Pure and device independent (RouteLayoutTest).
class RouteLayout {
    // ONE box for the graphic of all three Route screens (profile, climbs strip, climb): it never moves when the tabs switch.
    // The room above is for the tab bar (y 45..79) and the number over the highest climb.
    static const PROFILE_TOP = 79;
    static const PROFILE_H = 242;
    static const FIELD_TOP = 27;        // first ink of every screen: 14 px under Garmin's pause frame (y 2..13)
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
    // Daylight screen: block heights (first ink row .. row after the last).
    static const DAY_SPEED_H = 133;
    static const DAY_RIDE_H = 137;
    // DAYLIGHT, RAIN, EDGE and PHONE are the same row: label (16), 13 px, the 18 px bar; its ticks reach 4 px over the bar.
    static const DAY_SUN_H = 46;
    static const DAY_BAR_Y = 29;
    static const DAY_TICK = 4;
    static const DAY_RAIN_ROW = 60;   // from DAYLIGHT to RAIN: two rows = one block, like the batteries
    static const DAY_BAT_H = 46;
    static const DAY_BAT_ROW = 60;   // from one battery row to the next (Edge, phone): two rows = one block
    static const FLAG_UP = 4;   // the flag of EST. FINISH reaches this far above the label cap top

    // Daylight screen (rule 26a: N blocks, N+1 equal gaps from the screen top to the status row): the first ink rows of
    // [speed, riding time, daylight, rain, battery], -1 for a block that is not there; the order is fixed. The riding block
    // always keeps the room of the EST. FINISH flag, course or not, so the layout never depends on the ride state. phone =
    // the PHONE row exists (PhoneLink: never switches with a running timer): the battery block is two rows high. rain = there
    // has been rain data for today. null = speed, riding time and battery are all off: DaylightFull takes the screen.
    // With SPEED and RIDING TIME on (the full screen) the first block starts at FIELD_TOP like on the other screens and the rest is shared.
    static function daylightTops(speed as Boolean, ride as Boolean, bat as Boolean, phone as Boolean, rain as Boolean) as Array<Number> or Null {
        if (!speed && !ride && !bat) {
            return null;
        }
        var on = [speed, ride, true, bat] as Array<Boolean>;
        var all = [DAY_SPEED_H, DAY_RIDE_H, rain ? DAY_SUN_H + DAY_RAIN_ROW : DAY_SUN_H, phone ? DAY_BAT_H + DAY_BAT_ROW : DAY_BAT_H] as Array<Number>;
        var h = [] as Array<Number>;
        for (var i = 0; i < on.size(); i++) {
            if (on[i]) {
                h.add(all[i]);
            }
        }
        var t = spreadAround(0, STATUS_TOP, h);
        if ((speed && ride) || t[0] < FIELD_TOP) {
            t = spread(FIELD_TOP, STATUS_TOP, h);
        }
        var res = [-1, -1, -1, -1, -1] as Array<Number>;
        var k = 0;
        for (var i = 0; i < on.size(); i++) {
            if (on[i]) {
                res[(i == 3) ? 4 : i] = t[k];
                k++;
            }
        }
        if (rain) {
            res[3] = res[2] + DAY_RAIN_ROW;
        }
        return res;
    }

    // Tap on the DAYLIGHT / RAIN block of Daylight: 0 = none, 1 = DAYLIGHT, 2 = RAIN. day, rain = their first ink rows (-1 = not
    // there): the whole width, 18 px around the block, the two rows meet in the middle between them.
    static function dayHit(x as Number, y as Number, day as Number, rain as Number) as Number {
        var end = ((rain >= 0) ? rain : day) + DAY_SUN_H + 18;
        if (day < 0 || x < 0 || x >= 480 || y < day - 18 || y >= end) {
            return 0;
        }
        return (rain >= 0 && y >= rain - 7) ? 2 : 1;
    }

    static const ARC_H = 198;          // top of the day arc .. its centre
    static const ARC_LINE = 48;        // arc centre -> baseline of the sun line right under it
    static const SUN_ROW_H = 58;       // the four sun times

    // Arc screen of Daylight: tops of [arc with its line, four sun times]; back = with the BACK button under them.
    static function arcTops(back as Boolean) as Array<Number> {
        return spreadAround(0, back ? surfBack()[1] : STATUS_TOP, [ARC_H + ARC_LINE, SUN_ROW_H] as Array<Number>);
    }

    // Like spread, plus a gap above the first block: N blocks get N+1 equal gaps (screen top, between, above end).
    static function spreadAround(top as Number, end as Number, heights as Array<Number>) as Array<Number> {
        var n = heights.size();
        var sum = 0;
        for (var i = 0; i < n; i++) {
            sum += heights[i];
        }
        var free = end - top - sum;
        var tops = new [n] as Array<Number>;
        var acc = top;
        for (var i = 0; i < n; i++) {
            tops[i] = acc + ((i + 1) * free) / (n + 1);
            acc += heights[i];
        }
        return tops;
    }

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
    static function firstH(surf as Boolean) as Number {
        return PROFILE_H + (surf ? BAND_GAP + BAND_H + LINE_GAP_BAND : LINE_GAP_PLAIN) + LINE_H;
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

    // [x, y, w, h] of the tap area while no route is matched (the placeholder / checklist): from the top down to the end of
    // the first block.
    static function profileRect() as Array<Number> {
        return [24, 24, 432, lineBase(false) - 24] as Array<Number>;
    }

    // ---- Climbs screens (docs/spec-climbs.md). Same equal-gap rule (11a) on all three.
    // The tab bar ROUTE | n CLIMBS | #k, always the same on the three Route screens (docs/spec-offroute-bar.md); UP / DOWN are pills.
    static const HDR_TOP = 26;          // top y of the tab bar (its outline is 1 px higher up)
    static const HDR_H = 34;            // height of the bar and of every pill
    static const PILL_X = 24;           // left x (24 px from the edge)
    static const PILL_W = 132;          // UP / DOWN
    static const PILL_R = 8;            // corner radius
    static const PILL_TEXT = 24;        // baseline of the tab text (l23, cap 16) below the bar top: centred in 34
    static const PILL_TEXT_S = 22;      // the same for l19 (cap 13), the font of the pagers: equal space above and below
    static const TAB_INSET = 3;         // the active tab segment sits this far inside the bar
    static const TAB_R = 5;             // ... with this corner radius (PILL_R - TAB_INSET)
    static const TAB_W = 432;           // the bar, x 24..456
    static const TAB_SEG = 144;         // its three equal segments
    static const HIT_PAD = 16;          // pager tap zones are the buttons grown by this much
    static const HEAD_CAP = 15;         // cap height of the column heads (s22)
    static const HEAD_GAP = 16;         // heads baseline -> first row's ink
    static const ROW_H = 66;
    static const BAR_H = 42;            // ink height of one row (the colour bar)
    static const PAGER_H = 34;
    static const NAMES_H = 27;          // surface band -> names of the surface under it (climbs screens)
    static const MINMAX_H = 28;         // graphic (with its names) -> baseline of the highest / lowest line
    static const ROWS_PAGE = 4;         // rows of a full page of the list

    // Height of the TO TOP / GAIN LEFT block for a numeral of cap height capH: label cap (16) + 16 + numeral (no notes).
    static function halvesH(capH as Number) as Number {
        return 32 + capH;
    }

    static const HALVES_NOTE_H = 33;    // numeral baseline -> baseline of the note under it, as in TO GO
    static const GRADE_H = 62;          // GRADE: label cap (16) + 16 + the 30 px strip, like SURFACE
    // With surface data GRADE and SURFACE (the same 2 km) are one block of two equal rows: label, 12 px, the 30 px strip.
    static const PAIR_STRIP_Y = 28;     // label top -> strip
    static const PAIR_ROW = 72;         // from one row to the next (14 px between them)
    static const PAIR_H = 162;          // incl. the names under SURFACE, as on Route

    // Tops of a climbs screen: the header, then blocks with equal gaps, the first one (the graphic) in the shared box.
    static function underHeader(h as Array<Number>) as Array<Number> {
        var tops = [HDR_TOP] as Array<Number>;
        tops.addAll(spread(PROFILE_TOP, STATUS_TOP, h));
        return tops;
    }

    // Tops [header, climb profile (+ surface band), TO TOP / GAIN LEFT, GRADE (+ surface strip)].
    static function climbTops(capH as Number, surf as Boolean) as Array<Number> {
        return underHeader([stripH(surf), halvesH(capH) + HALVES_NOTE_H, surf ? PAIR_H : GRADE_H] as Array<Number>);
    }

    // Tops [header, climb profile (+ surface band), LENGTH / GAIN] of a climb not being ridden (no GRADE strip: its grades are the
    // notes).
    static function climbTopsAhead(capH as Number, surf as Boolean) as Array<Number> {
        return underHeader([stripH(surf), halvesH(capH) + HALVES_NOTE_H] as Array<Number>);
    }

    // Height of the table (column heads + rows) of the list with n rows, first ink = head cap top.
    static function tableH(n as Number) as Number {
        return HEAD_CAP + HEAD_GAP + (n - 1) * ROW_H + BAR_H;
    }

    // Height of the graphic of the list: the strip, with the surface band under it when surf.
    static function stripH(surf as Boolean) as Number {
        return PROFILE_H + (surf ? BAND_GAP + BAND_H + NAMES_H : 0);
    }

    // Tops [header, strip (+ surface band, its names and the highest / lowest line), table, pager]; the pager only when there
    // is more than one page (4 entries then, else 3). With a pager the table is always laid out as a full page. line = there
    // is a highest / lowest line.
    static function listTops(rows as Number, pager as Boolean, surf as Boolean, line as Boolean) as Array<Number> {
        var h = [stripH(surf) + (line ? MINMAX_H : 0), tableH(pager ? ROWS_PAGE : rows)] as Array<Number>;
        if (pager) {
            h.add(PAGER_H);
        }
        return underHeader(h);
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

    // The tab bar reads left to right: the whole road, all climbs, one climb. Position of a ClimbNav mode in it and back.
    static function tabPos(mode as Number) as Number {
        return (mode == ClimbNav.ROUTE) ? 0 : ((mode == ClimbNav.LIST) ? 1 : 2);
    }

    static function tabMode(pos as Number) as Number {
        return (pos == 0) ? ClimbNav.ROUTE : ((pos == 1) ? ClimbNav.LIST : ClimbNav.CLIMB);
    }

    // Tap on the tab strip (the whole screen width from the top down to the graphic, split at x 168 and 312): segment position
    // 0 = ROUTE, 1 = n CLIMBS, 2 = #k; -1 = none.
    static function tabHit(x as Number, y as Number) as Number {
        if (x < 0 || x >= 480 || y < 0 || y >= PROFILE_TOP) {
            return -1;
        }
        return (x < PILL_X + TAB_SEG) ? 0 : ((x < PILL_X + 2 * TAB_SEG) ? 1 : 2);
    }

    // ---- The surface of the whole route (SurfaceScreen): five rows, then BACK over all the room down to the status row.
    static const SURF_ROW0 = 163;       // top of the first row's colour square
    static const SURF_ROW_H = 84;
    static const SURF_SQUARE = 42;
    static const SURF_BACK_GAP = 25;    // last row -> BACK -> status row

    static function surfRow(i as Number) as Number {
        return SURF_ROW0 + i * SURF_ROW_H;
    }

    // [x, y, w, h] of BACK.
    static function surfBack() as Array<Number> {
        var y = surfRow(4) + SURF_SQUARE + SURF_BACK_GAP;
        return [24, y, 432, STATUS_TOP - SURF_BACK_GAP - y] as Array<Number>;
    }

    // Tap on BACK, a few px around it included.
    static function surfBackHit(x as Number, y as Number) as Boolean {
        var r = surfBack();
        return x >= 0 && x < 480 && y >= r[1] - 12 && y < r[1] + r[3] + 12;
    }

    // Tap on the SURFACE block of Route, top = its first ink row: the whole width.
    static function surfBlockHit(x as Number, y as Number, top as Number) as Boolean {
        return x >= 0 && x < 480 && y >= top - 12 && y < top + NEXT_H + 8;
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
