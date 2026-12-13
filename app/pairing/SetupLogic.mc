import Toybox.Application;
import Toybox.Lang;

// Rules of the pairing / setup flow of the Route field. Pure functions on plain values (no pixels, no state), so
// they run in the foreground and in the background service and are unit tested.
(:background)
module SetupLogic {
    const FETCH_S = 300;      // fetch every 5 min: the shortest interval Connect IQ allows for background events
    const WINDOW_S = 3600;    // after Skip / DONE / seen the server is still contacted for this long (a pairing in progress)

    const TAP_NONE = 0;
    const TAP_SKIP = 1;
    const TAP_OPEN = 2;       // the status line in the profile area: opens the setup screen
    const TAP_DONE = 3;

    // What the rider has done with the setup screen. The latest of the stored `skip` / `done` / `seen` times wins.
    const ACK_NONE = 0;       // never seen it
    const ACK_SEEN = 1;       // a code was on screen for SEEN_S (or the rider reopened it): never opens by itself again
    const ACK_DONE = 2;       // tapped DONE: "I scanned it, continue in the background"
    const ACK_SKIP = 3;

    const SEEN_S = 5;         // seconds a code must be on screen to count as seen
    const DRAW_GAP_MS = 3000; // longer without a draw: the screen was not on show in between

    // The quiet status in the profile area (at most two lines).
    const STATUS_NONE = 0;
    const STATUS_ADD = 1;     // "TAP TO ADD PROFILE" (tap opens setup)
    const STATUS_WAIT = 2;    // "WAITING FOR YOUR ROUTE" + next check / phone (tap opens setup)
    const STATUS_UPLOAD = 3;  // paired, no profile for this course: where to upload (text only)

    function ackKind(skipAt as Number or Null, doneAt as Number or Null, seenAt as Number or Null) as Number {
        var kind = ACK_NONE;
        var at = -1;
        if (seenAt != null) {
            kind = ACK_SEEN;
            at = seenAt;
        }
        if (doneAt != null && doneAt >= at) {
            kind = ACK_DONE;
            at = doneAt;
        }
        if (skipAt != null && skipAt >= at) {
            kind = ACK_SKIP;
        }
        return kind;
    }

    // Start of the 1 h window (epoch s) or null.
    function ackAt(skipAt as Number or Null, doneAt as Number or Null, seenAt as Number or Null) as Number or Null {
        var at = null;
        var all = [skipAt, doneAt, seenAt] as Array<Number or Null>;
        for (var i = 0; i < 3; i++) {
            var v = all[i];
            if (v != null && (at == null || v > at)) {
                at = v;
            }
        }
        return at;
    }

    function windowOpen(winAt as Number or Null, now as Number) as Boolean {
        return winAt != null && now >= winAt && now - winAt < WINDOW_S;
    }

    // May the setup screen open by itself? Only for a rider who has not seen it yet, not paired, before the activity
    // timer ever ran in this field. Re-creating the field, a restart or a 401 re-registration change none of the inputs
    // (the ack is stored), so once seen it never opens again by itself.
    function autoOpen(urlSet as Boolean, paired as Boolean, ack as Number, timerSeen as Boolean) as Boolean {
        return urlSet && !paired && ack == ACK_NONE && !timerSeen;
    }

    // Since when (ms) has a code been on screen without a gap? prev = earlier value, last = time of the previous draw.
    function seenSince(prev as Number or Null, last as Number, now as Number, hasCode as Boolean) as Number or Null {
        if (!hasCode) {
            return null;
        }
        if (prev == null || now - last > DRAW_GAP_MS) {
            return now;
        }
        return prev;
    }

    function seenEnough(since as Number or Null, now as Number) as Boolean {
        return since != null && now - since >= SEEN_S * 1000;
    }

