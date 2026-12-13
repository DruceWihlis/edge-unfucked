import Toybox.Lang;
import Toybox.Test;

(:test)
function testMinMaxPick(logger as Test.Logger) as Boolean {
    var p = MinMax.pick(406, 4, 400, 20);
    Test.assertMessage(p[0] == 406 && p[1] == 4, "exact values from the server");
    p = MinMax.pick(null, null, 400, 20);
    Test.assertMessage(p[0] == 400 && p[1] == 20, "old server: shape extremes");
    p = MinMax.pick(406, null, 400, 20);
    Test.assertMessage(p[0] == 400 && p[1] == 20, "one missing: shape extremes");
    p = MinMax.pick(10, 50, 400, 20);
    Test.assertMessage(p[0] == 400 && p[1] == 20, "lo > hi is invalid");
    p = MinMax.pick("406", 4, 400, 20);
    Test.assertMessage(p[0] == 400, "not a Number: shape extremes");
    p = MinMax.pick(0, 0, 400, 20);
    Test.assertMessage(p[0] == 0 && p[1] == 0, "equal values are valid");
    p = MinMax.pick(-3, -30, 400, 20);
    Test.assertMessage(p[0] == -3 && p[1] == -30, "below sea level is valid");
    return true;
}

(:test)
function testMinMaxPlace(logger as Test.Logger) as Boolean {
    // fixed ends 24 + 130 and 456 - 150: centre 232 between them
    var w = MinMax.blockW(40, 30);
    Test.assertEqualMessage(w, 12 + 3 + 40 + 8 + 12 + 3 + 30, "block width");
    var x = MinMax.place(24 + 100, 456 - 120, 154, 306, w);
    Test.assertEqualMessage(x, (154 + 306 - w) / 2, "short neighbours: centred between the fixed ends");
    Test.assertEqualMessage(MinMax.place(24 + 110, 456 - 140, 154, 306, w), x, "no jitter while the neighbours change");
    // a long left text ("12.3 km to route"): fixed centre too close, real free space still enough
    var big = MinMax.blockW(20, 20);
    var y = MinMax.place(24 + 210, 456 - 120, 154, 306, big);
    Test.assertMessage(y >= 24 + 210 + 12 && y + big <= 456 - 120 - 12, "real free space, 12 px kept to both");
    Test.assertEqualMessage(y, (24 + 210 + 456 - 120 - big) / 2, "centred in the real free space");
    // 4808 / 1035: wide block, short neighbours still fit
    var wide = MinMax.blockW(44, 62);
    Test.assertMessage(MinMax.place(24 + 100, 456 - 125, 24 + 100, 456 - 125, wide) >= 0, "4808 / 1035 fits");
    // no room: dropped, never squeezed
    Test.assertEqualMessage(MinMax.place(24 + 230, 456 - 150, 154, 306, w), -1, "less than 12 px: dropped");
    Test.assertEqualMessage(MinMax.place(24 + 100, 456 - 150, 154, 306, 200), -1, "too wide: dropped");
    // exactly 12 px each side fits, 11 does not
    Test.assertEqualMessage(MinMax.place(100, 100 + 24 + w, 0, 0, w), 112, "exactly 12 px");
    Test.assertEqualMessage(MinMax.place(100, 100 + 23 + w, 0, 0, w), -1, "11.5 px");
    return true;
}

// The model keeps the exact values from the server, else the extremes of the shape; no shape: none.
(:test)
function testMinMaxInModel(logger as Test.Logger) as Boolean {
    var m = new RideModel();
    var prof = "v1;4000;1000;AAAA";
    var shape = "e1;5;EsEsFoFoEs";
    m.loadRoute(prof, shape, 406, 4);
    Test.assertMessage(m.routeHi == 406 && m.routeLo == 4, "exact values kept");
    m.loadRoute(prof, shape, null, null);
    Test.assertMessage(m.routeHi == 160 && m.routeLo == 100, "old server: shape extremes");
    m.loadRoute(prof, null, 406, 4);
    Test.assertMessage(m.routeHi == null && m.routeLo == null, "no shape: nothing to show");
    return true;
}
