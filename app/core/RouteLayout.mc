import Toybox.Lang;

// Vertical layout of the Route screen for the two optional blocks (settings "Riding time" and "Daylight"), 480x800.
// Blocks top to bottom: profile, grey line under it ("49% done"), TO GO / TO CLIMB, RIDING TIME, DAYLIGHT, status row.
// The profile, the grey line and the status row stay where they are. A hidden block frees its slot and the freed
// height is shared equally between the gaps around the blocks that are left (every block keeps its size and order).
// Pure and device independent: the drawing code asks it for offsets, RouteLayoutTest checks the numbers.
class RouteLayout {
    // Design coordinates (both blocks shown): top of the profile and its height.
    static const PROFILE_TOP = 18;
    static const PROFILE_H = 210;
    // Baselines of the last text line of the three blocks above the daylight block (the slot of a hidden block ends there).
    static const TOGO_END = 446;
    static const RIDING_END = 613;
    static const DAYLIGHT_END = 702;
    // Extent [top, bottom] of every block in design coordinates (for the overlap test; includes text above / below the
    // baseline). Order = order on the screen.
    static const BLOCK_TOP = [18, 241, 272, 480, 646, 728] as Array<Number>;
    static const BLOCK_BOTTOM = [228, 263, 452, 619, 708, 768] as Array<Number>;
    static const B_PROFILE = 0;
    static const B_LINE = 1;
    static const B_TOGO = 2;
    static const B_RIDING = 3;
    static const B_DAYLIGHT = 4;
    static const B_STATUS = 5;

    var showRiding as Boolean;
    var showDaylight as Boolean;

    function initialize(riding as Boolean, daylight as Boolean) {
        showRiding = riding;
        showDaylight = daylight;
    }

    // Height of the slot the riding block / the daylight block frees when hidden (0 while shown).
    function freedRiding() as Number {
        return showRiding ? 0 : RIDING_END - TOGO_END;
    }

    function freedDaylight() as Number {
        return showDaylight ? 0 : DAYLIGHT_END - RIDING_END;
    }

    // How far a block moves down from its design position. The profile, the grey line under it and the status row never
    // move. The space a hidden block frees is shared equally between the gaps around the blocks still shown between
    // the grey line and the status row (TO GO, riding, daylight): more black space, the same blocks.
    function dy(block as Number) as Number {
        if (block == B_PROFILE || block == B_LINE || block == B_STATUS) {
            return 0;
        }
        var n = 1 + (showRiding ? 1 : 0) + (showDaylight ? 1 : 0);   // blocks shown in the middle
        var idx = 1;                                                   // gaps above this block
        if (block == B_RIDING) {
            idx = 2;
        } else if (block == B_DAYLIGHT) {
            idx = showRiding ? 3 : 2;
        }
        var freed = freedRiding() + freedDaylight();
        var extra = 0;
        for (var k = 0; k < idx; k++) {
            extra += freed / (n + 1) + ((k < freed % (n + 1)) ? 1 : 0);
        }
        return extra - ((block == B_DAYLIGHT) ? freedRiding() : 0);
    }

    // The profile never changes size.
    function profileH() as Number {
        return PROFILE_H;
    }

    // [x, y, w, h] of the profile area (the placeholder / checklist / profile; also its tap area).
    function profileRect() as Array<Number> {
        return [24, PROFILE_TOP, 432, profileH()] as Array<Number>;
    }

    function top(block as Number) as Number {
        return BLOCK_TOP[block] + dy(block);
    }

    function bottom(block as Number) as Number {
        return (block == B_PROFILE) ? PROFILE_TOP + profileH() : BLOCK_BOTTOM[block] + dy(block);
    }

    function shown(block as Number) as Boolean {
        return (block == B_RIDING) ? showRiding : ((block == B_DAYLIGHT) ? showDaylight : true);
    }
}
