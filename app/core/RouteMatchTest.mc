import Toybox.Lang;
import Toybox.Test;

(:test)
function testPickClosestWithinTolerance(logger as Test.Logger) as Boolean {
    var c = [{"id" => "a", "len" => 100000}, {"id" => "b", "len" => 52000}, {"id" => "c", "len" => 50400},
             {"id" => "d", "len" => 47000}] as Array<Dictionary>;
    var r = RouteMatch.pick(c, 50000);
    Test.assertMessage(r != null, "match");
    Test.assertEqualMessage(((r as Dictionary)["id"] as String), "c", "closest wins");
    return true;
}

(:test)
function testPickToleranceEdges(logger as Test.Logger) as Boolean {
    var c = [{"id" => "a", "len" => 52500}] as Array<Dictionary>;
    Test.assertMessage(RouteMatch.pick(c, 50000) != null, "exactly 5% accepted");
    c = [{"id" => "a", "len" => 52600}] as Array<Dictionary>;
    Test.assertMessage(RouteMatch.pick(c, 50000) == null, "above 5% rejected");
    c = [{"id" => "a", "len" => 47500}] as Array<Dictionary>;
    Test.assertMessage(RouteMatch.pick(c, 50000) != null, "-5% accepted");
    Test.assertMessage(RouteMatch.pick(c, 0) == null, "no course");
    Test.assertMessage(RouteMatch.pick([] as Array<Dictionary>, 50000) == null, "empty");
    c = [{"id" => "x"}, {"id" => "y", "len" => "5"}] as Array<Dictionary>;
    Test.assertMessage(RouteMatch.pick(c, 50000) == null, "entries without numeric len ignored");
    return true;
}

(:test)
function testPickTieFirstWins(logger as Test.Logger) as Boolean {
    var c = [{"id" => "new", "len" => 49000}, {"id" => "old", "len" => 51000}] as Array<Dictionary>;
    Test.assertEqualMessage(((RouteMatch.pick(c, 50000) as Dictionary)["id"] as String), "new", "tie -> first");
    return true;
}

(:test)
function testProfileLen(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(RouteMatch.profileLen("v1;45300;200;AAA"), 45300, "len");
    Test.assertEqualMessage(RouteMatch.profileLen("850"), 0, "plain number");
    Test.assertEqualMessage(RouteMatch.profileLen(null), 0, "null");
    Test.assertEqualMessage(RouteMatch.profileLen("v1;x;200;A"), 0, "garbage");
    return true;
}

(:test)
function testPickByName(logger as Test.Logger) as Boolean {
    var c = [{"id" => "a", "name" => "MTB ride to Hill Summit"}, {"id" => "b", "name" => "R6"},
             {"id" => "c", "name" => "River loop"}] as Array<Dictionary>;
    Test.assertEqualMessage(((RouteMatch.pickByName(c, "Hill Summit") as Dictionary)["id"] as String), "a", "substring");
    Test.assertEqualMessage(((RouteMatch.pickByName(c, "hill SUMMIT") as Dictionary)["id"] as String), "a", "case-insensitive");
    Test.assertMessage(RouteMatch.pickByName(c, "Teide") == null, "0 hits");
    Test.assertMessage(RouteMatch.pickByName(c, null) == null, "null name");
    Test.assertMessage(RouteMatch.pickByName(c, "") == null, "empty name");
    Test.assertMessage(RouteMatch.pickByName(c, "R6") == null, "short name");
    c.add({"id" => "d", "name" => "Hill Summit alt"});
    Test.assertMessage(RouteMatch.pickByName(c, "Hill Summit") == null, "2 hits");
    c = [{"id" => "a", "name" => "Hill Summit"}, {"id" => "b", "name" => "Hill Summit"}] as Array<Dictionary>;
    Test.assertMessage(RouteMatch.pickByName(c, "Hill") != null, "same route twice counts once");
    return true;
}

// ---- geometry matching. A: 46900 m east from (43.0, -3.0). B: 63384 m north from (43.2, -2.5). C: 63000 m north from (43.2, -2.0).
(:test)
module MC {
    function candA(name as String) as Dictionary {
        return {"id" => name, "name" => name, "len" => 46900, "t" => TK.make(41, 430000, -30000, 0, 144)};
    }

