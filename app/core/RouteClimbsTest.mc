import Toybox.Lang;
import Toybox.Test;

const GOLDEN_CLIMBS = "c1;50;BAAqCMJNOPRQPOM;EABQEEKLOGQSP";

(:test)
function testRouteClimbsGolden(logger as Test.Logger) as Boolean {
    var rc = RouteClimbs.parse(GOLDEN_CLIMBS) as RouteClimbs;
    Test.assertMessage(rc != null, "parses");
    Test.assertEqualMessage(rc.count(), 2, "two climbs");
    Test.assertEqualMessage(rc.start(0), 3200, "start 1");
    Test.assertEqualMessage(rc.len(0), 2100, "len 1");
    Test.assertEqualMessage(rc.gain(0), 140, "gain 1");
    Test.assertEqualMessage(rc.maxGrade(0), 9, "max 1");
    Test.assertEqualMessage(rc.bins(0).toString(), [5, 6, 7, 9, 8, 7, 6, 4].toString(), "bins 1");
    Test.assertEqualMessage(rc.start(1), 12800, "start 2");
    Test.assertEqualMessage(rc.len(1), 4000, "len 2");
    Test.assertEqualMessage(rc.gain(1), 260, "gain 2");
    Test.assertEqualMessage(rc.maxGrade(1), 10, "max 2");
    Test.assertEqualMessage(rc.bins(1).toString(), [3, 6, -2, 8, 10, 7].toString(), "bins 2");
    Test.assertMessage((rc.avg(0) - 6.667).abs() < 0.01, "avg 1 = 140 / 2100");
    Test.assertMessage((rc.avg(1) - 6.5).abs() < 0.01, "avg 2 = 260 / 4000");
    return true;
}

(:test)
function testRouteClimbsPosition(logger as Test.Logger) as Boolean {
    var rc = RouteClimbs.parse(GOLDEN_CLIMBS) as RouteClimbs;
    Test.assertEqualMessage(rc.at(0), -1, "before the first");
    Test.assertEqualMessage(rc.at(3199), -1, "just before the start");
    Test.assertEqualMessage(rc.at(3200), 0, "start belongs to the climb");
    Test.assertEqualMessage(rc.at(5299), 0, "last metre");
    Test.assertEqualMessage(rc.at(5300), -1, "the top is outside");
    Test.assertEqualMessage(rc.at(12800), 1, "second climb");
    Test.assertEqualMessage(rc.at(16800), -1, "after the last");
    Test.assertEqualMessage(rc.next(0), 0, "next from the route start");
    Test.assertEqualMessage(rc.next(3199), 0, "next just before");
    Test.assertEqualMessage(rc.next(3200), 1, "start > d is strict");
    Test.assertEqualMessage(rc.next(12800), -1, "none after the last start");
    Test.assertEqualMessage(rc.done(0), 0, "none done");
    Test.assertEqualMessage(rc.done(5299), 0, "inside the first");
    Test.assertEqualMessage(rc.done(5300), 1, "first done at its top");
    Test.assertEqualMessage(rc.done(16800), 2, "both done");
    Test.assertEqualMessage(rc.toTop(0, 3200), 2100, "toTop at the start");
    Test.assertEqualMessage(rc.toTop(0, 5000), 300, "toTop inside");
    Test.assertEqualMessage(rc.toTop(0, 6000), 0, "toTop never negative");
    return true;
}

(:test)
function testRouteClimbsGainLeft(logger as Test.Logger) as Boolean {
    var rc = RouteClimbs.parse(GOLDEN_CLIMBS) as RouteClimbs;
    // climb 1: 8 bins of 262.5 m, positive sum 52
    Test.assertEqualMessage(rc.gainLeft(0, 3200), 140, "at the start: all");
    Test.assertEqualMessage(rc.gainLeft(0, 100), 140, "before the start: all");
    Test.assertEqualMessage(rc.gainLeft(0, 5300), 0, "at the top: none");
    Test.assertEqualMessage(rc.gainLeft(0, 9000), 0, "behind the top: none");
    // after 4 bins (5+6+7+9 = 27): left 25 / 52 * 140 = 67.3
    Test.assertEqualMessage(rc.gainLeft(0, 3200 + 1050), 67, "on a bin edge");
    // half of bin 0 (grade 5): left (2.5 + 47) / 52 * 140 = 133.3
    Test.assertEqualMessage(rc.gainLeft(0, 3200 + 131.25), 133, "mid-bin");
    // climb 2 has a negative bin (-2): ignored; positive sum 34; at the start of bin 3 left 25 -> 260 * 25 / 34 = 191.2
    Test.assertEqualMessage(rc.gainLeft(1, 12800 + 2000), 191, "negative bin ignored");
    return true;
}

(:test)
function testRouteClimbsInvalid(logger as Test.Logger) as Boolean {
    Test.assertMessage(RouteClimbs.parse(null) == null, "null");
    Test.assertMessage(RouteClimbs.parse("") == null, "empty");
    Test.assertMessage(RouteClimbs.parse("garbage") == null, "garbage");
    Test.assertMessage(RouteClimbs.parse("c2;50;BAAqCMJNOPRQPOM") == null, "unknown version");
    Test.assertMessage(RouteClimbs.parse("c1;") == null, "no unit");
    Test.assertMessage(RouteClimbs.parse("c1;0;BAAqCMJNOPRQPOM") == null, "zero unit");
    Test.assertMessage(RouteClimbs.parse("c1;50;BAAqCMJ") == null, "no bins");
    Test.assertMessage(RouteClimbs.parse("c1;50;BAAqCMJNO!RQPOM") == null, "char outside the alphabet");
    Test.assertMessage(RouteClimbs.parse("c1;50;BAAACMJNOPRQPOM") == null, "zero length");
    return true;
}

(:test)
function testRouteClimbsEmpty(logger as Test.Logger) as Boolean {
    var rc = RouteClimbs.parse("c1;50;");
    Test.assertMessage(rc != null, "an empty list is valid");
    var q = rc as RouteClimbs;
    Test.assertEqualMessage(q.count(), 0, "no climbs");
    Test.assertEqualMessage(q.at(100), -1, "at");
    Test.assertEqualMessage(q.next(100), -1, "next");
    Test.assertEqualMessage(q.done(100), 0, "done");
    return true;
}
