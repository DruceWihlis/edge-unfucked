import Toybox.Application;
import Toybox.Lang;

// State of the setup / pairing flow in the foreground (Route field). Pure data + Storage; the drawing is in the device
// folder. Storage keys: `dev` (device token, String), `su` ({"c" code, "s" site, "q" qr, "p" paired 0/1}, last server
// reply), `skip` (epoch seconds of the Skip). The token and the code are never logged.
class SetupModel {
    var urlSet as Boolean = false;
    var owner as Boolean = false;
    var paired as Boolean = false;
    var skipAt as Number or Null = null;
    var timerSeen as Boolean = false;   // the activity timer has run in this activity
    var forced as Boolean = false;      // the rider opened the setup screen with the hint
    var ready as Boolean = false;       // first compute() done: timerSeen is known
    var code as String or Null = null;
    var site as String or Null = null;
    var qr as Dictionary or Null = null;   // QrCode.parse result
    var netErr as Boolean = false;         // the last fetch failed and there is no reply yet
    var persist as Boolean = true;         // false in demo builds: nothing is read from or written to Storage

    function initialize(hasUrl as Boolean, isOwner as Boolean) {
        urlSet = hasUrl;
        owner = isOwner;
    }

    function load() as Void {
        if (!persist) {
            return;
        }
        var s = null;
        var su = null;
        try {
            s = Application.Storage.getValue("skip");
            su = Application.Storage.getValue("su");
        } catch (e) {
            s = null;
            su = null;
        }
        skipAt = (s instanceof Number) ? s : null;
        var net = null;
        try {
            net = Application.Storage.getValue("net");
        } catch (e) {
            net = null;
        }
        netErr = (net instanceof Dictionary) && net["c"] != null;
        if (su instanceof Dictionary) {
            apply(su["c"], su["s"], su["q"], su["p"]);
        }
    }

    // New server data (strings may be null or of the wrong type: then they are ignored).
    function apply(c as Object or Null, s as Object or Null, q as Object or Null, p as Object or Null) as Void {
        code = (c instanceof String && c.length() > 0 && c.length() <= 12) ? c : null;
        site = (s instanceof String && s.length() > 0 && s.length() <= 60) ? s : null;
        qr = (q instanceof String) ? QrCode.parse(q) : null;
        paired = SetupLogic.truthy(p);
        if (code != null || paired) {
            netErr = false;
        }
    }

    function skipped() as Boolean {
        return skipAt != null;
    }

    function show() as Boolean {
        return ready && SetupLogic.showSetup(urlSet, owner, paired, skipped(), timerSeen, forced);
    }

    // 0 = waiting for the first reply, 1 = network error, 2 = code ready
    function state() as Number {
        if (code != null) {
            return 2;
        }
        return netErr ? 1 : 0;
    }

    function skip(now as Number) as Void {
        skipAt = now;
        forced = false;
        if (persist) {
            try {
                Application.Storage.setValue("skip", now);
            } catch (e) {
            }
        }
    }

    // The rider tapped "add profile": show the setup screen again (also mid-ride) and contact the server again.
    function reopen() as Void {
        skipAt = null;
        forced = true;
        if (persist) {
            try {
                Application.Storage.deleteValue("skip");
            } catch (e) {
            }
        }
    }

    function fetchAllowed(now as Number) as Boolean {
        return SetupLogic.fetchAllowed(urlSet, owner, paired, skipAt, now);
    }

    function hint(noProfile as Boolean) as Number {
        return SetupLogic.hint(urlSet, owner, paired, skipped(), noProfile, show());
    }
}
