import Toybox.Application;
import Toybox.Lang;

// Rules of the pairing / setup flow of the Route field. Pure functions on plain values (no pixels, no state), so
// they run in the foreground and in the background service and are unit tested.
(:background)
module SetupLogic {
    const FETCH_S = 300;      // fetch every 5 min: the shortest interval Connect IQ allows for background events
    const WINDOW_S = 3600;    // after Skip / Done / seen the server is still contacted for this long (a pairing in progress)

    // Storage keys that "Reset Unf*cked route data" (Settings menu) deletes: the route list, the pairing reply, the last fetch
    // result, the rider's acknowledgements of the setup screen (they open / close the fetch window) and "app" (PhoneApp). NOT the device token
    // `dev`, so the server keeps recognising the Edge. One list: add a new route-related key here.
    const RESET_KEYS = ["routes", "su", "net", "skip", "done", "seen", "app", "rv"] as Array<String>;

    const TAP_NONE = 0;
    const TAP_SKIP = 1;
    const TAP_OPEN = 2;       // the profile area while the checklist / "tap to add profile" shows: opens the setup screen
    const TAP_DONE = 3;

    // Buttons of the setup screen.
    const BTN_SKIP = 0;       // one full-width Skip (no code yet)
    const BTN_BOTH = 1;       // Skip and Done side by side (code shown)

    // What the rider has done with the setup screen. The latest of the stored `skip` / `done` / `seen` times wins.
    const ACK_NONE = 0;       // never seen it
    const ACK_SEEN = 1;       // a code was on screen for SEEN_S (or the rider reopened it): never opens by itself again
    const ACK_DONE = 2;       // tapped DONE: "I scanned it, continue in the background"
    const ACK_SKIP = 3;

    const SEEN_S = 5;         // seconds a code must be on screen to count as seen
    const CODE_MAX_AGE_S = 360;   // a cached code is shown for this long after the last reply (fetches run every 300 s)
    const UPLOAD_WAIT_S = 600;    // after Done on the paired QR screen the countdown shows this long (an upload may be on its way)
    const DRAW_GAP_MS = 3000; // longer without a draw: the screen was not on show in between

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

    // May the background contact the server now? Always while nothing was acknowledged or once paired; after Skip / Done / seen only for WINDOW_S (skipAt = start of that window, epoch s).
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

    // Which buttons the setup screen has; st = SetupModel.state() (2 = code shown).
    function buttons(st as Number) as Number {
        return (st == 2) ? BTN_BOTH : BTN_SKIP;
    }

    // The line under the caption (paired or not): a code but no QR (no public address on the server) = type it on the site.
    function setupLine(st as Number, hasQr as Boolean) as String {
        return (st == 2 && !hasQr) ? "Enter this code on the site" : "Scan and add your GPX";
    }

    // The grey line under the buttons.
    function setupHint(st as Number) as String {
        return (st == 2) ? "Added the GPX? Tap Done" : "Everything else works without it";
    }

    // Did the rider close the paired QR screen with Done at `at` (epoch s) not long ago? Then an upload may be on its way.
    function uploadWaiting(at as Number or Null, now as Number) as Boolean {
        return at != null && now >= at && now - at < UPLOAD_WAIT_S;
    }

    // May a pairing code be shown? at = epoch s of the last successful reply (null: an old entry without it), live = a reply
    // arrived in this run and fetches go on. A code the server may have used since (a cached one, a phone gone for long)
    // counts as unknown; a clock set backwards (at > now) counts as stale.
    function codeFresh(at as Number or Null, now as Number, live as Boolean) as Boolean {
        if (at == null || at > now) {
            return false;
        }
        return live || now - at <= CODE_MAX_AGE_S;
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

    // What does a tap at (x, y) do? Only taps on the Skip / Done buttons (while the setup screen shows; skipRect / doneRect
    // are null when the screen has no such button) or in the profile area while it is tappable are ours; everything else stays with Garmin's
    // own page controls.
    function tapAction(showing as Boolean, areaTappable as Boolean, x as Number, y as Number,
                       skipRect as Array<Number> or Null, doneRect as Array<Number> or Null, areaRect as Array<Number>) as Number {
        if (showing) {
            if (skipRect != null && inRect(x, y, skipRect)) {
                return TAP_SKIP;
            }
            return (doneRect != null && inRect(x, y, doneRect)) ? TAP_DONE : TAP_NONE;
        }
        if (areaTappable && inRect(x, y, areaRect)) {
            return TAP_OPEN;
        }
        return TAP_NONE;
    }

    // Start of the window after Skip / Done / seen (epoch s, the latest of the three stored times) and the paired flag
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