    // Which status line (see STATUS_*). noProfile = a course is active and no uploaded route matches.
    function status(urlSet as Boolean, paired as Boolean, ack as Number, winAt as Number or Null, now as Number,
                    noProfile as Boolean, showing as Boolean) as Number {
        if (!urlSet || showing) {
            return STATUS_NONE;
        }
        if (paired) {
            return noProfile ? STATUS_UPLOAD : STATUS_NONE;
        }
        if (ack == ACK_NONE) {
            return noProfile ? STATUS_ADD : STATUS_NONE;
        }
        if (ack == ACK_SKIP) {
            return STATUS_ADD;
        }
        return windowOpen(winAt, now) ? STATUS_WAIT : STATUS_ADD;
    }

    // Second line of the waiting status: the countdown only while a fetch is really scheduled.
    function waitSub(phone as Boolean, scheduled as Boolean, secs as Number) as String {
        if (!phone) {
            return "Connect your phone \u00b7 tap for QR";
        }
        if (scheduled) {
            return "Next check in " + FetchSchedule.countdown(secs) + " \u00b7 tap for QR";
        }
        return "Tap for QR";
    }

    // May the background contact the server now? Always while nothing was acknowledged or once paired; after Skip / DONE / seen only for WINDOW_S (skipAt = start of that window, epoch s).
    function fetchAllowed(urlSet as Boolean, paired as Boolean, skipAt as Number or Null,
                          now as Number) as Boolean {
        if (!urlSet) {
            return false;
        }
        if (paired || skipAt == null) {
            return true;
        }
        return now >= skipAt && now - skipAt < WINDOW_S;
    }

    // 401 on a stored device token: forget it and register again.
    function reRegister(httpCode as Number, usedStoredDevice as Boolean) as Boolean {
        return httpCode == 401 && usedStoredDevice;
    }

    // Can the server ever deliver routes for this device? (A paired device.)
    function expectsRoutes(urlSet as Boolean, paired as Boolean) as Boolean {
        return urlSet && paired;
    }

    // What the setup screen shows before a code exists: 2 = code, 3 = phone not connected, 1 = the last fetch failed
    // (and the phone is connected), 0 = waiting for the first reply.
    function waitState(hasCode as Boolean, phone as Boolean, netErr as Boolean) as Number {
        if (hasCode) {
            return 2;
        }
        if (!phone) {
            return 3;
        }
        return netErr ? 1 : 0;
    }

    // A stored flag: true, or 1 (JSON booleans may arrive as either).
    function truthy(v as Object or Null) as Boolean {
        if (v instanceof Boolean) {
            return v;
        }
        return (v instanceof Number) && v == 1;
    }

    function inRect(x as Number, y as Number, rect as Array<Number>) as Boolean {
        return x >= rect[0] && x < rect[0] + rect[2] && y >= rect[1] && y < rect[1] + rect[3];
    }

    // What does a tap at (x, y) do? Only taps on the SKIP / DONE buttons (while the setup screen shows; doneRect is null
    // while there is no code) or on a tappable status line are ours; everything else stays with Garmin's own page controls.
    function tapAction(showing as Boolean, statusKind as Number, x as Number, y as Number, skipRect as Array<Number>,
                       doneRect as Array<Number> or Null, statusRect as Array<Number>) as Number {
        if (showing) {
            if (inRect(x, y, skipRect)) {
                return TAP_SKIP;
            }
            return (doneRect != null && inRect(x, y, doneRect)) ? TAP_DONE : TAP_NONE;
        }
        if ((statusKind == STATUS_ADD || statusKind == STATUS_WAIT) && inRect(x, y, statusRect)) {
            return TAP_OPEN;
        }
        return TAP_NONE;
    }

    // Start of the window after Skip / DONE / seen (epoch s, the latest of the three stored times) and the paired flag
    // as last stored by the foreground (readable in the background service too).
    function storedNum(key as String) as Number or Null {
        try {
            var v = Application.Storage.getValue(key);
            return (v instanceof Number) ? v : null;
        } catch (e) {
            return null;
        }
    }

    function storedWindow() as Number or Null {
        return ackAt(storedNum("skip"), storedNum("done"), storedNum("seen"));
    }

    function storedPaired() as Boolean {
        try {
            var su = Application.Storage.getValue("su");
            return (su instanceof Dictionary) && truthy(su["p"]);
        } catch (e) {
            return false;
        }
    }
}
