import Toybox.Lang;

// Tap lock of the Route field. A data field is redrawn only on the Edge's own cycle, so a tap shows its result up to ~1 s later
// and a second tap would hit the old or the new layout by accident. After a tap that changed something the field ignores taps
// until the next completed draw (which shows the new state), or until TIMEOUT_MS, so the lock can never stick. Pure state
// machine on a millisecond clock (System.getTimer()); no drawing, no I/O (TapLockTest).
class TapLock {
    static const TIMEOUT_MS = 1500;
    private var _armed as Boolean = false;
    private var _at as Number = 0;

    // A tap changed something: lock until the next draw.
    function arm(now as Number) as Void {
        _armed = true;
        _at = now;
    }

    // true = a further tap must be ignored now.
    function blocked(now as Number) as Boolean {
        if (_armed && now - _at >= TIMEOUT_MS) {
            _armed = false;
        }
        return _armed;
    }

    // The end of a draw: unlock.
    function drawn() as Void {
        _armed = false;
    }
}