    function candB() as Dictionary {
        return {"id" => "B", "name" => "MTB ride to Hill Summit", "len" => 63384, "t" => TK.make(45, 432000, -25000, 130, 0)};
    }

    function candC() as Dictionary {
        return {"id" => "C", "name" => "Other long route", "len" => 63000, "t" => TK.make(45, 432000, -20000, 130, 0)};
    }
    function id(r as Dictionary or Null) as String {
        return (r != null) ? ((r["cand"] as Dictionary)["id"] as String) : "null";
    }
}

(:test)
function testFindOnCourseFromStart(logger as Test.Logger) as Boolean {
    var cands = [MC.candB(), MC.candA("A")] as Array<Dictionary>;
    // rider at the start of A (+50 m), 46861 m to go, odometer 50
    var r = RouteMatch.find(cands, 43.0, -2.9994, 46861.0, 0.0, 50.0, null);
    Test.assertMessage(r != null, "match");
    Test.assertEqualMessage(MC.id(r), "A", "route A");
    Test.assertEqualMessage(((r as Dictionary)["how"] as String), "GEO", "geometry");
    Test.assertMessage(!((r as Dictionary)["prov"] as Boolean), "not provisional");
    // 20 km along A
    r = RouteMatch.find(cands, 43.0, -3.0 + 20000.0 / 81300.0, 26911.0, null, 20100.0, null);
    Test.assertEqualMessage(MC.id(r), "A", "20 km in");
    return true;
}

(:test)
function testFindJoinedMidRoute(logger as Test.Logger) as Boolean {
    // Real log: dtd 60029 on the 63384 m route -> the rider joined it at ~3355 m, 2.7 km away from the course.
    var cands = [MC.candA("A"), MC.candC(), MC.candB()] as Array<Dictionary>;
    var r = RouteMatch.find(cands, 43.2303, -2.5 + 2700.0 / 81000.0, 60029.0, 2704.0, 9500.0, null);
    Test.assertMessage(r != null, "match");
    Test.assertEqualMessage(MC.id(r), "B", "route B");
    Test.assertMessage(near((r as Dictionary)["a"] as Float, 3355.0, 2.0), "a = len - dtd");
    // the 46900 m route elsewhere is rejected on its own (a < 0 and far away)
    Test.assertMessage(RouteMatch.check(MC.candA("A"), 43.2303, -2.466, 60029.0, 2704.0, 9500.0) == null, "A rejected");
    Test.assertMessage(RouteMatch.check(MC.candC(), 43.2303, -2.466, 60029.0, 2704.0, 9500.0) == null, "C 50 km away rejected");
    // without a position only the length rule is left: done + dtd = 69529 is not within 5% of 63384
    Test.assertMessage(RouteMatch.find(cands, null, null, 60029.0, 2704.0, 9500.0, null) == null, "no position, no luck");
    return true;
}

(:test)
function testFindBeforeCourse(logger as Test.Logger) as Boolean {
    var cands = [MC.candB(), MC.candA("A")] as Array<Dictionary>;
    // 1100 m south of A's start, dtd 0, off 1100
    var r = RouteMatch.find(cands, 43.0 - 1100.0 / 111195.0, -3.0, 0.0, 1100.0, 3000.0, null);
    Test.assertMessage(r != null, "provisional match");
    Test.assertEqualMessage(MC.id(r), "A", "route A");
    Test.assertEqualMessage(((r as Dictionary)["how"] as String), "PROV-GEO", "how");
    Test.assertMessage((r as Dictionary)["prov"] as Boolean, "provisional");
    // the Edge is not ready (off 0 / null): never a new match
    Test.assertMessage(RouteMatch.find(cands, 43.0, -3.0, 0.0, 0.0, 0.0, null) == null, "off 0");
    Test.assertMessage(RouteMatch.find(cands, 43.0, -3.0, 0.0, null, 0.0, null) == null, "off null");
    Test.assertMessage(RouteMatch.find(cands, 43.0, -3.0, null, 30.0, 0.0, null) == null, "off 30 m is not away");
    // off distance that fits no route
    Test.assertMessage(RouteMatch.find(cands, 43.0 - 1100.0 / 111195.0, -3.0, 0.0, 5000.0, 0.0, null) == null, "no fit");
    return true;
}

