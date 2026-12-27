import Toybox.Lang;
import Toybox.Math;

// Auto-pick of the stored route that belongs to the active course. Pure functions, no state.
// A candidate is a Dictionary with at least "len" (route length, m); other keys are carried through untouched.
module RouteMatch {
    const TOL_PCT = 5;   // allowed |len - course length| as % of the course length

    // Best candidate: smallest length difference within TOL_PCT; ties -> the earlier one (server sends newest first).
    // courseLen = elapsed distance + distance to destination, m. null when nothing matches.
    function pick(cands as Array<Dictionary>, courseLen as Number) as Dictionary or Null {
        if (courseLen <= 0) {
            return null;
        }
        var best = null as Dictionary or Null;
        var bestDiff = 0;
        for (var i = 0; i < cands.size(); i++) {
            var len = cands[i]["len"];
            if (!(len instanceof Number)) {
                continue;
            }
            var diff = len - courseLen;
            diff = (diff < 0) ? -diff : diff;
            if (diff * 100 <= courseLen * TOL_PCT && (best == null || diff < bestDiff)) {
                best = cands[i];
                bestDiff = diff;
            }
        }
        return best;
    }

    // Can a stored route of `len` m be the course the Edge still has `toGo` m of? No when it is clearly shorter: the margin
    // covers the way to the course (`off`) and a different measuring.
    function tooShort(len as Object or Null, toGo as Numeric, off as Numeric or Null) as Boolean {
        if (!(len instanceof Number)) {
            return false;
        }
        var margin = (len / 10 > 3000) ? len / 10 : 3000;
        return toGo > len + margin + ((off != null) ? off : 0);
    }

    // Provisional pick by the Edge's destination name (course end name, e.g. "Hill Summit") before the rider is on the
    // course: the candidate whose name contains `name` (case-insensitive). Exactly one distinct name must match
    // (the same route listed twice counts once); names under 4 chars are too vague. null otherwise.
    function pickByName(cands as Array<Dictionary>, name as String or Null) as Dictionary or Null {
        if (name == null || name.length() < 4) {
            return null;
        }
        var key = name.toLower();
        var hit = null as Dictionary or Null;
        var hitName = "";
        for (var i = 0; i < cands.size(); i++) {
            var n = cands[i]["name"];
            if (!(n instanceof String) || (n.toLower().find(key) == null)) {
                continue;
            }
            if (hit == null) {
                hit = cands[i];
                hitName = n;
            } else if (!hitName.equals(n)) {
                return null;   // ambiguous
            }
        }
        return hit;
    }

    // Sticky identity of a matched route: name and length (a GPX uploaded again gets a new id but keeps both).
    function keyOf(c as Dictionary) as String {
        var n = c["name"];
        var len = c["len"];
        return ((n instanceof String) ? n : "?") + ":" + ((len instanceof Number) ? len.format("%d") : "?");
    }

    // The newest candidate with this key (the server lists the newest first, so the first hit), null = none. After a
    // re-upload the old and the new copy share the key; all server data (p, e, t, s, c, hi, lo) must come from this one.
    function newestWithKey(cands as Array<Dictionary>, key as String) as Dictionary or Null {
        for (var i = 0; i < cands.size(); i++) {
            if (keyOf(cands[i]).equals(key)) {
                return cands[i];
            }
        }
        return null;
    }

    // Do two candidates carry the same profile data (p, e, hi, lo)? If not, the loaded route must be reloaded.
    function sameProfileData(a as Dictionary, b as Dictionary) as Boolean {
        var ks = ["p", "e", "hi", "lo"] as Array<String>;
        for (var i = 0; i < ks.size(); i++) {
            var x = a[ks[i]] as Object or Null;
            var y = b[ks[i]] as Object or Null;
            if (x == null ? y != null : !(x as Object).equals(y)) {
                return false;
            }
        }
        return true;
    }

    // Length (m) from a "v1;<L>;..." profile string; 0 if unknown.
    function profileLen(p as String or Null) as Number {
        if (p == null || p.length() < 4) {
            return 0;
        }
        if (!(p.substring(0, 3) as String).equals("v1;")) {
            return 0;
        }
        var rest = p.substring(3, p.length()) as String;
        var i = rest.find(";");
        if (i == null) {
            return 0;
        }
        var n = (rest.substring(0, i) as String).toNumber();
        return (n != null) ? n : 0;
    }

    // ---- Geometry matching (candidates with a coarse track "t", see RouteTrack). Rider position lat/lon may be null.
    // A candidate may carry the decoded track under "trk" (cache owned by the caller); otherwise "t" is decoded here.

    const OFF_MIN = 50;   // m: off-course distance above which the rider is "away from the course"

