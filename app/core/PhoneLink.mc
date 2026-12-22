import Toybox.Lang;

// Battery of the phone (Daylight): when to ask the companion app, and whether the PHONE row exists. Pure logic on plain values
// (PhoneLinkTest); the request itself is PhoneClient, the forecast is a second Battery.
//
// Two layout modes. Phone not in use (the app has never answered, or not for LOST_RIDES rides in a row): no PHONE row. Phone in
// use: the row is there, without fresh data it says "--". The mode never switches while the timer runs or when it starts: the
// first answer adds the row only with the timer reset, and the app is given up only after a ride's reset or when the field is
// opened again (restore).
//
// What the row says is state(): FRESH = a reading younger than FRESH_MS, drawn like the Edge row. Without one: CONNECTING (just
// opened, or the connection just came back), else it depends on whether there was a reading (LOST / SILENT, the last level in
// grey) or not (AWAY / ASLEEP), and whether the Edge is connected to a phone. watch() feeds the connection in.
class PhoneLink {
    // state()
    static const CONNECTING = 0;
    static const FRESH = 1;
    static const LOST = 2;       // old reading, no phone connection: "not connected"
    static const SILENT = 3;     // old reading, connected: "open the phone app"
    static const AWAY = 4;       // no reading, no phone connection
    static const ASLEEP = 5;     // no reading, connected

    static const CONNECT_MS = 90000;     // "connecting" lasts at most this long
    static const HOLD_MS = 10000;        // the connection must stay changed this long before the text follows it
    static const ASK_MS = 120000;        // between two requests
    static const RETRY_MS = 30000;       // after a failed one ...
    static const QUICK = 3;              // ... but only so many times in a row, then every ASK_MS again
    static const STUCK_MS = 45000;       // a request whose callback never came is given up
    static const FRESH_MS = 600000;      // a reading older than this is not shown
    static const PROBES = 3;             // the app has never answered: so many tries at the start of the field and of the ride, then silence
    static const LOST_RIDES = 5;

    var row as Boolean = false;          // does the PHONE row exist?
    private var _known as Boolean = false;   // the app has answered before
    private var _missed as Number = 0;       // rides started since its last answer
    private var _riding as Boolean = false;
    private var _first as Boolean = true;    // no tick yet: a timer that already runs is a resumed ride, not a new one
    private var _probes as Number = PROBES;
    private var _flightAt as Number or Null = null;
    private var _askedAt as Number or Null = null;
    private var _fails as Number = 0;        // failed requests in a row
    private var _readAt as Number or Null = null;
    private var _openedAt as Number or Null = null;      // the field was opened
    private var _connectingAt as Number or Null = null;  // the connection came back while the row said "not connected"
    private var _raw as Boolean or Null = null;          // phone connection as last seen ...
    private var _link as Boolean or Null = null;         // ... and as the texts use it (held for HOLD_MS)
    private var _diffAt as Number or Null = null;        // since when the two differ

    // The field was opened (ms).
    function opened(now as Number) as Void {
        _openedAt = now;
    }

    // Once per second: phone = the Edge is connected to a phone. A connection that appears (after a real absence, not a drop of
    // some seconds) is asked at once.
    function watch(phone as Boolean, now as Number) as Void {
        var was = _raw;
        _raw = phone;
        if (_link == null) {
            _link = phone;
            return;
        }
        if (phone && was == false && _link == false && _known) {
            _askedAt = null;
            _fails = 0;
            if (state(now) == AWAY) {
                _connectingAt = now;
                _link = true;
            }
        }
        if (phone == _link) {
            _diffAt = null;
            return;
        }
        var d = _diffAt;
        if (d == null) {
            _diffAt = now;
        } else if (now - d >= HOLD_MS) {
            _link = phone;
            _diffAt = null;
        }
    }

    function state(now as Number) as Number {
        if (_readAt != null) {
            return fresh(now) ? FRESH : ((_link == true) ? SILENT : LOST);
        }
        var o = _openedAt;
        if (o == null) {
            o = now;
            _openedAt = now;
        }
        var c = _connectingAt;
        if (now - o < CONNECT_MS || (c != null && now - c < CONNECT_MS)) {
            return CONNECTING;
        }
        return (_link == true) ? ASLEEP : AWAY;
    }

    // Take the stored memory (serialize) back; anything odd = never seen.
    function restore(d as Object or Null) as Void {
        if (d instanceof Dictionary && d["k"] instanceof Boolean && d["m"] instanceof Number) {
            _known = d["k"] as Boolean;
            _missed = d["m"] as Number;
        }
        forgetLost();
        row = _known;
    }

    // Too many rides in a row without an answer (app removed, other phone): not in use any more. true = it changed. Only
    // called where the layout may change: a new view, a reset timer.
    private function forgetLost() as Boolean {
        if (!_known || _missed < LOST_RIDES) {
            return false;
        }
        _known = false;
        _missed = 0;
        return true;
    }

    function serialize() as Dictionary {
        return {"k" => _known, "m" => _missed};
    }

    // Once per second. on = the setting, riding = the timer is not reset. true = the memory changed (the caller stores it).
    function tick(on as Boolean, riding as Boolean) as Boolean {
        var changed = false;
        if (riding && !_riding) {
            _probes = PROBES;
            _fails = 0;
            if (_known && !_first) {
                _missed++;
                changed = true;
            }
        }
        if (!riding) {      // with a running (or just started) timer the row stays as it is
            if (forgetLost()) {
                changed = true;
            }
            row = _known;
        }
        _first = false;
        _riding = riding;
        if (!on) {
            _flightAt = null;
        }
        return changed;
    }

    // Send a request now? phone = the Edge is connected to a phone.
    function due(on as Boolean, phone as Boolean, now as Number) as Boolean {
        if (!on || !phone) {
            return false;
        }
        var f = _flightAt;
        if (f != null) {
            if (now - f < STUCK_MS) {
                return false;
            }
            _flightAt = null;
            _fails++;
        }
        if (!_known && _probes <= 0) {
            return false;
        }
        var a = _askedAt;
        return a == null || now - a >= ((_fails > 0 && _fails <= QUICK) ? RETRY_MS : ASK_MS);
    }

    function asked(now as Number) as Void {
        _flightAt = now;
        _askedAt = now;
        if (!_known) {
            _probes--;
        }
    }

    // The answer: ok = a valid reading. true = the memory changed (the caller stores it).
    function answered(ok as Boolean, now as Number) as Boolean {
        _flightAt = null;
        if (!ok) {
            _fails++;
            var c = _connectingAt;
            var a = _askedAt;
            if (c != null && a != null && a >= c) {   // the request made for the new connection failed
                _connectingAt = null;
            }
            return false;
        }
        _fails = 0;
        _connectingAt = null;
        _readAt = now;
        var changed = !_known || _missed != 0;
        _known = true;
        _missed = 0;
        return changed;
    }

    function fresh(now as Number) as Boolean {
        var r = _readAt;
        return r != null && now - r < FRESH_MS;
    }

    // Level (0..100) of the app's reply {"v":1,"pct":64,"chg":0}, null = not a valid reply.
    static function level(code as Number, data as Object or Null) as Float or Null {
        if (code != 200 || !(data instanceof Dictionary)) {
            return null;
        }
        var p = data["pct"];
        if (!(p instanceof Number || p instanceof Float) || p < 0 || p > 100) {
            return null;
        }
        return p.toFloat();
    }

    static function charging(data as Object or Null) as Boolean {
        if (data instanceof Dictionary) {
            var c = data["chg"];
            if (c instanceof Number && c == 1) {
                return true;
            }
        }
        return false;
    }
}
