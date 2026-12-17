import Toybox.Lang;
import Toybox.Test;

// RouteShape.pointAt: the profile marker sits on the drawn line.
(:test)
function testShapePointAt(logger as Test.Logger) as Boolean {
    var sh = new RouteShape();
    Test.assertMessage(sh.pointAt(0.5)[0] == 240 && sh.pointAt(0.5)[1] == 0, "no shape: safe");
    sh.count = 5;
    sh.xs = [0, 120, 240, 360, 480] as Array<Number>;
    sh.ys = [200, 100, 100, 150, 50] as Array<Number>;
    var p = sh.pointAt(0.0);
    Test.assertMessage(p[0] == 0 && p[1] == 200, "start: first sample");
    p = sh.pointAt(1.0);
    Test.assertMessage(p[0] == 480 && p[1] == 50, "end: last sample");
    p = sh.pointAt(-0.3);
    Test.assertMessage(p[0] == 0 && p[1] == 200, "below 0 is clamped");
    p = sh.pointAt(1.7);
    Test.assertMessage(p[0] == 480 && p[1] == 50, "above 1 is clamped");
    p = sh.pointAt(0.125);
    Test.assertMessage(p[0] == 60 && p[1] == 150, "middle of the first interval");
    p = sh.pointAt(0.875);
    Test.assertMessage(p[0] == 420 && p[1] == 100, "middle of the last interval (150 -> 50)");
    p = sh.pointAt(0.5);
    Test.assertMessage(p[0] == 240 && p[1] == 100, "exactly on a sample");
    p = sh.pointAt(0.4375);
    Test.assertMessage(p[0] == 210 && p[1] == 100, "flat interval");
    // steep first interval: 210 px down in 120 px, the marker 5 px in
    sh.ys = [210, 0, 0, 0, 0] as Array<Number>;
    p = sh.pointAt(5.0 / 480.0);
    Test.assertMessage(p[0] == 5 && p[1] == 201, "steep first interval: y follows the line, not the nearest sample");
    p = sh.pointAt(0.0);
    Test.assertMessage(p[1] == 210, "steep start at the first sample");
    p = sh.pointAt(0.25);
    Test.assertMessage(p[0] == 120 && p[1] == 0, "steep: end of the interval");
    // the last 32 px move the marker too (no clamp at the edge)
    p = sh.pointAt(0.97);
    Test.assertMessage(p[0] == 466, "x = fraction * width near the end");
    return true;
}

// One 500 m piece at 20 % on a flat route: pink, not averaged away; its neighbours are not red or pink by themselves.
(:test)
function testShapeKeepsShortSteepPiece(logger as Test.Logger) as Boolean {
    var sh = new RouteShape();
    Test.assertMessage(sh.load("e1;13;EsEsEsEsEsEsGQGQGQGQGQGQGQ", 6000), "loads");
    Test.assertEqualMessage(sh.cols[5], 5, "the steep piece is pink");
    Test.assertMessage(sh.cols[0] == 0 && sh.cols[11] == 0, "flat ends are green");
    return true;
}