    function trackOf(c as Dictionary) as Array<Array<Float> > or Null {
        var k = c["trk"];
        if (k instanceof Array) {
            return k as Array<Array<Float> >;
        }
        var t = c["t"];
        return (t instanceof String) ? RouteTrack.decode(t) : null;
    }

    const LOOP_DTD_MAX = 2000;    // m: a "to go" this small at the start of a loop is Garmin's path to the start
    const LOOP_START_R = 1000;    // m: the rider counts as being at the start within this distance of the first point
    const JOINED_POS = 1000;      // m: a position further along than this is real progress on the route

    // Start of a loop: start and finish are close, so a rider at the start may get a small dtd (Garmin's path to the
    // start) that looks like "almost finished". True when dtd is small (<= LOOP_DTD_MAX and under half the route), the
    // rider is within LOOP_START_R of the first point and has not ridden half of the route (odometer `done`: a rider
    // who really rode the loop is at the finish). False without a track or position.
    function startOfLoop(trk as Array<Array<Float> > or Null, len as Numeric, lat as Float or Null, lon as Float or Null,
                         dtd as Numeric or Null, done as Numeric) as Boolean {
        if (trk == null || lat == null || lon == null || dtd == null || len <= 0) {
            return false;
        }
        if (dtd <= 0 || dtd > LOOP_DTD_MAX || dtd * 2 >= len || done * 2 >= len) {
            return false;
        }
        var p = RouteTrack.pointAt(trk, len, 0);
        return RouteTrack.dist(lat, lon, p[0], p[1]) <= LOOP_START_R;
    }

    // Is a position along the route (m) real progress, i.e. not just the start of it?
    function joinedAt(pos as Numeric) as Boolean {
        return pos > JOINED_POS;
    }

    const JUMP = 1500;            // m: the place on the route may differ by this much from last place + ridden

    // Out and back on the same road (the first and the last km of a route): a few metres beside it the Edge may take the other
    // pass and report the distance to go from there, so the place jumps to the end of the route (or back to its start).
    // garmin = the place from that distance; last = the last place we believed, ridden = m ridden since; done = odometer.
    // Returns the place to show instead, or null = believe the Edge. Ours is kept only when all three hold:
    //  - the Edge's place cannot be reached: more than JUMP before `last` or beyond last + ridden,
    //  - the rider still is where we think: near the track between `last` and last + ridden (a real shortcut or a turn for
    //    home fails this after about a km, then the Edge is believed),
    //  - ours fits the odometer better (so a wrong first place never sticks).
    function keepPlace(trk as Array<Array<Float> > or Null, len as Number, lat as Float or Null, lon as Float or Null,
                       garmin as Numeric, last as Numeric, ridden as Numeric, done as Numeric) as Number or Null {
        if (trk == null || lat == null || lon == null || len <= 0 || last < 0 || ridden < 0) {
            return null;
        }
        var place = last + ridden;
        if (garmin >= last - JUMP && garmin <= place + JUMP) {
            return null;
        }
        place = (place > len) ? len : place;
        var tol = maxN(500, len * 0.015);   // the track is coarse: 49 points
        var p = RouteTrack.pointAt(trk, len, place);
        if (RouteTrack.dist(lat, lon, p[0], p[1]) > tol) {   // less far than ridden (a detour, a cafe): the nearest place on the way
            var n = RouteTrack.nearestIn(trk, len, lat, lon, (last > JUMP) ? last - JUMP : 0, place);
            if (n[0] > tol) {
                return null;
            }
            place = n[1];
        }
        var ours = place - done;
        var theirs = garmin - done;
        ours = (ours < 0) ? -ours : ours;
        theirs = (theirs < 0) ? -theirs : theirs;
        return (ours < theirs) ? place.toNumber() : null;
    }

    function maxN(a as Numeric, b as Numeric) as Numeric {
        return (a > b) ? a : b;
    }

