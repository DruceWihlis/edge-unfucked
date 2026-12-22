import Toybox.Lang;
import Toybox.Test;

// Unit tests of PhoneLink (stripped from normal builds). Times are milliseconds.

// One ride of the timer: start, `answers` replies, reset.
function phoneRide(p as PhoneLink, answers as Number) as Void {
    p.tick(true, false);
    p.tick(true, true);
    for (var i = 0; i < answers; i++) {
        p.answered(true, 1000 + i);
    }
    p.tick(true, true);
    p.tick(true, false);
}

(:test)
function phoneNeverSeen(logger as Test.Logger) as Boolean {
    var p = new PhoneLink();
    p.restore(null);
    var sent = 0;
    for (var s = 0; s < 7200; s++) {        // 2 h, the ride starts after 10 min, no app on the phone
        p.tick(true, s >= 600);
        if (p.due(true, true, s * 1000)) {
            p.asked(s * 1000);
            p.answered(false, s * 1000 + 500);
            sent++;
        }
        if (p.row) {
            return false;
        }
    }
    Test.assertEqualMessage(sent, 2 * PhoneLink.PROBES, "a few tries at the start of the field and of the ride, then silence");
    return true;
}

(:test)
function phoneRowNeverChangesInARide(logger as Test.Logger) as Boolean {
    var p = new PhoneLink();
    p.tick(true, false);
    p.tick(true, true);
    Test.assertMessage(p.answered(true, 5000), "first answer ever: store it");
    p.tick(true, true);
    Test.assertMessage(!p.row, "answered during the ride: not in this one");
    p.tick(true, false);
    Test.assertMessage(p.row, "after the reset: there");

    var q = new PhoneLink();
    q.restore({"k" => true, "m" => 0});
    q.tick(true, false);
    Test.assertMessage(q.row, "known app: before the start");
    q.tick(true, true);
    for (var s = 0; s < 20000; s++) {
        q.tick(true, true);
    }
    Test.assertMessage(q.row && !q.fresh(20000000), "no answer the whole ride: the row stays, without a number");
    return true;
}

(:test)
function phoneFirstAnswerBeforeTheStart(logger as Test.Logger) as Boolean {
    var p = new PhoneLink();
    p.tick(true, false);
    p.answered(true, 1000);
    p.tick(true, false);
    p.tick(true, true);
    Test.assertMessage(p.row, "answered before the start: in this ride already");
    return true;
}

(:test)
function phoneLostAfterFiveRides(logger as Test.Logger) as Boolean {
    var p = new PhoneLink();
    p.restore({"k" => true, "m" => 0});
    for (var i = 1; i <= PhoneLink.LOST_RIDES; i++) {
        phoneRide(p, 0);
        Test.assertMessage(p.row, "ride " + i + " without an answer: still there");
    }
    p.tick(true, true);
    Test.assertMessage(!p.row, "gone from the next ride on");
    p = new PhoneLink();
    p.restore({"k" => true, "m" => 4});
    phoneRide(p, 1);
    Test.assertMessage((p.serialize()["m"] as Number) == 0, "one answer starts the count again");
    return true;
}

(:test)
function phoneResumedRideIsNotCounted(logger as Test.Logger) as Boolean {
    var p = new PhoneLink();
    p.restore({"k" => true, "m" => 2});
    Test.assertMessage(!p.tick(true, true), "the field restarted during a ride");
    Test.assertMessage((p.serialize()["m"] as Number) == 2, "not a new ride");
    Test.assertMessage(p.row, "the row is there at once");
    return true;
}

(:test)
function phoneWhenToAsk(logger as Test.Logger) as Boolean {
    var p = new PhoneLink();
    p.restore({"k" => true, "m" => 0});
    p.tick(true, true);
    Test.assertMessage(!p.due(false, true, 0), "setting off: never");
    Test.assertMessage(!p.due(true, false, 0), "no phone: never");
    Test.assertMessage(p.due(true, true, 0), "at once");
    p.asked(0);
    Test.assertMessage(!p.due(true, true, 44000), "one request at a time");
    Test.assertMessage(p.due(true, true, 45000), "stuck: given up, tried again");
    p.asked(45000);
    p.answered(true, 46000);
    Test.assertMessage(!p.due(true, true, 164000) && p.due(true, true, 165000), "every 2 min");
    p.asked(165000);
    p.answered(false, 166000);
    Test.assertMessage(!p.due(true, true, 194000) && p.due(true, true, 195000), "after an error: 30 s");
    for (var t = 195000; t < 285000; t += 30000) {   // two more failures: still quick; then slow
        p.asked(t);
        p.answered(false, t + 1000);
    }
    Test.assertMessage(!p.due(true, true, 285000) && p.due(true, true, 375000), "silent for long: every 2 min again");
    Test.assertMessage(p.fresh(645999) && !p.fresh(646000), "a reading is good for 10 min");
    return true;
}

(:test)
function phoneReply(logger as Test.Logger) as Boolean {
    Test.assertMessage(PhoneLink.level(200, {"v" => 1, "pct" => 64, "chg" => 0}) == 64.0, "valid");
    Test.assertMessage(PhoneLink.level(-1001, null) == null, "error");
    Test.assertMessage(PhoneLink.level(200, "hello") == null, "some other server");
    Test.assertMessage(PhoneLink.level(200, {"pct" => 101}) == null && PhoneLink.level(200, {"pct" => "64"}) == null, "nonsense");
    Test.assertMessage(PhoneLink.charging({"pct" => 64, "chg" => 1}) && !PhoneLink.charging({"pct" => 64}), "charging");
    return true;
}
