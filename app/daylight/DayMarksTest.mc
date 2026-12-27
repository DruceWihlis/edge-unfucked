import Toybox.Lang;
import Toybox.Test;

// Unit tests of DayMarks. Order of the arrays: now, Edge empty, phone empty, finish.
(:testOnly)
function marksAre(at as Array<Number>, x as Array<Number>, msg as String) as Void {
    var m = new DayMarks();
    m.place(at, 456);
    for (var i = 0; i < 4; i++) {
        Test.assertEqualMessage(m.x[i], x[i], msg + ": x of " + i);
    }
    Test.assertMessage(m.up[DayMarks.NOW] && m.up[DayMarks.EDGE] && !m.up[DayMarks.PHONE] && !m.up[DayMarks.FINISH], msg + ": each keeps its side");
    var seen = 0;
    for (var k = 0; k < 4; k++) {
        seen |= 1 << m.order[k];
    }
    Test.assertEqualMessage(seen, 15, msg + ": each is drawn once");
}

(:test)
function dayMarksPlaces(logger as Test.Logger) as Boolean {
    marksAre([283, -1, -1, 309], [283, -1, -1, 309], "normal ride");
    marksAre([283, -1, -1, 284], [283, -1, -1, 284], "end of the ride: opposite sides, nothing moves");
    marksAre([283, -1, -1, -1], [283, -1, -1, -1], "no route");
    marksAre([283, 300, 294, 309], [283, 300, 294, 309], "both die: room for all");
    marksAre([283, 286, 294, 309], [283, 294, 294, 309], "Edge dies soon: now stays, red moves");
    marksAre([283, 300, 306, 309], [283, 300, 306, 317], "phone dies just before the finish: the finish moves");
    marksAre([452, 453, -1, 455], [445, 456, -1, 455], "right end: the left one gives way");
    marksAre([440, 450, 445, 30], [440, 451, 445, 30], "finish after midnight, at the left end");
    return true;
}

(:test)
function dayMarksOrder(logger as Test.Logger) as Boolean {
    var m = new DayMarks();
    m.place([283, 300, 294, 309] as Array<Number>, 456);
    Test.assertMessage(m.order[0] == DayMarks.EDGE && m.order[1] == DayMarks.NOW && m.order[2] == DayMarks.FINISH && m.order[3] == DayMarks.PHONE,
                       "the earlier one is drawn last");
    return true;
}
