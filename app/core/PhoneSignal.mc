import Toybox.Lang;

// The cellular signal of the phone, from the companion app's reply ({..,"sig":2,"net":"4G"}), and when to ask the app: the
// one request for signal, battery and route version. Never a long pause. Shown in the status row of every field; nothing
// without a fresh answer. Pure logic (PhoneSignalTest); the request is PhoneClient.
class PhoneSignal {
    static const ASK_MS = 10000;       // the field is on screen
    static const SLOW_MS = 30000;      // hidden (Daylight's battery), or the requests keep failing
    static const STUCK_MS = 30000;     // a request whose callback never came is given up
    static const FRESH_MS = 60000;     // an older answer is not shown
    static const QUICK = 3;            // so many failures in a row, then SLOW_MS until one gets through

    var bars as Number = -1;           // 0..4, -1 = unknown (nothing drawn); 0 = no signal
    var net as String = "";            // "5G", "4G", "3G", "2G" or "" (not told)
    private var _askedAt as Number or Null = null;
    private var _flight as Boolean = false;
    private var _readAt as Number = 0;
    private var _fails as Number = 0;

    // Weak: an old network at any strength, or one stair.
    function isWeak() as Boolean {
        return bars <= 1 || net.equals("3G") || net.equals("2G");
    }

    // The network to write next to the stairs: none without signal.
    function label() as String {
        return (bars > 0) ? net : "";
    }

    // The Edge is not connected to the phone.
    function lost() as Void {
        bars = -1;
        _flight = false;
        _askedAt = null;
    }

    // The rider is back on the page: ask at once.
    function wake() as Void {
        if (!_flight) {
            _askedAt = null;
        }
    }

    // Send a request now? Also forgets an answer that got too old.
    function due(now as Number, shown as Boolean) as Boolean {
        if (bars >= 0 && now - _readAt >= FRESH_MS) {
            bars = -1;
        }
        var a = _askedAt;
        if (a == null) {
            return true;
        }
        if (_flight) {
            return now - a >= STUCK_MS;
        }
        return now - a >= ((shown && _fails < QUICK) ? ASK_MS : SLOW_MS);
    }

    function asked(now as Number) as Void {
        _askedAt = now;
        _flight = true;
    }

    function answered(code as Number, data as Object or Null, now as Number) as Void {
        _flight = false;
        if (code != 200) {   // not an answer: says nothing about the app
            _fails++;
            return;
        }
        _fails = 0;
        if (data instanceof Dictionary) {
            var sig = data["sig"];
            if (sig instanceof Number && sig >= 0 && sig <= 4) {
                var n = data["net"];
                bars = sig;
                net = (n instanceof String && n.length() == 2) ? n : "";
                _readAt = now;
                return;
            }
        }
        bars = -1;   // an app that does not tell
    }
}
