import Toybox.Lang;
import Toybox.Math;

// Coarse track of a stored route (server key "t"): "t1;<n>;<lat0>,<lon0>;<data>".
// n points evenly spaced by distance along the route (point k at len * k / (n - 1)); coordinates in units of 1e-4 degree;
// lat0, lon0 = plain signed ints of point 0; data = for points 1..n-1 the deltas to the previous point (dlat, dlon),
// each 2 chars: v = idx(c0) * 64 + idx(c1) - 2048 with the same alphabet as the elevation shape ("e1": A-Za-z0-9-_).
// A decoded track is `[lats, lons]` (Float degrees). Pure functions; used to tell WHICH stored route the rider is on.
module RouteTrack {
    const M_PER_DEG = 111195.0;

    // Index of a base64url-like char, -1 if not in the alphabet.
    function b64(c as Char) as Number {
        var x = c.toNumber();
        if (x >= 65 && x <= 90) {
            return x - 65;
        } else if (x >= 97 && x <= 122) {
            return x - 97 + 26;
        } else if (x >= 48 && x <= 57) {
            return x - 48 + 52;
        } else if (x == 45) {
            return 62;
        } else if (x == 95) {
            return 63;
        }
        return -1;
    }

    // null when the text is not a valid "t1" track.
    function decode(t as String or Null) as Array<Array<Float> > or Null {
        if (t == null) {
            return null;
        }
        var parts = splitString(t, ";");
        if (parts.size() != 4 || !parts[0].equals("t1")) {
            return null;
        }
        var n = parts[1].toNumber();
        if (n == null || n < 2 || n > 200) {
            return null;
        }
        var ll = splitString(parts[2], ",");
        if (ll.size() != 2) {
            return null;
        }
        var la = ll[0].toNumber();
        var lo = ll[1].toNumber();
        if (la == null || lo == null) {
            return null;
        }
        var chars = parts[3].toCharArray();
        if (chars.size() != 4 * (n - 1)) {
            return null;
        }
        var lats = new [n] as Array<Float>;
        var lons = new [n] as Array<Float>;
        lats[0] = la / 10000.0;
        lons[0] = lo / 10000.0;
        for (var k = 1; k < n; k++) {
            var b = 4 * (k - 1);
            var a0 = b64(chars[b]);
            var a1 = b64(chars[b + 1]);
            var o0 = b64(chars[b + 2]);
            var o1 = b64(chars[b + 3]);
            if (a0 < 0 || a1 < 0 || o0 < 0 || o1 < 0) {
                return null;
            }
            la += a0 * 64 + a1 - 2048;
            lo += o0 * 64 + o1 - 2048;
            lats[k] = la / 10000.0;
            lons[k] = lo / 10000.0;
        }
        return [lats, lons] as Array<Array<Float> >;
    }

    // Position at `along` metres of a route `len` m long (clamped to the ends): [lat, lon].
    function pointAt(track as Array<Array<Float> >, len as Numeric, along as Numeric) as Array<Float> {
        var lats = track[0];
        var lons = track[1];
        var segs = lats.size() - 1;
        var f = (len > 0) ? along.toFloat() / len.toFloat() * segs : 0.0;
        f = (f < 0.0) ? 0.0 : ((f > segs) ? segs.toFloat() : f);
        var i = f.toNumber();
        if (i >= segs) {
            i = segs - 1;
        }
        var u = f - i;
        return [lats[i] + (lats[i + 1] - lats[i]) * u, lons[i] + (lons[i + 1] - lons[i]) * u] as Array<Float>;
    }

    // Distance in metres between two positions (equirectangular, fine for a few hundred km).
    function dist(lat1 as Float, lon1 as Float, lat2 as Float, lon2 as Float) as Float {
        var kx = Math.cos(lat1 * Math.PI / 180.0) * M_PER_DEG;
        var dx = (lon2 - lon1) * kx;
        var dy = (lat2 - lat1) * M_PER_DEG;
        return Math.sqrt(dx * dx + dy * dy).toFloat();
    }

    // Closest point of the polyline to (lat, lon): [distance m, along the route m].
    function nearest(track as Array<Array<Float> >, len as Numeric, lat as Float, lon as Float) as Array<Float> {
        return nearestIn(track, len, lat, lon, 0, len);
    }

    // The same on the stretch [from, to] m of the route only (from <= to, inside the route).
    function nearestIn(track as Array<Array<Float> >, len as Numeric, lat as Float, lon as Float, from as Numeric,
                       to as Numeric) as Array<Float> {
        var lats = track[0];
        var lons = track[1];
        var segs = lats.size() - 1;
        var kx = Math.cos(lat * Math.PI / 180.0) * M_PER_DEG;
        var best = 3.0e38;
        var bestAlong = 0.0;
        var f0 = (len > 0) ? from.toFloat() / len * segs : 0.0;   // the stretch in segments
        var f1 = (len > 0) ? to.toFloat() / len * segs : 0.0;
        var ax = (lons[0] - lon) * kx;
        var ay = (lats[0] - lat) * M_PER_DEG;
        for (var k = 0; k < segs; k++) {
            var bx = (lons[k + 1] - lon) * kx;
            var by = (lats[k + 1] - lat) * M_PER_DEG;
            var dx = bx - ax;
            var dy = by - ay;
            var l2 = dx * dx + dy * dy;
            var u = (l2 > 0.0) ? -(ax * dx + ay * dy) / l2 : 0.0;
            var lo = (f0 - k > 0.0) ? f0 - k : 0.0;
            var hi = (f1 - k < 1.0) ? f1 - k : 1.0;
            u = (u < lo) ? lo : ((u > hi) ? hi : u);
            var px = ax + dx * u;
            var py = ay + dy * u;
            var d2 = px * px + py * py;
            if (lo <= hi && d2 < best) {
                best = d2;
                bestAlong = (k + u) / segs * len;
            }
            ax = bx;
            ay = by;
        }
        return [Math.sqrt(best).toFloat(), bestAlong.toFloat()] as Array<Float>;
    }
}
