import Toybox.Lang;
import Toybox.Test;

(:test)
function testTapLock(logger as Test.Logger) as Boolean {
    var l = new TapLock();
    Test.assertMessage(!l.blocked(100), "free at the start");
    Test.assertEqualMessage(l.drawn(100), -1, "a draw without a tap measures nothing");
    l.arm(1000);
    Test.assertMessage(l.blocked(1001) && l.blocked(2000), "locked until the next draw");
    Test.assertEqualMessage(l.drawn(1450), 450, "first draw after the tap: latency");
    Test.assertMessage(!l.blocked(1451), "unlocked after the draw");
    Test.assertEqualMessage(l.drawn(1500), -1, "only the first draw is measured");
    l.arm(5000);
    Test.assertMessage(l.blocked(6499), "still locked just before the timeout");
    Test.assertMessage(!l.blocked(6500), "the timeout frees the lock");
    Test.assertMessage(!l.blocked(6501), "and it stays free");
    l.arm(7000);
    l.arm(7200);
    Test.assertEqualMessage(l.drawn(7300), 100, "a second arm restarts the clock");
    return true;
}
