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

    // Tops [hint line, to go] when there is no server data: the one-line hint ("Tap to add elevation & surface", LINE_H ink height)
    // and TO GO / TO CLIMB are the two blocks, with equal gaps (rule 11a). The hint baseline is tops[0] + LINE_H.
    static function topsBare(togoH as Number) as Array<Number> {
        return spread(PROFILE_TOP, STATUS_TOP, [LINE_H, togoH] as Array<Number>);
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
    static const HDR_TOP = 16;          // header line: the pill (and the text at its right), first ink
    static const HDR_H = 36;
    static const PILL_X = 16;
    static const PILL_W = 132;
    static const PILL_R = 18;
    static const HIT_PAD = 16;          // tap zones are the buttons grown by this much
    static const CLIMB_PROFILE_H = 320; // climb profile (never scaled: the dot stays round)
    static const CLIMB_LINE_GAP = 13;   // climb profile -> the grey line under it
    static const STRIP_H = 96;          // whole-route strip of the list
    static const HEAD_CAP = 15;         // cap height of the column heads (s22)
    static const HEAD_GAP = 16;         // heads baseline -> first row's ink
    static const ROW_H = 70;
    static const BAR_H = 42;            // ink height of one row (the colour bar)
    static const PAGER_H = 36;

    // Height of the TO TOP / GAIN LEFT block for a numeral of cap height capH: label cap (16) + 16 + numeral (no notes).
    static function halvesH(capH as Number) as Number {
        return 32 + capH;
    }

    static const GRADE_H = 62;          // GRADE: label cap (16) + 16 + the 30 px strip, like SURFACE

    // Tops [header, climb profile + grey line, TO TOP / GAIN LEFT, GRADE].
    static function climbTops(capH as Number) as Array<Number> {
        return spread(HDR_TOP, STATUS_TOP, [HDR_H, CLIMB_PROFILE_H + CLIMB_LINE_GAP + LINE_H, halvesH(capH), GRADE_H] as Array<Number>);
    }

    // Height of the table (column heads + rows) of the list with n rows, first ink = head cap top.
    static function tableH(n as Number) as Number {
        return HEAD_CAP + HEAD_GAP + (n - 1) * ROW_H + BAR_H;
    }

    // Tops [header, strip, table, pager]; the pager only when there is more than one page (4 entries then, else 3).
    static function listTops(rows as Number, pager as Boolean) as Array<Number> {
        var h = [HDR_H, STRIP_H, tableH(rows)] as Array<Number>;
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
        return (side == 0) ? 24 : 324;
    }

    static function inBox(x as Number, y as Number, bx as Number, by as Number, bw as Number, bh as Number) as Boolean {
        return x >= bx - HIT_PAD && x < bx + bw + HIT_PAD && y >= by - HIT_PAD && y < by + bh + HIT_PAD;
    }

    // Tap on the header pill (top left).
    static function pillHit(x as Number, y as Number) as Boolean {
        return inBox(x, y, PILL_X, HDR_TOP, PILL_W, HDR_H);
    }

    static const TAB_W = 330;           // the tab bar of the climbs screens: three equal segments
    static const TAB_PAD = 10;          // tab zones are grown vertically by this much (they touch sideways)

    // Tap on the tab bar: segment 0 = ROUTE, 1 = CLIMB, 2 = ALL; -1 = none.
    static function tabHit(x as Number, y as Number) as Number {
        if (x < PILL_X || x >= PILL_X + TAB_W || y < HDR_TOP - TAB_PAD || y >= HDR_TOP + HDR_H + TAB_PAD) {
            return -1;
        }
        return (x - PILL_X) * 3 / TAB_W;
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
