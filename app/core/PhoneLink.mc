import Toybox.Lang;

// Battery of the phone (Daylight): when to ask the companion app, and whether the PHONE row exists. Pure logic on plain values
// (PhoneLinkTest); the request itself is PhoneClient, the forecast is a second Battery.
//
// The row exists only if the app has answered on this Edge before, so nobody without the app ever sees it. The number of rows is
// fixed when the timer starts and never changes during a ride: without fresh data the row says "--". After LOST_RIDES rides in a row
// without any answer (app removed, other phone) it is gone from the next ride on.
class PhoneLink {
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

    // Take the stored memory (serialize) back; anything odd = never seen.
    function restore(d as Object or Null) as Void {
        if (d instanceof Dictionary && d["k"] instanceof Boolean && d["m"] instanceof Number) {
            _known = d["k"] as Boolean;
            _missed = d["m"] as Number;
        }
        row = _known;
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
                if (_missed > LOST_RIDES) {
                    _known = false;
                    _missed = 0;
                }
                changed = true;
            }
        }
        if (!riding || !_riding) {      // before the ride and in its first second; then the row stays as it is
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
            return false;
        }
        _fails = 0;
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
