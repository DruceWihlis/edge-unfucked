import Toybox.Lang;
import Toybox.Test;

// Unit tests of DayMarks. Order of the arrays: now, Edge empty, phone empty, finish.
function marksAre(at as Array<Number>, x as Array<Number>, nowUp as Boolean, msg as String) as Void {
    var m = new DayMarks();
    m.place(at, 456);
    for (var i = 0; i < 4; i++) {
        Test.assertEqualMessage(m.x[i], x[i], msg + ": x of " + i);
    }
    Test.assertEqualMessage(m.up[DayMarks.NOW], nowUp, msg + ": side of now");
    Test.assertMessage(m.up[DayMarks.EDGE] && m.up[DayMarks.PHONE] && !m.up[DayMarks.FINISH], msg + ": the others keep their side");
    var seen = 0;
    for (var k = 0; k < 4; k++) {
        seen |= 1 << m.order[k];
    }
    Test.assertEqualMessage(seen, 15, msg + ": each is drawn once");
}

(:test)
function dayMarksPlaces(logger as Test.Logger) as Boolean {
    marksAre([283, -1, -1, 309], [283, -1, -1, 309], true, "normal ride");
    marksAre([283, -1, -1, 284], [283, -1, -1, 284], true, "end of the ride: opposite sides, nothing moves");
    marksAre([283, -1, -1, -1], [283, -1, -1, -1], true, "no route");
    marksAre([283, 300, -1, 309], [283, 300, -1, 309], false, "Edge dies: now goes down");
    marksAre([283, 300, 294, 309], [283, 305, 294, 309], false, "both die: the later one moves");
    marksAre([283, 294, 294, 309], [283, 294, 305, 309], false, "at the same time: Edge first");
    marksAre([300, 303, -1, 305], [300, 303, -1, 311], false, "close to the finish: now stays, the finish moves");
    marksAre([452, 453, -1, 455], [445, 453, -1, 456], false, "right end: the left one gives way");
    marksAre([440, 450, -1, 30], [440, 450, -1, 30], false, "finish after midnight, at the left end");
    return true;
}

(:test)
function dayMarksOrder(logger as Test.Logger) as Boolean {
    var m = new DayMarks();
    m.place([283, 300, 294, 309] as Array<Number>, 456);
    Test.assertMessage(m.order[0] == DayMarks.EDGE && m.order[1] == DayMarks.PHONE && m.order[2] == DayMarks.FINISH && m.order[3] == DayMarks.NOW,
                       "the earlier one is drawn last");
    return true;
}