    // Does the candidate fit the rider's on-course state (dtd > 0)? Returns [d, a] or null.
    // With a track and a position: a = len - dtd is the rider's place along the route; the point at a must be within
    // off + max(800 m, 3% len) of the rider (tolerates the coarse track and a rider just beside the course).
    // Without a track or position: the length rule (done + dtd within TOL_PCT of len); d = length difference.
    function check(c as Dictionary, lat as Float or Null, lon as Float or Null, dtd as Numeric, off as Numeric or Null,
                   done as Numeric) as Array<Float> or Null {
        var len = c["len"];
        if (!(len instanceof Number) || len <= 0) {
            return null;
        }
        var trk = (lat != null && lon != null) ? trackOf(c) : null;
        if (trk != null && lat != null && lon != null) {
            var a = len - dtd;
            if (a < -maxN(500, len * 0.03)) {
                return null;
            }
            a = (a < 0) ? 0 : ((a > len) ? len : a);
            var p = RouteTrack.pointAt(trk, len, a);
            var d = RouteTrack.dist(lat, lon, p[0], p[1]);
            var o = (off != null && off > 0) ? off : 0;
            if (d <= o + maxN(800, len * 0.03)) {
                return [d, a.toFloat()] as Array<Float>;
            }
            return null;
        }
        var cl = done + dtd;
        var diff = len - cl;
        diff = (diff < 0) ? -diff : diff;
        if (cl > 0 && diff * 100 <= cl * TOL_PCT) {
            return [diff.toFloat(), (len - dtd).toFloat()] as Array<Float>;
        }
        return null;
    }

    // Which stored route is the active course? Returns {"cand" => Dictionary, "how" => "GEO" | "LEN" | "PROV-GEO" |
    // "PROV-NAME" | "NAME", "d" => Float m, "a" => Float m, "prov" => Boolean} or null.
    //  dtd > 0 (on the course): GEO = smallest `check` distance among candidates with a track; candidates without a
    //    track (or no position at all): LEN = the old length rule.
    //  dtd not > 0 but off > OFF_MIN (course active, rider away from it; needs a position): tracked candidates whose
    //    nearest-point distance equals off within max(300 m, 20%): one -> PROV-GEO; several -> PROV-NAME (unique name
    //    containing destName among them) else null. No tracked hit: NAME over candidates without a track.
    //    Without a position: NAME over all candidates (the old provisional rule).
    //  Otherwise (off 0 / null: the Edge is not ready) null.
    function find(cands as Array<Dictionary>, lat as Float or Null, lon as Float or Null, dtd as Numeric or Null,
                  off as Numeric or Null, done as Numeric, destName as String or Null) as Dictionary or Null {
        var hasPos = (lat != null && lon != null);
        if (dtd != null && dtd > 0) {
            var best = null as Dictionary or Null;
            var bestR = null as Array<Float> or Null;
            var lenBest = null as Dictionary or Null;
            var lenR = null as Array<Float> or Null;
            for (var i = 0; i < cands.size(); i++) {
                var r = check(cands[i], lat, lon, dtd, off, done);
                if (r == null) {
                    continue;
                }
                var geo = hasPos && trackOf(cands[i]) != null;
                if (geo) {
                    if (bestR == null || r[0] < bestR[0]) {
                        best = cands[i];
                        bestR = r;
                    }
                } else if (lenR == null || r[0] < lenR[0]) {
                    lenBest = cands[i];
                    lenR = r;
                }
            }
            if (best != null && bestR != null) {
                return {"cand" => best, "how" => "GEO", "d" => bestR[0], "a" => bestR[1], "prov" => false};
            }
            if (lenBest != null && lenR != null) {
                return {"cand" => lenBest, "how" => "LEN", "d" => lenR[0], "a" => lenR[1], "prov" => false};
            }
            return null;
        }
        if (off == null || off <= OFF_MIN) {
            return null;
        }
        if (!hasPos || lat == null || lon == null) {
            var np = pickByName(cands, destName);
            return (np != null) ? {"cand" => np, "how" => "NAME", "d" => 0.0, "a" => 0.0, "prov" => true} : null;
        }
        var hits = [] as Array<Dictionary>;
        var hitD = [] as Array<Float>;
        var plain = [] as Array<Dictionary>;
        var tol = maxN(300, off * 0.2);
        for (var i = 0; i < cands.size(); i++) {
            var len = cands[i]["len"];
            var trk = trackOf(cands[i]);
            if (trk == null || !(len instanceof Number) || len <= 0) {
                plain.add(cands[i]);
                continue;
            }
            var n = RouteTrack.nearest(trk, len, lat, lon);
            var e = n[0] - off;
            if ((e < 0) ? -e <= tol : e <= tol) {
                hits.add(cands[i]);
                hitD.add(n[0]);
            }
        }
        if (hits.size() == 1) {
            return {"cand" => hits[0], "how" => "PROV-GEO", "d" => hitD[0], "a" => 0.0, "prov" => true};
        }
        if (hits.size() > 1) {
            var nm = pickByName(hits, destName);
            return (nm != null) ? {"cand" => nm, "how" => "PROV-NAME", "d" => 0.0, "a" => 0.0, "prov" => true} : null;
        }
        var pn = pickByName(plain, destName);
        return (pn != null) ? {"cand" => pn, "how" => "NAME", "d" => 0.0, "a" => 0.0, "prov" => true} : null;
    }
}
