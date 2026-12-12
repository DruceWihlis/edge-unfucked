import Toybox.Lang;

// When the background fetch may be scheduled. Pure functions on plain values (unit tested). The platform allows one
// temporal event per 5 min and a web request without a Bluetooth link fails with -104, so an event must not be spent
// before the phone is really there. The foreground ticks once per second and applies action().
(:background)
module FetchSchedule {
    const MIN_GAP_S = 300;       // platform minimum between two temporal events
    const PHONE_STABLE_S = 10;   // phoneConnected must have been true this long
    const GIVE_UP_S = 60;        // phoneConnected never true although a fetch is wanted: try anyway after this long

    const ACT_NONE = 0;
    const ACT_REGISTER = 1;
    const ACT_DELETE = 2;

    // The first moment (epoch s) a new event may be registered: never earlier than last + 300 s.
    function nextAllowed(last as Number or Null, now as Number) as Number {
        if (last == null) {
            return now;
        }
        return (now > last + MIN_GAP_S) ? now : last + MIN_GAP_S;
    }

    // Is it worth spending an event now? connectedS = seconds phoneConnected has been continuously true (0 = false),
    // waitedS = seconds a fetch has been wanted without an event pending.
    function ready(connectedS as Number, waitedS as Number) as Boolean {
        return connectedS >= PHONE_STABLE_S || waitedS >= GIVE_UP_S;
    }

    // byPhone: the pending event was registered because the phone was ready (not by the GIVE_UP_S fallback).
    function action(wanted as Boolean, pending as Boolean, isReady as Boolean, byPhone as Boolean,
                    connected as Boolean) as Number {
        if (!wanted) {
            return pending ? ACT_DELETE : ACT_NONE;
        }
        if (pending) {
            return (!connected && byPhone) ? ACT_DELETE : ACT_NONE;
        }
        return isReady ? ACT_REGISTER : ACT_NONE;
    }

    // "4:32" for the countdown to the next try (negative -> "0:00").
    function countdown(secs as Number) as String {
        var s = (secs < 0) ? 0 : secs;
        var r = s % 60;
        return (s / 60).format("%d") + ":" + (r < 10 ? "0" : "") + r.format("%d");
    }

    // One diagnostic line: time (epoch s), event, HTTP / CIQ code (or null), phoneConnected. Never a token, pairing
    // code, position or route name.
    function line(now as Number, ev as String, code as Number or Null, phone as Boolean) as String {
        return "EU t=" + now.format("%d") + " " + ev + " code=" + ((code == null) ? "-" : code.format("%d"))
            + " phone=" + (phone ? "1" : "0");
    }
}
