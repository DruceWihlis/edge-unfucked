import Toybox.Lang;

// Foreground polling of the route server while the Route field waits for something (a pairing, a route). Pure functions on
// plain values (unit tested). A data field may call Communications.makeWebRequest from the foreground (API 5.0.0+), so
// the 5 min wait of the background temporal event is only the fallback. One request in flight at most; 10 s between
// tries, 30 s after a failed one (-104 phone not connected, -300 timeout, ...).
(:background)
module FgPoll {
    const OK_S = 10;       // seconds between two tries
    const ERR_S = 30;      // seconds between two tries after a failed one
    const STUCK_S = 30;    // a request in flight for this long is given up (its callback never came)

    const POLL_NONE = 0;   // not polling
    const POLL_IDLE = 1;  // polling, waiting for the next try
    const POLL_BUSY = 2;   // a request is in flight

    function delayS(fails as Number) as Number {
        return (fails > 0) ? ERR_S : OK_S;
    }

    // Is the field waiting for data the server may have? Unpaired: for the pairing (the code on screen / the first reply).
    // Paired: only without a matched route and only while a route is missing: none stored yet, a QR was closed with Done
    // a moment ago, or the rider is away from the course with nothing matching it. courseSkip = the rider skipped this course. qrOpen = the setup screen is up and has no code to show yet: ask at once,
    // whatever is stored. surfWait = the matched route still waits for its
    // surface (see surfaceWait): the poll goes on after the match until it arrives.
    function wanted(urlSet as Boolean, allowed as Boolean, paired as Boolean, matched as Boolean, nRoutes as Number,
                    uploadWaiting as Boolean, awayNoMatch as Boolean, courseSkip as Boolean, surfWait as Boolean, qrOpen as Boolean) as Boolean {
        if (!urlSet || !allowed) {
            return false;
        }
        if (!paired) {
            return true;
        }
        if (matched) {
            return surfWait;
        }
        if (qrOpen) {
            return true;
        }
        if (courseSkip) {
            return false;
        }
        return nRoutes == 0 || uploadWaiting || awayNoMatch;
    }

    // Look for the Android app although the server may not be asked (not paired, the 1 h window is over)? Only while a course without a
    // match is on and a phone is there. The app is on the phone itself, so this bothers nobody; without it a restart of the Edge
    // that lost our Storage left the rider with "Tap to add elevation" until a tap (docs/findings.md).
    function appOnly(urlSet as Boolean, allowed as Boolean, matched as Boolean, active as Boolean, phone as Boolean,
                     courseSkip as Boolean) as Boolean {
        return urlSet && !allowed && !matched && active && phone && !courseSkip;
    }

    // Wait for the surface of the matched route? The reply of the server marks a route whose surface is still being computed
    // with "sp":1 (it drops the mark when done, failed or after 10 min); a route that has its surface does not wait.
    function surfaceWait(matched as Boolean, hasSurface as Boolean, sp as Object or Null) as Boolean {
        return matched && !hasSurface && sp instanceof Number && sp == 1;
    }

    // Start a request now? flightAt = ms the request in flight started (null: none), lastAt = ms the last one started
    // (null: never), fails = failed tries in a row.
    function due(wanted as Boolean, flightAt as Number or Null, lastAt as Number or Null, fails as Number,
                 now as Number) as Boolean {
        if (!wanted) {
            return false;
        }
        if (flightAt != null && now - flightAt < STUCK_S * 1000) {
            return false;
        }
        return lastAt == null || now - lastAt >= delayS(fails) * 1000;
    }

    // Seconds until the next try (0 = now), for the countdown on the "Couldn't reach the server" screen.
    function nextIn(lastAt as Number or Null, fails as Number, now as Number) as Number {
        if (lastAt == null) {
            return 0;
        }
        var left = delayS(fails) - (now - lastAt) / 1000;
        return (left < 0) ? 0 : left;
    }

    function pollState(active as Boolean, busy as Boolean) as Number {
        return !active ? POLL_NONE : (busy ? POLL_BUSY : POLL_IDLE);
    }

    // The failed tries in a row after a reply of RouteFetcher (a "neterr" counts, everything else is a working link).
    function failsAfter(fails as Number, replyType as Object or Null) as Number {
        return "neterr".equals(replyType) ? fails + 1 : 0;
    }
}
