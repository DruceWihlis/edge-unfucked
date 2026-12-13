import Toybox.Application;
import Toybox.Lang;

// State of the setup / pairing flow in the foreground (Route field). Pure data + Storage; the drawing is in the device
// folder. Storage keys: `dev` (device token, String), `su` ({"c" code, "s" site, "q" qr, "p" paired 0/1}, last server
// reply), and three epoch-second times of what the rider did with the screen, the latest one wins and starts the 1 h
// window: `skip` (SKIP), `done` (DONE) and `seen` (a code was on screen for 5 s, or the screen was reopened by a tap).
// `skip` is what earlier versions stored. The token and the code are never logged.
class SetupModel {
    var urlSet as Boolean = false;
    var paired as Boolean = false;
    var skipAt as Number or Null = null;
    var doneAt as Number or Null = null;
    var seenAt as Number or Null = null;
    var timerSeen as Boolean = false;   // the activity timer has run in this activity
    var opened as Boolean = false;      // the full-screen setup is up (opened by itself once, or by a tap)
    var byTap as Boolean = false;       // the rider opened it with the status line, even mid-ride
    var ready as Boolean = false;       // first tick() done: timerSeen is known
    var code as String or Null = null;
    var site as String or Null = null;
    var qr as Dictionary or Null = null;   // QrCode.parse result
    var netErr as Boolean = false;         // the last fetch failed and there is no reply yet
    var errCode as Number or Null = null;  // its HTTP / Connect IQ code (-104 = no phone link)
    var phone as Boolean = true;           // System.getDeviceSettings().phoneConnected, updated each second
    var sched as Boolean = false;          // a background event is really registered
    var nextAt as Number = 0;              // epoch s of the next allowed fetch (countdown)
    var persist as Boolean = true;         // false in demo builds: nothing is read from or written to Storage
    var codeSince as Number or Null = null;   // ms since a code has been on screen without a gap
    var lastDraw as Number = 0;

    function initialize(hasUrl as Boolean) {
        urlSet = hasUrl;
    }

    function load() as Void {
        if (!persist) {
            return;
        }
        var su = null;
        try {
            su = Application.Storage.getValue("su");
        } catch (e) {
            su = null;
        }
        skipAt = SetupLogic.storedNum("skip");
        doneAt = SetupLogic.storedNum("done");
        seenAt = SetupLogic.storedNum("seen");
        var net = null;
        try {
            net = Application.Storage.getValue("net");
        } catch (e) {
            net = null;
        }
        netErr = (net instanceof Dictionary) && net["c"] != null;
        var ec = (net instanceof Dictionary) ? net["c"] : null;
        errCode = (ec instanceof Number) ? ec : null;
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
        if (paired) {
            opened = false;
        }
    }

    function ack() as Number {
        return SetupLogic.ackKind(skipAt, doneAt, seenAt);
    }

    function skipped() as Boolean {
        return ack() == SetupLogic.ACK_SKIP;
    }

    function winAt() as Number or Null {
        return SetupLogic.ackAt(skipAt, doneAt, seenAt);
    }

    // Once per second from compute(). The first call decides whether the screen opens by itself.
    function tick(timerNow as Boolean) as Void {
        if (!ready) {
            ready = true;
            timerSeen = timerNow;
            if (SetupLogic.autoOpen(urlSet, paired, ack(), timerSeen)) {
                opened = true;
            }
            return;
        }
        timerSeen = timerSeen || timerNow;
        if (opened && timerSeen && !byTap) {
            opened = false;   // the ride started: an automatic screen steps aside
        }
    }

    function show() as Boolean {
        return ready && urlSet && !paired && opened;
    }

    // 0 = waiting for the first reply, 1 = server not reached, 2 = code ready, 3 = phone not connected
    function state() as Number {
        return SetupLogic.waitState(code != null, phone, netErr);
    }

    // Called each time the full-screen setup is drawn (ms = System.getTimer(), now = epoch s): a code on screen for
    // SEEN_S seconds without a gap counts as seen; from then on the screen never opens by itself again.
    function drawn(ms as Number, now as Number) as Void {
        codeSince = SetupLogic.seenSince(codeSince, lastDraw, ms, state() == 2);
        lastDraw = ms;
        if (ack() == SetupLogic.ACK_NONE && SetupLogic.seenEnough(codeSince, ms)) {
            mark("seen", now);
        }
    }

    // Stores one of skip / done / seen as the newest and removes the other two (the latest always wins).
    private function mark(kind as String, now as Number) as Void {
        skipAt = kind.equals("skip") ? now : null;
        doneAt = kind.equals("done") ? now : null;
        seenAt = kind.equals("seen") ? now : null;
        if (!persist) {
            return;
        }
        var keys = ["skip", "done", "seen"] as Array<String>;
        for (var i = 0; i < 3; i++) {
            try {
                if (keys[i].equals(kind)) {
                    Application.Storage.setValue(keys[i], now);
                } else {
                    Application.Storage.deleteValue(keys[i]);
                }
            } catch (e) {
            }
        }
    }

    function skip(now as Number) as Void {
        opened = false;
        byTap = false;
        mark("skip", now);
    }

    // DONE: "I scanned it, continue in the background". Does not claim success.
    function done(now as Number) as Void {
        opened = false;
        byTap = false;
        mark("done", now);
    }

    // The rider tapped the status line: show the setup screen again (also mid-ride); this restarts the 1 h window.
    function reopen(now as Number) as Void {
        opened = true;
        byTap = true;
        codeSince = null;
        mark("seen", now);
    }

    function fetchAllowed(now as Number) as Boolean {
        return SetupLogic.fetchAllowed(urlSet, paired, winAt(), now);
    }

    function status(noProfile as Boolean, now as Number) as Number {
        return SetupLogic.status(urlSet, paired, ack(), winAt(), now, noProfile, show());
    }
}