(:test)
function testFindAmbiguous(logger as Test.Logger) as Boolean {
    var cands = [MC.candA("Alpha loop"), MC.candA("MTB ride to Hill Summit")] as Array<Dictionary>;
    var lat = 43.0 - 1100.0 / 111195.0;
    Test.assertMessage(RouteMatch.find(cands, lat, -3.0, 0.0, 1100.0, 0.0, "--") == null, "two equal routes, no name");
    var r = RouteMatch.find(cands, lat, -3.0, 0.0, 1100.0, 0.0, "Hill Summit");
    Test.assertMessage(r != null, "name breaks the tie");
    Test.assertEqualMessage(MC.id(r), "MTB ride to Hill Summit", "by name");
    Test.assertEqualMessage(((r as Dictionary)["how"] as String), "PROV-NAME", "how");
    return true;
}

(:test)
function testFindNoTrackLengthRule(logger as Test.Logger) as Boolean {
    var cands = [{"id" => "x", "name" => "x", "len" => 52000}, {"id" => "y", "name" => "y", "len" => 47100}] as Array<Dictionary>;
    // on the course from the start; position known but the routes have no track
    var r = RouteMatch.find(cands, 43.0, -3.0, 46000.0, null, 1000.0, null);
    Test.assertMessage(r != null, "match");
    Test.assertEqualMessage(MC.id(r), "y", "closest length");
    Test.assertEqualMessage(((r as Dictionary)["how"] as String), "LEN", "how");
    // no position at all, tracked routes fall back to the length rule too
    r = RouteMatch.find([MC.candA("A")] as Array<Dictionary>, null, null, 46000.0, null, 900.0, null);
    Test.assertEqualMessage(MC.id(r), "A", "length rule with tracks");
    // name rule without a position
    r = RouteMatch.find([MC.candB(), MC.candA("A")] as Array<Dictionary>, null, null, 0.0, 1100.0, 0.0, "Hill Summit");
    Test.assertEqualMessage(((r as Dictionary)["how"] as String), "NAME", "name");
    return true;
}

(:test)
function testNewestWithKeyTakesFirstOfDuplicates(logger as Test.Logger) as Boolean {
    var c = [{"id" => "new", "name" => "Loop", "len" => 50000, "c" => "x"},
             {"id" => "other", "name" => "Hill", "len" => 50000},
             {"id" => "old", "name" => "Loop", "len" => 50000}] as Array<Dictionary>;
    var r = RouteMatch.newestWithKey(c, RouteMatch.keyOf(c[2]));
    Test.assertMessage(r != null, "found");
    Test.assertEqualMessage(((r as Dictionary)["id"] as String), "new", "newest copy of the same name:len");
    Test.assertMessage(RouteMatch.newestWithKey(c, "Nope:1") == null, "unknown key");
    return true;
}

(:test)
function testSameProfileData(logger as Test.Logger) as Boolean {
    var a = {"p" => "v1;100;0", "e" => "e1", "hi" => 5, "lo" => null} as Dictionary;
    var b = {"p" => "v1;100;0", "e" => "e1", "hi" => 5} as Dictionary;
    Test.assertMessage(RouteMatch.sameProfileData(a, b), "equal, null and missing alike");
    b = {"p" => "v1;100;0", "e" => "e2", "hi" => 5} as Dictionary;
    Test.assertMessage(!RouteMatch.sameProfileData(a, b), "different elevation");
    b = {"p" => "v1;100;0", "e" => "e1", "hi" => 5, "lo" => 3} as Dictionary;
    Test.assertMessage(!RouteMatch.sameProfileData(a, b), "lo appeared");
    return true;
}

