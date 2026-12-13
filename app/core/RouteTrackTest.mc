import Toybox.Lang;
import Toybox.Test;

// Test helpers: encode / build "t1" tracks (the server does this in Python).
(:test)
module TK {
    function enc(v as Number) as String {
        var a = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
        var x = v + 2048;
        return a.substring(x / 64, x / 64 + 1) + a.substring(x % 64, x % 64 + 1);
    }

    // n points, start (lat0, lon0) in 1e-4 degrees, constant step (dlat, dlon) per point.
    function make(n as Number, lat0 as Number, lon0 as Number, dlat as Number, dlon as Number) as String {
        var s = "t1;" + n + ";" + lat0 + "," + lon0 + ";";
        for (var i = 1; i < n; i++) {
            s += enc(dlat) + enc(dlon);
        }
        return s;
    }

    // L-shaped track: (43.0, -2.0) -> east to (43.0, -1.9) -> north to (43.1, -1.9)
    function lShape() as Array<Array<Float> > {
        return RouteTrack.decode("t1;3;430000,-20000;gAvovogA") as Array<Array<Float> >;
    }
}

(:test)
function testTrackDecode(logger as Test.Logger) as Boolean {
    var t = TK.lShape();
    Test.assertEqualMessage(t[0].size(), 3, "3 points");
    Test.assertMessage(near(t[0][0], 43.0, 0.00001) && near(t[1][0], -2.0, 0.00001), "point 0");
    Test.assertMessage(near(t[0][1], 43.0, 0.00001) && near(t[1][1], -1.9, 0.00001), "point 1 east");
    Test.assertMessage(near(t[0][2], 43.1, 0.00001) && near(t[1][2], -1.9, 0.00001), "point 2 north");
    Test.assertEqualMessage(TK.enc(1000), "vo", "encoder");
    var b = RouteTrack.decode(TK.make(41, 430000, -30000, 0, 144)) as Array<Array<Float> >;
    Test.assertEqualMessage(b[0].size(), 41, "41 points");
    Test.assertMessage(near(b[1][40], -30000 / 10000.0 + 40 * 0.0144, 0.0001), "last lon");
    // negative deltas
    var c = RouteTrack.decode(TK.make(5, 100000, 50000, -130, -7)) as Array<Array<Float> >;
    Test.assertMessage(near(c[0][4], 10.0 - 0.052, 0.0001) && near(c[1][4], 5.0 - 0.0028, 0.0001), "negative steps");
    return true;
}

(:test)
function testTrackDecodeBad(logger as Test.Logger) as Boolean {
    Test.assertMessage(RouteTrack.decode(null) == null, "null");
    Test.assertMessage(RouteTrack.decode("") == null, "empty");
    Test.assertMessage(RouteTrack.decode("t2;3;430000,-20000;gAvovogA") == null, "version");
    Test.assertMessage(RouteTrack.decode("t1;3;430000,-20000;gAvovog") == null, "short data");
    Test.assertMessage(RouteTrack.decode("t1;3;430000,-20000;gAvovo!A") == null, "bad char");
    Test.assertMessage(RouteTrack.decode("t1;3;430000;gAvovogA") == null, "no lon0");
    Test.assertMessage(RouteTrack.decode("t1;x;430000,-20000;gAvovogA") == null, "bad n");
    Test.assertMessage(RouteTrack.decode("t1;1;430000,-20000;") == null, "n < 2");
    return true;
}

(:test)
function testTrackPointAt(logger as Test.Logger) as Boolean {
    var t = TK.lShape();
    var p = RouteTrack.pointAt(t, 19000, 9500);
    Test.assertMessage(near(p[0], 43.0, 0.0001) && near(p[1], -1.9, 0.0001), "middle = point 1");
    p = RouteTrack.pointAt(t, 19000, 14250);
    Test.assertMessage(near(p[0], 43.05, 0.0001) && near(p[1], -1.9, 0.0001), "3/4 of the way");
    p = RouteTrack.pointAt(t, 19000, -5);
    Test.assertMessage(near(p[0], 43.0, 0.0001) && near(p[1], -2.0, 0.0001), "clamped at the start");
    p = RouteTrack.pointAt(t, 19000, 99999);
    Test.assertMessage(near(p[0], 43.1, 0.0001) && near(p[1], -1.9, 0.0001), "clamped at the end");
    return true;
}

(:test)
function testTrackNearest(logger as Test.Logger) as Boolean {
    var t = TK.lShape();
    var r = RouteTrack.nearest(t, 19000, 43.05, -1.89);   // 0.01 deg east of the northbound leg
    Test.assertMessage(near(r[0], 812.0, 10.0), "dist " + r[0]);
    Test.assertMessage(near(r[1], 14250.0, 30.0), "along " + r[1]);
    r = RouteTrack.nearest(t, 19000, 42.99, -2.01);        // before the start: clamped to point 0
    Test.assertMessage(near(r[0], 1377.0, 15.0), "dist start " + r[0]);
    Test.assertMessage(near(r[1], 0.0, 1.0), "along start " + r[1]);
    r = RouteTrack.nearest(t, 19000, 43.0, -1.95);          // on the eastbound leg
    Test.assertMessage(near(r[0], 0.0, 3.0) && near(r[1], 4750.0, 30.0), "on the track " + r[0] + " " + r[1]);
    r = RouteTrack.nearest(t, 19000, 43.1, -1.8);           // past the end
    Test.assertMessage(near(r[1], 19000.0, 1.0), "along end " + r[1]);
    return true;
}

