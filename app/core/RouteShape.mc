import Toybox.Lang;

// Elevation shape of the route for the profile graphic: "e1;<count>;<data>", 2 chars per sample
// (hi*64+lo of round(elevation)+200 m), samples evenly spaced along the route. Made by tools/gpx2profile.py.
// load() precomputes everything the drawing needs once: pixel Y per sample for a profileH high graphic and the
// grade colour per interval (smoothed, short runs merged; steep pieces keep their own colour).
class RouteShape {
    const PROFILE_W = 480;
    const MIN_SPAN = 200;                    // m: the graphic never stands for less, so a flat route looks flat
    var profileH as Number = RouteLayout.PROFILE_H;   // height of the graphic in px

    var minEle as Number = 0;                // lowest / highest sample, m (the shape cuts sharp peaks: see MinMax.pick)
    var maxEle as Number = 0;
    var count as Number = 0;                 // number of samples (intervals = count - 1)
    var ele as Array<Number> = [] as Array<Number>;  // elevation per sample, m
    var xs as Array<Number> = [] as Array<Number>;
    var ys as Array<Number> = [] as Array<Number>;
    var cols as Array<Number> = [] as Array<Number>; // grade colour index 0..5 per interval

    function hasShape() as Boolean {
        return count > 1;
    }

    function load(text as String or Null, lengthM as Number) as Boolean {
        count = 0;
        minEle = 0;
        maxEle = 0;
        ele = [] as Array<Number>;
        xs = [] as Array<Number>;
        ys = [] as Array<Number>;
        cols = [] as Array<Number>;
        if (text == null || lengthM <= 0) {
            return false;
        }
        var parts = splitString(text, ";");
        if (parts.size() != 3 || !parts[0].equals("e1")) {
            return false;
        }
        var n = parts[1].toNumber();
        if (n == null || n < 3) {
            return false;
        }
        var chars = parts[2].toCharArray();
        if (chars.size() != 2 * n) {
            return false;
        }
        var el = new [n] as Array<Number>;
        var lo = 99999;
        var hi = -99999;
        for (var i = 0; i < n; i++) {
            var a = decode(chars[2 * i]);
            var b = decode(chars[2 * i + 1]);
            if (a < 0 || b < 0) {
                return false;
            }
            el[i] = a * 64 + b - 200;
            lo = (el[i] < lo) ? el[i] : lo;
            hi = (el[i] > hi) ? el[i] : hi;
        }
        var segs = n - 1;
        minEle = lo;
        maxEle = hi;
        xs = new [n] as Array<Number>;
        for (var i = 0; i < n; i++) {
            xs[i] = i * PROFILE_W / segs;
        }
        ele = el;
        count = n;
        cols = gradeColors(el, segs, lengthM / segs);
        setHeight(profileH);
        return true;
    }

    // Height of the graphic: the pixel Y of every sample. The grade colours do not depend on it.
    function setHeight(h as Number) as Void {
        profileH = h;
        if (count < 2) {
            ys = [] as Array<Number>;
            return;
        }
        var lo = minEle - 15;
        var hi = maxEle + 15;
        hi = (hi - lo < MIN_SPAN) ? lo + MIN_SPAN : hi;
        ys = new [count] as Array<Number>;
        for (var i = 0; i < count; i++) {
            ys[i] = h - (ele[i] - lo) * h / (hi - lo);
        }
    }

    // Point of the profile line at route fraction f (clamped to 0..1) as [x, y] (y relative to the graphic top): x =
    // f * PROFILE_W, y linearly interpolated between the two neighbouring samples (so a marker sits on the drawn line,
    // also in the first and last interval). Without a shape: [x, 0].
    function pointAt(f as Float) as Array<Number> {
        var g = (f < 0.0) ? 0.0 : ((f > 1.0) ? 1.0 : f);
        var x = (g * PROFILE_W + 0.5).toNumber();
        if (count < 2) {
            return [x, 0] as Array<Number>;
        }
        var segs = count - 1;
        var i = (g * segs).toNumber();
        i = (i >= segs) ? segs - 1 : i;
        x = (x < xs[i]) ? xs[i] : ((x > xs[i + 1]) ? xs[i + 1] : x);
        var dx = xs[i + 1] - xs[i];
        var y = (dx > 0) ? (ys[i] + (ys[i + 1] - ys[i]) * (x - xs[i]).toFloat() / dx + 0.5).toNumber() : ys[i];
        return [x, y] as Array<Number>;
    }

    private const STEEP_IDX = 4;   // red

    private function decode(c as Char) as Number {
        return RouteTrack.b64(c);
    }

    // Grade colour index per interval: grade over 3 samples of the +-2 sample moving average, thresholds
    // ClimbNav.gradeIdx, runs shorter than 3 intervals merged into the previous run (3 passes). Then every interval that is
    // red or pink by itself (STEEP_IDX, not smoothed) gets its colour back: a short brutal ramp must not be averaged away.
    private function gradeColors(ele as Array<Number>, segs as Number, stepM as Number) as Array<Number> {
        var sm = new [segs + 1] as Array<Float>;
        for (var i = 0; i <= segs; i++) {
            var sum = 0;
            var k = 0;
            for (var d = -2; d <= 2; d++) {
                var j = i + d;
                if (j >= 0 && j <= segs) {
                    sum += ele[j];
                    k++;
                }
            }
            sm[i] = sum.toFloat() / k;
        }
        var out = new [segs] as Array<Number>;
        for (var i = 0; i < segs; i++) {
            var a = (i > 1) ? i - 1 : 0;
            var b = (i + 2 < segs) ? i + 2 : segs;
            var g = (sm[b] - sm[a]) / ((b - a) * stepM) * 100.0;
            out[i] = ClimbNav.gradeIdx(g.toFloat());
        }
        for (var pass = 0; pass < 3; pass++) {
            var i = 0;
            while (i < segs) {
                var j = i;
                while (j < segs && out[j] == out[i]) {
                    j++;
                }
                if (j - i < 3) {
                    var c = (i > 0) ? out[i - 1] : ((j < segs) ? out[j] : out[i]);
                    for (var k = i; k < j; k++) {
                        out[k] = c;
                    }
                }
                i = j;
            }
        }
        for (var i = 0; i < segs; i++) {
            var raw = ClimbNav.gradeIdx((ele[i + 1] - ele[i]).toFloat() / stepM * 100.0);
            if (raw >= STEEP_IDX && raw > out[i]) {
                out[i] = raw;
            }
        }
        return out;
    }
}