// Out and back: 10 km north on one road, a 30 km loop at its end, the same 10 km home (50 km, a point every km).
module OutBack {
    function track() as Array<Array<Float> > {
        var la = new [51] as Array<Float>;
        var lo = new [51] as Array<Float>;
        for (var k = 0; k <= 50; k++) {
            var x = 0.0;    // km east
            var y = 10.0;   // km north
            if (k <= 10 || k >= 40) {
                y = (k <= 10) ? k.toFloat() : (50 - k).toFloat();
            } else if (k <= 17) {
                x = (k - 10).toFloat();
            } else if (k <= 25) {
                x = 7.0;
                y = 10.0 + (k - 17);
            } else if (k <= 32) {
                x = 7.0 - (k - 25);
                y = 18.0;
            } else {
                y = 18.0 - (k - 32);
            }
            la[k] = lat(y);
            lo[k] = lon(x);
        }
        return [la, lo] as Array<Array<Float> >;
    }

    function lat(km as Float) as Float {
        return (43.0 + km / 111.195).toFloat();
    }

    function lon(km as Float) as Float {
        return (-3.0 + km / 81.3).toFloat();
    }

    // rider at x, y km; the rest in m
    function keep(x as Float, y as Float, garmin as Number, last as Number, ridden as Number, done as Number) as Number or Null {
        return RouteMatch.keepPlace(track(), 50000, lat(y), lon(x), garmin, last, ridden, done);
    }
}

(:test)
function testKeepPlaceOutAndBack(logger as Test.Logger) as Boolean {
    // 6 km out, 50 m beside the road: the Edge says 6 km to go (place 44 km)
    Test.assertEqualMessage(OutBack.keep(0.05, 6.0, 44000, 5990, 10, 6000), 6000, "way out: not at the end");
    Test.assertEqualMessage(OutBack.keep(0.0, 8.0, 42000, 5990, 2010, 8000), 8000, "goes on with the odometer while the Edge is wrong");
    Test.assertEqualMessage(OutBack.keep(0.05, 6.0, 6000, 43990, 10, 44000), 44000, "way home: not at the start");
    Test.assertMessage(OutBack.keep(0.0, 8.0, 8050, 5990, 2010, 8000) == null, "the Edge is right again");
    Test.assertEqualMessage(OutBack.keep(0.0, 6.0, 44000, 6000, 3000, 9000), 6000, "3 km detour, back at the same place");
    // ridden from home to the start first: the odometer is 12 km ahead
    Test.assertEqualMessage(OutBack.keep(0.0, 6.0, 44000, 5990, 10, 18000), 6000, "odometer ahead");
    return true;
}

(:test)
function testKeepPlaceBelievesTheEdge(logger as Test.Logger) as Boolean {
    Test.assertMessage(OutBack.keep(0.0, 6.0, 6400, 5990, 10, 6000) == null, "small difference");
    Test.assertMessage(OutBack.keep(0.0, 7.0, 43000, 10000, 3000, 13000) == null, "turned for home at 10 km: the loop is skipped");
    Test.assertMessage(OutBack.keep(0.0, 14.0, 36000, 10000, 4000, 14000) == null, "shortcut into the way back of the loop");
    Test.assertMessage(OutBack.keep(0.0, 1.0, 1000, 49000, 10, 1000) == null, "a wrong first place does not stick");
    Test.assertMessage(OutBack.keep(0.0, 6.0, 44000, -1, 0, 6000) == null, "no place yet");
    Test.assertMessage(RouteMatch.keepPlace(null, 50000, 43.0, -3.0, 44000, 5990, 10, 6000) == null, "no track");
    Test.assertMessage(RouteMatch.keepPlace(OutBack.track(), 50000, null, null, 44000, 5990, 10, 6000) == null, "no position");
    return true;
}

(:test)
function matchNeverAShorterRoute(logger as Test.Logger) as Boolean {
    // 27 Dec 2026: 93.5 km to go at home, 420 m off the course, and yesterday's 53.6 km route was shown
    Test.assertMessage(RouteMatch.tooShort(53614, 93491, 420), "another course");
    Test.assertMessage(!RouteMatch.tooShort(53614, 52432, 415), "this one");
    Test.assertMessage(!RouteMatch.tooShort(53614, 58000, 2000), "on the way to it");
    Test.assertMessage(!RouteMatch.tooShort(100000, 0, null), "the Edge says nothing");
    return true;
}
