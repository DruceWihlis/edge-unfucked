import Toybox.Lang;
import Toybox.Test;

(:test)
function testPhoneSignalReply(logger as Test.Logger) as Boolean {
    var s = new PhoneSignal();
    Test.assertMessage(s.bars == -1 && s.due(0, true), "nothing known: ask");
    s.asked(0);
    Test.assertMessage(!s.due(29000, true) && s.due(30000, true), "one request at a time, stuck after 30 s");
    s.answered(200, {"v" => 1, "pct" => 64, "sig" => 2, "net" => "4G"}, 1000);
    Test.assertMessage(s.bars == 2 && s.label().equals("4G") && !s.isWeak(), "4G, two stairs");
    Test.assertMessage(!s.due(9000, true) && s.due(10000, true), "every 10 s on screen");
    Test.assertMessage(!s.due(29000, false) && s.due(30000, false), "every 30 s hidden");
    s.answered(200, {"sig" => 4, "net" => "3G"}, 2000);
    Test.assertMessage(s.isWeak(), "3G is weak at any strength");
    s.answered(200, {"sig" => 1, "net" => "5G"}, 2000);
    Test.assertMessage(s.isWeak(), "one stair is weak");
    s.answered(200, {"sig" => 0, "net" => "4G"}, 2000);
    Test.assertMessage(s.bars == 0 && s.label().equals(""), "no signal: no network name");
    s.answered(200, {"sig" => 3}, 2000);
    Test.assertMessage(s.bars == 3 && s.label().equals(""), "network not told");
    return true;
}

(:test)
function testPhoneSignalGoes(logger as Test.Logger) as Boolean {
    var s = new PhoneSignal();
    s.answered(200, {"sig" => 3, "net" => "4G"}, 0);
    s.answered(-300, null, 10000);
    Test.assertMessage(s.bars == 3, "one failure: the last answer stays");
    s.due(60000, true);
    Test.assertMessage(s.bars == -1, "old answer: not shown");
    s.answered(200, {"sig" => 3}, 100000);
    s.lost();
    Test.assertMessage(s.bars == -1 && s.due(100001, true), "connection gone: nothing, ask at once when back");
    s.answered(200, {"v" => 1, "pct" => 64}, 100000);
    Test.assertMessage(s.bars == -1, "an app before 0.9 does not tell");
    return true;
}

(:test)
function testPhoneNeverALongPause(logger as Test.Logger) as Boolean {
    var s = new PhoneSignal();
    var t = 0;
    for (var i = 0; i < 100; i++) {
        s.asked(t);
        s.answered(-104, null, t);
        Test.assertMessage(s.due(t + 30000, true), "never more than 30 s");
        t += 30000;
    }
    s.asked(t);
    s.answered(-104, null, t);
    Test.assertMessage(!s.due(t + 1000, true), "not at once");
    s.wake();
    Test.assertMessage(s.due(t + 1000, true), "back on the page: at once");
    return true;
}
