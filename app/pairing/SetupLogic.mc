import Toybox.Application;
import Toybox.Lang;

// Rules of the pairing / setup flow of the Route field. Pure functions on plain values (no pixels, no state), so
// they run in the foreground and in the background service and are unit tested.
(:background)
module SetupLogic {
    const FETCH_S = 900;      // paired: fetch every 15 min
    const PAIRING_S = 300;    // not paired yet: every 5 min (the platform minimum), so a new pairing shows up quickly
    const WINDOW_S = 3600;    // after Skip the server is still contacted for this long (a pairing in progress)

    const TAP_NONE = 0;
    const TAP_SKIP = 1;
    const TAP_OPEN = 2;       // the "tap to add profile" hint

    const HINT_NONE = 0;
    const HINT_ADD = 1;       // "TAP TO ADD PROFILE": opens the setup screen
    const HINT_UPLOAD = 2;    // "Upload this route at <site>": already paired, nothing to tap

    // Public (device pairing) mode: a server is configured and there is no owner token baked in.
    function pairingMode(urlSet as Boolean, owner as Boolean) as Boolean {
        return urlSet && !owner;
    }

    // Full-screen setup screen: only in pairing mode, before pairing, not skipped, and only before the activity timer
    // ever started (`forced` = the rider asked for it with the hint, even mid-ride).
    function showSetup(urlSet as Boolean, owner as Boolean, paired as Boolean, skipped as Boolean,
                       timerSeen as Boolean, forced as Boolean) as Boolean {
        return pairingMode(urlSet, owner) && !paired && !skipped && (forced || !timerSeen);
    }

    // May the background contact the server now? Owner builds always; pairing mode: always while not skipped or once
    // paired; after Skip only for WINDOW_S (skipAt = epoch seconds of the Skip).
    function fetchAllowed(urlSet as Boolean, owner as Boolean, paired as Boolean, skipAt as Number or Null,
                          now as Number) as Boolean {
        if (!urlSet) {
            return false;
        }
        if (owner || paired || skipAt == null) {
            return true;
        }
        return now >= skipAt && now - skipAt < WINDOW_S;
    }

    function intervalS(paired as Boolean) as Number {
        return paired ? FETCH_S : PAIRING_S;
    }

    // 401 on a stored device token: forget it and register again. Never for the owner token (nothing to re-register).
    function reRegister(httpCode as Number, usedStoredDevice as Boolean) as Boolean {
        return httpCode == 401 && usedStoredDevice;
    }

    // Can the server ever deliver routes for this device? (Owner builds, or a paired device.)
    function expectsRoutes(urlSet as Boolean, owner as Boolean, paired as Boolean) as Boolean {
        return urlSet && (owner || paired);
    }

    // The quiet line in the empty profile area. `noProfile` = a course is active and has no profile.
    function hint(urlSet as Boolean, owner as Boolean, paired as Boolean, skipped as Boolean, noProfile as Boolean,
                  showing as Boolean) as Number {
        if (!pairingMode(urlSet, owner) || showing) {
            return HINT_NONE;
        }
        if (paired) {
            return noProfile ? HINT_UPLOAD : HINT_NONE;
        }
        return (skipped || noProfile) ? HINT_ADD : HINT_NONE;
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

    // What does a tap at (x, y) do? Only taps on the Skip area (while the setup screen shows) or on the hint (when it
    // is the tappable one) are ours; everything else stays with Garmin's own page controls.
    function tapAction(showing as Boolean, hintKind as Number, x as Number, y as Number, skipRect as Array<Number>,
                       hintRect as Array<Number>) as Number {
        if (showing) {
            return inRect(x, y, skipRect) ? TAP_SKIP : TAP_NONE;
        }
        if (hintKind == HINT_ADD && inRect(x, y, hintRect)) {
            return TAP_OPEN;
        }
        return TAP_NONE;
    }

    // The Skip time and the paired flag as last stored by the foreground (readable in the background service too).
    function storedSkip() as Number or Null {
        try {
            var v = Application.Storage.getValue("skip");
            return (v instanceof Number) ? v : null;
        } catch (e) {
            return null;
        }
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
