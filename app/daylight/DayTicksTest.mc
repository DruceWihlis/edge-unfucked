import Toybox.Lang;
import Toybox.Test;

// Unit tests of DayTicks (stripped from normal builds). Order of the arrays: now, Edge empty, phone empty, finish.

(:testOnly)
function ticks(at as Array<Number>) as DayTicks {
    var t = new DayTicks();
    t.place(at, 456);
    return t;
}

(:testOnly)
function ticksAre(t as DayTicks, x as Array<Number>, part as Array<Number>, msg as String) as Void {
    for (var i = 0; i < 4; i++) {
        Test.assertEqualMessage(t.x[i], x[i], msg + ": x of " + i);
        if (x[i] >= 0) {
            Test.assertEqualMessage(t.part[i], part[i], msg + ": part of " + i);
        }
    }
}

(:test)
function ticksAloneAndPairs(logger as Test.Logger) as Boolean {
    var F = DayTicks.FULL;
    var U = DayTicks.UPPER;
    var L = DayTicks.LOWER;
    ticksAre(ticks([283, -1, -1, 309]), [283, -1, -1, 309], [F, F, F, F], "far");
    ticksAre(ticks([283, -1, -1, 289]), [283, -1, -1, 289], [F, F, F, F], "6 px is far enough");
    ticksAre(ticks([283, -1, -1, 286]), [283, -1, -1, 286], [U, F, F, L], "end of the ride");
    ticksAre(ticks([283, 306, -1, 309]), [283, 306, -1, 309], [F, U, F, L], "Edge dies just before the finish");
    ticksAre(ticks([283, 298, 295, 309]), [283, 298, 295, 309], [F, U, L, F], "both batteries: Edge above, phone below");
    ticksAre(ticks([283, -1, 306, 309]), [283, -1, 306, 312], [F, F, F, F], "same half: full height, moved apart");
    ticksAre(ticks([283, 285, -1, 309]), [283, 289, -1, 309], [F, F, F, F], "now + Edge: now stays, Edge moves");
    ticksAre(ticks([283, -1, -1, -1]), [283, -1, -1, -1], [F, F, F, F], "no route");
    return true;
}

(:test)
function ticksThreeAndFour(logger as Test.Logger) as Boolean {
    var U = DayTicks.UPPER;
    var L = DayTicks.LOWER;
    ticksAre(ticks([283, 285, 286, 287]), [283, 289, 286, 292], [U, U, L, L], "all four");
    ticksAre(ticks([283, 285, -1, 287]), [283, 289, -1, 287], [U, U, L, L], "three");
    ticksAre(ticks([283, 283, 283, 283]), [283, 289, 283, 289], [U, U, L, L], "same place: phone before finish");
    ticksAre(ticks([454, 455, 455, 456]), [450, 456, 450, 456], [U, U, L, L], "end of the day: the left ones give way");
    ticksAre(ticks([283, 311, 300, 305]), [283, 311, 300, 306], [DayTicks.FULL, U, L, L], "a moved tick takes the next one into the group");
    ticksAre(ticks([455, -1, -1, 24]), [455, -1, -1, 24], [DayTicks.FULL, U, L, DayTicks.FULL], "finish after midnight");
    return true;
}

// Whatever the times are: each tick stays in its half, two in one half never touch, nothing moves more than NEAR.
(:test)
function ticksAlwaysReadable(logger as Test.Logger) as Boolean {
    for (var e = 0; e < 14; e++) {
        for (var p = 0; p < 14; p++) {
            for (var f = 0; f < 14; f++) {
                var at = [300, 300 + e, 300 + p, 300 + f] as Array<Number>;
                var t = ticks(at);
                for (var i = 0; i < 4; i++) {
                    var d = t.x[i] - at[i];
                    if (d < 0 || d > DayTicks.NEAR || (t.part[i] != DayTicks.FULL && t.part[i] != DayTicks.half(i))) {
                        logger.debug("e " + e + " p " + p + " f " + f);
                        return false;
                    }
                    for (var j = 0; j < i; j++) {
                        var gap = (t.x[i] - t.x[j]).abs();
                        var share = t.part[i] == DayTicks.FULL || t.part[j] == DayTicks.FULL || t.part[i] == t.part[j];
                        if (share && gap < DayTicks.NEAR) {
                            logger.debug("touch: e " + e + " p " + p + " f " + f + " ticks " + i + " " + j);
                            return false;
                        }
                    }
                }
            }
        }
    }
    return true;
}

(:test)
function ticksDoNotFlicker(logger as Test.Logger) as Boolean {
    var t = new DayTicks();
    t.place([283, -1, -1, 290], 456);
    Test.assertEqualMessage(t.part[0], DayTicks.FULL, "7 px, never close: full");
    t.place([283, -1, -1, 288], 456);
    Test.assertEqualMessage(t.part[0], DayTicks.UPPER, "5 px: halves");
    t.place([283, -1, -1, 290], 456);
    Test.assertEqualMessage(t.part[0], DayTicks.UPPER, "back to 7 px: still halves");
    t.place([283, -1, -1, 291], 456);
    Test.assertEqualMessage(t.part[0], DayTicks.FULL, "8 px: full again");
    return true;
}
