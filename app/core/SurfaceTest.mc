import Toybox.Lang;
import Toybox.Test;

(:test)
function testSurfaceParse(logger as Test.Logger) as Boolean {
    var s = Surface.parse("s1;A120R30A150G35T105G50A130U20A160", 80000);   // the runs add up to 8000 m
    Test.assertMessage(s == null, "sum 8000 m is not 80000 m: invalid");
    s = Surface.parse("s1;A120R30A150G35T105G50A130U20A160", 8000);
    Test.assertMessage(s != null, "parses");
    var q = s as Surface;
    Test.assertEqualMessage(q.n, 9, "nine runs");
    Test.assertEqualMessage(q.total(), 8000, "total");
    Test.assertEqualMessage(q.cat[1], Surface.COBBLES, "R = cobbles");
    Test.assertEqualMessage(q.cat[7], Surface.UNKNOWN, "U = unknown");
    Test.assertEqualMessage(q.startM(1), 1200, "start of run 1");
    Test.assertEqualMessage(q.runAt(0), 0, "at the start");
    Test.assertEqualMessage(q.runAt(1200), 1, "run boundary belongs to the next run");
    Test.assertEqualMessage(q.runAt(99999), 8, "clamped to the last run");
    Test.assertEqualMessage(q.leftIn(1000), 200, "left in the run");
    Test.assertEqualMessage(q.nextRun(1000), 1, "next run");
    Test.assertEqualMessage(q.nextRun(7900), -1, "no run after the last");
    return true;
}

(:test)
function testSurfaceInvalid(logger as Test.Logger) as Boolean {
    Test.assertMessage(Surface.parse(null, 1000) == null, "null");
    Test.assertMessage(Surface.parse("", 1000) == null, "empty");
    Test.assertMessage(Surface.parse("s2;A100", 1000) == null, "unknown version");
    Test.assertMessage(Surface.parse("s1;", 1000) == null, "no runs");
    Test.assertMessage(Surface.parse("s1;A100X5", 1050) == null, "unknown letter");
    Test.assertMessage(Surface.parse("s1;100A", 1000) == null, "digits first");
    Test.assertMessage(Surface.parse("s1;AG100", 1000) == null, "run without length");
    Test.assertMessage(Surface.parse("s1;A0", 1000) == null, "zero length");
    Test.assertMessage(Surface.parse("s1;A100", 0) == null, "no route length");
    Test.assertMessage(Surface.parse("s1;A100", 1000) != null, "exact");
    Test.assertMessage(Surface.parse("s1;A100", 1015) != null, "within 2 %");
    Test.assertMessage(Surface.parse("s1;A100", 1100) == null, "10 % off");
    return true;
}

(:test)
function testSurfaceWindow(logger as Test.Logger) as Boolean {
    var s = Surface.parse("s1;A1200R300A1500", 30000) as Surface;   // 0..12 km A, 12..15 R, 15..30 A
    var w = s.clipped(0, 10000, Surface.WINDOW) as Array<Number>;
    Test.assertEqualMessage(w[0], 0, "first run starts at the window start");
    Test.assertEqualMessage(w[1], 2000, "first run clipped to the rest");
    w = s.clipped(2, 10000, Surface.WINDOW) as Array<Number>;
    Test.assertEqualMessage(w[0], 5000, "third run");
    Test.assertEqualMessage(w[1], 20000, "clipped at 20 km");
    Test.assertMessage(s.clipped(0, 13000, Surface.WINDOW) == null, "run behind the rider");
    w = s.clipped(2, 20000, Surface.WINDOW) as Array<Number>;
    Test.assertEqualMessage(w[1], 10000, "window cut at the route end");
    Test.assertEqualMessage(s.leftIn(10000), 2000, "left");
    Test.assertEqualMessage(s.lengthOf(1), 3000, "length of a run");
    return true;
}

// The band under a climb: the runs cut to the climb and stretched over its width; the whole route = the band of Route.
(:test)
function testSurfaceSpan(logger as Test.Logger) as Boolean {
    var s = Surface.parse("s1;A1200R300A1500", 30000) as Surface;   // 0..12 km A, 12..15 R, 15..30 A
    var a = s.span(0, 10000, 4000, 400) as Array<Number>;
    Test.assertMessage(a[0] == 0 && a[1] == 200, "run cut at the start of the climb");
    a = s.span(1, 10000, 4000, 400) as Array<Number>;
    Test.assertMessage(a[0] == 200 && a[1] == 400, "run cut at the top");
    Test.assertMessage(s.span(2, 10000, 4000, 400) == null, "run after the top");
    Test.assertMessage(s.span(0, 12000, 1000, 400) == null, "run before the climb");
    a = s.span(2, 29000, 1200, 480) as Array<Number>;
    Test.assertMessage(a[0] == 0 && a[1] == 480, "last run goes on to the end of the climb");
    a = s.span(1, 0, s.total(), 480) as Array<Number>;
    Test.assertMessage(a[0] == 192 && a[1] == 240, "whole route");
    return true;
}

(:test)
function testSurfaceShares(logger as Test.Logger) as Boolean {
    var s = Surface.parse("s1;A700R40G110T130U20", 10000) as Surface;
    var m = s.lengths();
    Test.assertMessage(m[0] == 7000 && m[1] == 400 && m[2] == 1100 && m[3] == 1300 && m[4] == 200, "metres per category");
    Test.assertEqualMessage(Surface.most(m), Surface.ASPHALT, "most");
    var sets = [m, [32900, 1760, 4990, 6170, 1170], [46400, 200, 400, 0, 0], [1, 1, 1, 0, 0], [0, 0, 0, 0, 9]] as Array<Array<Number> >;
    for (var k = 0; k < sets.size(); k++) {
        var p = Surface.percents(sets[k]);
        var w = Surface.shareWidths(sets[k], 432);
        var sum = 0;
        var end = 0;
        for (var i = 0; i < 5; i++) {
            sum += p[i];
            Test.assertMessage((w[2 * i + 1] > 0) == (sets[k][i] > 0), "a piece for each category that is there");
            if (w[2 * i + 1] > 0) {
                Test.assertMessage(w[2 * i + 1] >= 4 && w[2 * i] == ((end > 0) ? end + 2 : 0), "2 px apart, at least 4 px");
                end = w[2 * i] + w[2 * i + 1];
            }
        }
        Test.assertEqualMessage(sum, 100, "percents add up");
        Test.assertEqualMessage(end, 432, "the strip is full");
    }
    var q = Surface.percents([99700, 0, 300, 0, 0] as Array<Number>);
    Test.assertMessage(q[0] == 99 && q[2] == 0, "never 100 while there is something else");
    Test.assertEqualMessage(Surface.percents([5000, 0, 0, 0, 0] as Array<Number>)[0], 100, "all asphalt");
    return true;
}

(:test)
function testSurfaceNamesIn(logger as Test.Logger) as Boolean {
    var s = Surface.parse("s1;G100T200G50A100", 4500) as Surface;
    Test.assertEqualMessage(s.namesIn(0, 2000), "gravel, trail", "in road order");
    Test.assertEqualMessage(s.namesIn(1200, 1800), "trail", "a run that starts at the end of the window is not in it");
    Test.assertEqualMessage(s.namesIn(500, 4000), "gravel, trail, asphalt", "each once");
    Test.assertEqualMessage(s.namesIn(4400, 2000), "asphalt", "the end of the route");
    return true;
}
