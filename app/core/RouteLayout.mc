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
}
