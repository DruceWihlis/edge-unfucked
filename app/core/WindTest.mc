import Toybox.Lang;
import Toybox.Test;

// Unit tests of Wind and the heading smoothing in RideModel (stripped from normal builds).
(:test)
function testWindRel(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(Wind.rel(0, 0), 0, "from ahead");
    Test.assertEqualMessage(Wind.rel(90, 0), 90, "from the right");
    Test.assertEqualMessage(Wind.rel(90, 180), 270, "heading south, wind from the east = from the left");
    Test.assertEqualMessage(Wind.rel(10, 350), 20, "wraps over north");
    Test.assertEqualMessage(Wind.rel(350, 10), 340, "wraps the other way");
    Test.assertEqualMessage(Wind.rel(180, 0), 180, "from behind");
    return true;
}

(:test)
function testWindAlong(logger as Test.Logger) as Boolean {
    Test.assertMessage(near(Wind.along(28.0, 0), -28.0, 0.01), "head: negative");
    Test.assertMessage(near(Wind.along(28.0, 180), 28.0, 0.01), "tail: positive");
    Test.assertMessage(near(Wind.along(28.0, 90), 0.0, 0.01), "cross from the right");
    Test.assertMessage(near(Wind.along(28.0, 270), 0.0, 0.01), "cross from the left");
    Test.assertMessage(near(Wind.along(28.0, 20), Wind.along(28.0, 340), 0.01), "both sides alike");
    Test.assertMessage(near(Wind.along(28.0, 160), Wind.along(28.0, 200), 0.01), "both sides alike (behind)");
    Test.assertMessage(near(Wind.along(0.0, 45), 0.0, 0.01), "no wind");
    return true;
}

(:test)
function testWindState(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(Wind.state(7.9, Wind.NONE), Wind.NONE, "tail below 8");
    Test.assertEqualMessage(Wind.state(8.0, Wind.NONE), Wind.TAIL, "tail from 8");
    Test.assertEqualMessage(Wind.state(-8.0, Wind.NONE), Wind.HEAD, "head from 8");
    Test.assertEqualMessage(Wind.state(-7.9, Wind.NONE), Wind.NONE, "head below 8");
    Test.assertEqualMessage(Wind.state(6.0, Wind.TAIL), Wind.TAIL, "tail kept at 6");
    Test.assertEqualMessage(Wind.state(5.9, Wind.TAIL), Wind.NONE, "tail left below 6");
    Test.assertEqualMessage(Wind.state(-6.0, Wind.HEAD), Wind.HEAD, "head kept at 6");
    Test.assertEqualMessage(Wind.state(-5.9, Wind.HEAD), Wind.NONE, "head left below 6");
    Test.assertEqualMessage(Wind.state(7.0, Wind.NONE), Wind.NONE, "no colour without entering");
    Test.assertEqualMessage(Wind.state(-9.0, Wind.TAIL), Wind.HEAD, "tail to head at once");
    Test.assertEqualMessage(Wind.state(-7.0, Wind.TAIL), Wind.NONE, "tail is not kept by a headwind");
    return true;
}

(:test)
function testWindArrow(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(Wind.arrow(0), 180, "head: down");
    Test.assertEqualMessage(Wind.arrow(180), 0, "tail: up");
    Test.assertEqualMessage(Wind.arrow(90), 270, "from the right: points left");
    Test.assertEqualMessage(Wind.arrow(270), 90, "from the left: points right");
    Test.assertEqualMessage(Wind.arrow(20), 200, "20 right of ahead");
    Test.assertEqualMessage(Wind.arrow(24), 200, "rounds down");
    Test.assertEqualMessage(Wind.arrow(25), 210, "rounds up");
    Test.assertEqualMessage(Wind.arrow(175), 0, "wraps to 0");
    Test.assertEqualMessage(Wind.arrow(359), 180, "wraps at the end");
    return true;
}

(:test)
function testWindBlend(logger as Test.Logger) as Boolean {
    Test.assertMessage(near(Wind.blend(0.0, 1.0, 5000), 0.5, 0.001), "half way after one time constant step");
    Test.assertMessage(near(Wind.blend(1.0, 1.0, 1000), 1.0, 0.001), "stays");
    var m = new RideModel();
    m.windHeading(0.1, 5.0, 1000);   // first heading is taken as is
    Test.assertMessage(m.wHead == 6, "first heading");
    m.windHeading(6.2657, 5.0, 2000);   // 359 deg (-0.1 rad): crosses north, must not swing through 180
    var h = m.wHead;
    Test.assertMessage(h != null && (h < 6 || h > 354), "359 after 6 stays near north: " + h);
    for (var i = 0; i < 40; i++) {
        m.windHeading(6.2657, 5.0, 3000 + i * 1000);
    }
    h = m.wHead;
    Test.assertMessage(h != null && h >= 357 && h <= 359, "converges to 359: " + h);
    m.windHeading(3.14, 1.0, 100000);   // too slow: ignored
    Test.assertMessage(m.wHead == h, "standing still keeps the last heading");
    m.windHeading(null, 5.0, 101000);
    Test.assertMessage(m.wHead == h, "no heading keeps the last one");
    return true;
}

(:test)
function testWindModel(logger as Test.Logger) as Boolean {
    var m = new RideModel();
    m.windRefresh();
    Test.assertEqualMessage(m.wState, Wind.NONE, "no wind");
    m.wWind = 28.0 / 3.6;
    m.wFrom = 20;
    m.windRefresh();
    Test.assertEqualMessage(m.wState, Wind.NONE, "no heading yet: no colour");
    Test.assertMessage(m.windRel() == null, "no heading: no relative angle");
    m.wHead = 0;
    m.windRefresh();
    Test.assertEqualMessage(m.wState, Wind.HEAD, "28 km/h from 20 deg right: headwind");
    m.wFrom = 200;
    m.windRefresh();
    Test.assertEqualMessage(m.wState, Wind.TAIL, "from behind: tailwind");
    m.wFrom = null;
    m.windRefresh();
    Test.assertEqualMessage(m.wState, Wind.NONE, "bearing lost");
    return true;
}

(:test)
function testWindBearingAndNearest(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(Wind.bearing(0.0, 1.0), 0, "north");
    Test.assertEqualMessage(Wind.bearing(1.0, 0.0), 90, "east");
    Test.assertEqualMessage(Wind.bearing(0.0, -1.0), 180, "south");
    Test.assertEqualMessage(Wind.bearing(-1.0, 0.0), 270, "west");
    Test.assertEqualMessage(Wind.nearest([] as Array<Number>, 1000, 5400), -1, "empty");
    Test.assertEqualMessage(Wind.nearest([100, 4000, 9000] as Array<Number>, 4500, 5400), 1, "nearest");
    Test.assertEqualMessage(Wind.nearest([-1, 9000] as Array<Number>, 100, 5400), -1, "too far");
    Test.assertEqualMessage(Wind.nearest([-1, 400, 3000] as Array<Number>, 1000, 5400), 1, "entries without wind are skipped");
    Test.assertEqualMessage(Wind.nearest([0, 6400] as Array<Number>, 1000, 5400), 0, "past entries count too");
    Test.assertEqualMessage(Wind.kmh(10.0) > 35.9 && Wind.kmh(10.0) < 36.1, true, "m/s to km/h");
    return true;
}