// Synthetic demo route (tools/testdata/demo.gpx, 46991 m) as encoded by the route server (gpxprofile.build).
(:test)
function testTrackDemoRoute(logger as Test.Logger) as Boolean {
    var t = "t1;49;419802,28201;hUgjg7hUgmhpf8hze5g_ergeepgAeyfMe_exfKeleyfJesfgepgLergfe2g9f1hugXhyg2hbg1heg4hbgxhigUhygUhyf_h1fchqewgreogHetfgfHeofJeje3fDeogAexgrfzhxgshhhPg1hKg-hVgZhYgFhXf0hXf4hRgog0hbf1h1fdhre1g8eyg3eugo";
    var trk = RouteTrack.decode(t);
    Test.assertMessage(trk != null, "decodes");
    var tr = trk as Array<Array<Float> >;
    Test.assertEqualMessage(tr[0].size(), 49, "49 points");
    Test.assertMessage(near(tr[0][0], 41.9802, 0.0001) && near(tr[1][0], 2.8201, 0.0001), "starts in Girona");
    for (var k = 1; k < 49; k++) {   // evenly spaced by distance: every step is well under 2 km
        var d = RouteTrack.dist(tr[0][k - 1], tr[1][k - 1], tr[0][k], tr[1][k]);
        Test.assertMessage(d > 0.0 && d < 2000.0, "step " + k + " = " + d);
    }
    // the rider 20 km along the route, 26991 m to go: geometry picks this route and recovers the place
    var p = RouteTrack.pointAt(tr, 46991, 20000);
    var cand = {"id" => "demo", "name" => "demo", "len" => 46991, "t" => t} as Dictionary;
    var r = RouteMatch.find([cand] as Array<Dictionary>, p[0], p[1], 26991.0, null, 20500.0, null);
    Test.assertMessage(r != null, "match");
    Test.assertMessage(near((r as Dictionary)["a"] as Float, 20000.0, 5.0), "a");
    var n = RouteTrack.nearest(tr, 46991, p[0], p[1]);
    Test.assertMessage(n[0] < 5.0 && near(n[1], 20000.0, 700.0), "nearest " + n[0] + " " + n[1]);
    return true;
}

(:test)
function testStartOfLoop(logger as Test.Logger) as Boolean {
    // loop of 4400 m: east, north, west, back to 0.001 deg (~80 m) west of the start
    var loop = RouteTrack.decode("t1;5;430000,-20000;" + TK.enc(0) + TK.enc(100) + TK.enc(100) + TK.enc(0)
                                 + TK.enc(0) + TK.enc(-100) + TK.enc(-100) + TK.enc(-10)) as Array<Array<Float> >;
    Test.assertMessage(RouteMatch.startOfLoop(loop, 4400, 43.0, -2.0, 958.0, 0.0), "at the start, small dtd");
    Test.assertMessage(RouteMatch.startOfLoop(loop, 4400, 43.0, -2.0, 958.0, 300.0), "a little odometer");
    Test.assertMessage(!RouteMatch.startOfLoop(loop, 4400, 43.0, -2.0, 958.0, 2200.0), "rode half: really at the finish");
    Test.assertMessage(!RouteMatch.startOfLoop(loop, 4400, 43.0, -2.0, 4300.0, 0.0), "dtd = whole route: a real start");
    Test.assertMessage(!RouteMatch.startOfLoop(loop, 4400, 43.0, -2.0, 2300.0, 0.0), "dtd over half");
    Test.assertMessage(!RouteMatch.startOfLoop(loop, 4400, 43.0, -2.0, 0.0, 0.0), "dtd 0");
    Test.assertMessage(!RouteMatch.startOfLoop(loop, 4400, 43.0, -1.95, 958.0, 0.0), "mid-route position");
    Test.assertMessage(!RouteMatch.startOfLoop(loop, 4400, null, null, 958.0, 0.0), "no position");
    Test.assertMessage(!RouteMatch.startOfLoop(null, 4400, 43.0, -2.0, 958.0, 0.0), "no track");
    Test.assertMessage(!RouteMatch.startOfLoop(loop, 4400, 43.0, -2.0, null, 0.0), "no dtd");
    // one-way track (19000 m) at its finish
    Test.assertMessage(!RouteMatch.startOfLoop(TK.lShape(), 19000, 43.1, -1.9, 958.0, 0.0), "one-way finish");
    Test.assertMessage(!RouteMatch.startOfLoop(TK.lShape(), 19000, 43.0, -2.0, 18900.0, 0.0), "one-way start");
    return true;
}
