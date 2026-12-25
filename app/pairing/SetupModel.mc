import Toybox.Application;
import Toybox.Lang;
import Toybox.Time;

// State of the setup / pairing flow in the foreground (Route field). Pure data + Storage; the drawing is in the device
// folder. Storage keys: `dev` (device token, String), `su` ({"c" code, "s" site, "q" qr, "p" paired 0/1, "at" epoch s of the reply, "app" 1 = from the Android app}, last server
// reply), and three epoch-second times of what the rider did with the screen, the latest one wins and starts the 1 h
// window: `skip` (SKIP), `done` (DONE) and `seen` (a code was on screen for 5 s, or the screen was reopened by a tap).
// `skip` is what earlier versions stored. The token and the code are never logged.
class SetupModel {
    var urlSet as Boolean = false;
    var paired as Boolean = false;
    var app as Boolean = false;         // the routes come from the Android app: no QR, nothing to open with a tap
    var skipAt as Number or Null = null;
    var doneAt as Number or Null = null;
    var seenAt as Number or Null = null;
    var timerSeen as Boolean = false;   // the activity timer has run in this activity
    var opened as Boolean = false;      // the full-screen setup is up (opened by itself once, or by a tap)
    var byTap as Boolean = false;       // the rider opened it with a tap on the profile area, even mid-ride
    var courseSkip as Boolean = false;  // a paired rider's Skip: no profile wanted for this course (memory only, no Storage)
    var qrDoneAt as Number or Null = null;   // epoch s of Done on the paired QR screen (memory only: a countdown hint)
    var ready as Boolean = false;       // first tick() done: timerSeen is known
    var code as String or Null = null;
    var site as String or Null = null;
    var qr as Dictionary or Null = null;   // QrCode.parse result
    var netErr as Boolean = false;         // the last fetch failed and there is no reply yet
    var errCode as Number or Null = null;  // its HTTP / Connect IQ code (-104 = no phone link)
    var failed as Boolean = false;         // the last fetch failed (also after an earlier reply: the checklist says so)
    var nRoutes as Number = 0;             // routes stored (the route list comes from the server)
    var phone as Boolean = true;           // System.getDeviceSettings().phoneConnected, updated each second
    var sched as Boolean = false;          // a background event is really registered
    var nextAt as Number = 0;              // epoch s of the next allowed fetch (countdown)
    var persist as Boolean = true;         // false in demo builds: nothing is read from or written to Storage
    var codeSince as Number or Null = null;   // ms since a code has been on screen without a gap
    var lastDraw as Number = 0;
    var at as Number or Null = null;       // epoch s of the last successful reply (su "at"); a code is shown only while fresh
    var replied as Boolean = false;        // a reply arrived while this field was running
    private var _loaded as Boolean = false;
    private var _netSeen as Number or Null = null;   // "at" of the stored failure at the start / the last reopen(): old news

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
        var net = readNet();
        if (!_loaded) {
            _netSeen = netAt(net);   // a failure from before this field started says nothing about now
        }
        var na = netAt(net);
        var ns = _netSeen;
        var bad = false;
        if (net instanceof Dictionary && net["c"] != null) {
            bad = true;
        }
        var live = false;   // a failure counts only if it is not the one seen at the start / the last reopen
        if (na != null) {
            live = ns == null || na != ns;   // (not >: GPS may set the clock back)
        }
        netErr = bad && live;
        failed = netErr;
        var rs = null;
        try {
            rs = Application.Storage.getValue("routes");
        } catch (e) {
            rs = null;
        }
        nRoutes = (rs instanceof Array) ? rs.size() : 0;
        var ec = (net instanceof Dictionary && netErr) ? net["c"] : null;
        errCode = (ec instanceof Number) ? ec : null;
        if (su instanceof Dictionary) {
            var a = su["at"];
            a = (a instanceof Number) ? a : null;
            replied = replied || (_loaded && a != at);
            at = a;
            app = SetupLogic.truthy(su["app"]);
            apply(su["c"], su["s"], su["q"], su["p"]);
        } else {
            at = null;
            app = false;
            apply(null, null, null, null);   // no reply stored (first run, 401, reset): no code, not paired
        }
        _loaded = true;
    }

    private function readNet() as Object or Null {
        try {
            return Application.Storage.getValue("net");
        } catch (e) {
            return null;
        }
    }

    private function netAt(net as Object or Null) as Number or Null {
        var a = (net instanceof Dictionary) ? net["at"] : null;
        return (a instanceof Number) ? a : null;
    }

    // May the code (and its QR) be shown now? Demo builds (persist off) always.
    function hasCode() as Boolean {
        return code != null && (!persist || SetupLogic.codeFresh(at, Time.now().value(), replied && sched));
    }

    // New server data (strings may be null or of the wrong type: then they are ignored).
    function apply(c as Object or Null, s as Object or Null, q as Object or Null, p as Object or Null) as Void {
        code = (c instanceof String && c.length() > 0 && c.length() <= 12) ? c : null;
        site = (s instanceof String && s.length() > 0 && s.length() <= 60) ? s : null;
        qr = (q instanceof String) ? QrCode.parse(q) : null;
        var was = paired;
        paired = SetupLogic.truthy(p);
        if (code != null || paired) {
            netErr = false;
        }
        if (paired && !was) {
            opened = false;   // the pairing just worked: the screen is done. A paired rider's own tap is not closed by a fetch.
            byTap = false;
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
        return ready && urlSet && opened;
    }

    // 0 = waiting for the first reply, 1 = server not reached, 2 = code ready, 3 = phone not connected
    function state() as Number {
        return SetupLogic.waitState(hasCode(), phone, netErr || failed);
    }

    // Called each time the full-screen setup is drawn (ms = System.getTimer(), now = epoch s): a code on screen for
    // SEEN_S seconds without a gap counts as seen; from then on the screen never opens by itself again.
    function drawn(ms as Number, now as Number) as Void {
        codeSince = SetupLogic.seenSince(codeSince, lastDraw, ms, state() == 2);
        lastDraw = ms;
        if (!paired && ack() == SetupLogic.ACK_NONE && SetupLogic.seenEnough(codeSince, ms)) {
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

    // Skip. Paired: "no profile for this course, leave me alone": memory only (nothing stored, fetching goes on).
    function skip(now as Number) as Void {
        opened = false;
        byTap = false;
        if (paired) {
            courseSkip = true;
        } else {
            mark("skip", now);
        }
    }

    // DONE: "I scanned it, continue in the background". Does not claim success.
    // A paired rider's Done only closes the screen (the acknowledgements belong to pairing) and starts the countdown hint.
    function done(now as Number) as Void {
        opened = false;
        byTap = false;
        courseSkip = false;
        if (paired) {
            qrDoneAt = now;
        } else {
            mark("done", now);
        }
    }

    // A route got matched: a paired rider's QR screen steps aside (a matched profile is never hidden).
    function matched() as Void {
        courseSkip = false;
        if (paired && opened) {
            opened = false;
            byTap = false;
        }
    }

    // Settings > "Reset Unf*cked route data": the Storage keys are already deleted; forget everything derived from them.
    function reset() as Void {
        opened = false;
        byTap = false;
        courseSkip = false;
        qrDoneAt = null;
        codeSince = null;
        replied = false;
        failed = false;
        netErr = false;
        errCode = null;
        load();
    }

    // The course ended: a paired Skip was for that course only.
    function courseEnded() as Void {
        courseSkip = false;
    }

    // Epoch s of the latest Done (the pairing screen's or the paired QR screen's) or null.
    function lastDone() as Number or Null {
        var a = doneAt;
        var b = qrDoneAt;
        return (a == null) ? b : ((b == null) ? a : ((a > b) ? a : b));
    }

    // The rider tapped the profile area (checklist / add profile): show the setup screen again (also mid-ride); this restarts the 1 h window.
    function reopen(now as Number) as Void {
        opened = true;
        byTap = true;
        courseSkip = false;
        codeSince = null;
        if (persist) {
            _netSeen = netAt(readNet());   // the screen starts clean: only a failure after this moment counts
        }
        netErr = false;
        failed = false;
        errCode = null;
        if (!paired) {
            mark("seen", now);   // paired: no acknowledgement, the window and the fetching are not ours to touch
        }
    }

    function fetchAllowed(now as Number) as Boolean {
        return SetupLogic.fetchAllowed(urlSet, paired, winAt(), now);
    }

    // What the profile area shows while no route is matched (Steps.VIEW_*).
    function view(active as Boolean, onLong as Boolean, anyTrack as Boolean, now as Number) as Number {
        return Steps.view(show(), urlSet, paired, ack(), SetupLogic.windowOpen(winAt(), now), active, onLong, anyTrack, courseSkip);
    }
}
