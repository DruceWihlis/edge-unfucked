import Toybox.Lang;
import Toybox.Test;

// Run: monkeyc -t ... then monkeydo -t (see README "Tests"). Stripped from normal builds.
(:test)
function testSmallProfile(logger as Test.Logger) as Boolean {
    var p = new RouteProfile();
    // L=450, step=200: deltas 10, 20, 30 (last step is 50 m long)
    Test.assertMessage(p.load("v1;450;200;KUe"), "load");
    Test.assertEqualMessage(p.length(), 450, "length");
    Test.assertEqualMessage(p.totalAscent(), 60, "total");
    Test.assertEqualMessage(p.ascentAt(0), 0, "a0");
    Test.assertEqualMessage(p.ascentAt(100), 5, "a100");
    Test.assertEqualMessage(p.ascentAt(200), 10, "a200");
    Test.assertEqualMessage(p.ascentAt(300), 20, "a300");
    Test.assertEqualMessage(p.ascentAt(425), 45, "a425 partial last step");
    Test.assertEqualMessage(p.ascentAt(450), 60, "a450");
    Test.assertEqualMessage(p.ascentAt(9999), 60, "clamp high");
    Test.assertEqualMessage(p.ascentAt(-5), 0, "clamp low");
    Test.assertEqualMessage(p.remainingAscent(450), 60, "remaining at start");
    Test.assertEqualMessage(p.remainingAscent(0), 0, "remaining at end");
    return true;
}

(:test)
function testEscapeAndInvalid(logger as Test.Logger) as Boolean {
    var p = new RouteProfile();
    // "_" escape: _CA = 2*64+0 = 128 (hi=C=2, lo=A=0)
    Test.assertMessage(p.load("v1;200;200;_CA"), "escape load");
    Test.assertEqualMessage(p.totalAscent(), 128, "escape value");
    Test.assertMessage(!p.load("v1;450;200;KU"), "truncated rejected");
    Test.assertMessage(!p.load("v1;450;200;KUeA"), "trailing garbage rejected");
    Test.assertMessage(!p.load("v2;450;200;KUe"), "bad version rejected");
    Test.assertMessage(!p.load("v1;450;200;KU!"), "bad char rejected");
    Test.assertMessage(!p.load(null), "null");
    Test.assertMessage(!p.load("none"), "none");
    Test.assertMessage(!p.hasProfile(), "no profile after failure");
    // fallback: plain number = planned total ascent
    Test.assertMessage(p.load("850"), "planned load");
    Test.assertEqualMessage(p.plannedAscent(), 850, "planned");
    Test.assertMessage(!p.hasProfile(), "planned is not a profile");
    return true;
}

// Reference values produced by tools/gpx2profile.py (decode + ascent_at) for tools/testdata/synthetic_40km.gpx.
(:test)
function testSyntheticMatchesPython(logger as Test.Logger) as Boolean {
    var p = new RouteProfile();
    Test.assertMessage(p.load("v1;40013;200;ECAAAEAAAAAGEDAAEEDAAAAAAAAAEFGCAAAEDAAAMMLIJMPSNHGHLMMHEKMNLBBDBEAAAADGBAAAAAAAAAAAAAAAAAAAAAAFAAAAAHBBAGFEAAAAEBAAAGFECAEGKHDCGKPNIHLPMJCBBBBAAAAIFEAAAECBAAAAAAAAAAAAAAAADAAAAIECAAECEAAAADCAAAFHDAAAA"), "load synthetic");
    Test.assertEqualMessage(p.length(), 40013, "length");
    var ref = [
        [0, 0],
        [100, 2],
        [1234, 10],
        [9999, 174],
        [15000, 300],
        [20000, 305],
        [25555, 382],
        [31000, 518],
        [39999, 566],
        [40012, 566],
        [40013, 566],
    ] as Array<Array<Number>>;
    for (var i = 0; i < ref.size(); i++) {
        var got = p.ascentAt(ref[i][0]);
        var d = got - ref[i][1];
        Test.assertMessage(d >= -1 && d <= 1, "s=" + ref[i][0] + " got " + got + " want " + ref[i][1]);
    }
    return true;
}

(:test)
function testEstimateRemaining(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(estimateRemaining(20000, 10000, 10000), 20000, "no movement");
    Test.assertEqualMessage(estimateRemaining(20000, 10000, 12500), 17500, "2.5 km ridden off course");
    Test.assertEqualMessage(estimateRemaining(1000, 10000, 12500), 0, "never negative");
    // Estimated position s = L - remaining feeds the normal profile lookup.
    var p = new RouteProfile();
    Test.assertMessage(p.load("v1;450;200;KUe"), "load");
    Test.assertEqualMessage(p.remainingAscent(estimateRemaining(450, 0, 200).toNumber()), 50, "ascent left after 200 m");
    return true;
}

(:test)
function profileLongAcrossPieces(logger as Test.Logger) as Boolean {
    // 1000 steps of 100 m: the 3-char values land on every offset of the pieces the string is read in
    var data = "";
    for (var i = 0; i < 100; i++) {
        data += "BBBBBBB_BABB";   // 7 x 1, then _ B A = 64, then 2 x 1: 10 steps, 73 m up
    }
    var p = new RouteProfile();
    Test.assertMessage(p.load("v1;100000;100;" + data), "loaded");
    Test.assertEqualMessage(p.totalAscent(), 7300, "total");
    Test.assertEqualMessage(p.ascentAt(50000), 3650, "half way");
    return true;
}
