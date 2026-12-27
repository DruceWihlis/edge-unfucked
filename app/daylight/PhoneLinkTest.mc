import Toybox.Lang;
import Toybox.Test;

// Unit tests of PhoneLink (stripped from normal builds). Times are milliseconds.

// One ride of the timer: start, `answers` replies, reset.
(:testOnly)
function phoneRide(p as PhoneLink, answers as Number) as Void {
    p.tick(false);
    p.tick(true);
    for (var i = 0; i < answers; i++) {
        p.answered(true, 1000 + i);
    }
    p.tick(true);
    p.tick(false);
}

(:test)
function phoneNeverSeen(logger as Test.Logger) as Boolean {
    var p = new PhoneLink();
    p.restore(null);
    for (var s = 0; s < 7200; s += 30) {        // 2 h, the ride starts after 10 min, no app on the phone
        p.tick(s >= 600);
        p.asked(s * 1000);
        p.answered(false, s * 1000 + 500);
        if (p.row) {
            return false;
        }
    }
    return true;
}

(:test)
function phoneRowNeverChangesInARide(logger as Test.Logger) as Boolean {
    var p = new PhoneLink();
    p.tick(false);
    p.tick(true);
    Test.assertMessage(p.answered(true, 5000), "first answer ever: store it");
    p.tick(true);
    Test.assertMessage(!p.row, "answered during the ride: not in this one");
    p.tick(false);
    Test.assertMessage(p.row, "after the reset: there");

    var q = new PhoneLink();
    q.restore({"k" => true, "m" => 0});
    q.tick(false);
    Test.assertMessage(q.row, "known app: before the start");
    q.tick(true);
    for (var s = 0; s < 20000; s++) {
        q.tick(true);
    }
    Test.assertMessage(q.row && !q.fresh(20000000), "no answer the whole ride: the row stays, without a number");
    return true;
}

(:test)
function phoneFirstAnswerBeforeTheStart(logger as Test.Logger) as Boolean {
    var p = new PhoneLink();
    p.tick(false);
    p.answered(true, 1000);
    p.tick(false);
    p.tick(true);
    Test.assertMessage(p.row, "answered before the start: in this ride already");
    return true;
}

(:test)
function phoneLostAfterFiveRides(logger as Test.Logger) as Boolean {
    var p = new PhoneLink();
    p.restore({"k" => true, "m" => 0});
    for (var i = 1; i < PhoneLink.LOST_RIDES; i++) {
        phoneRide(p, 0);
        Test.assertMessage(p.row, "ride " + i + " without an answer: still there");
    }
    p.tick(true);
    Test.assertMessage(p.row, "the start of the last ride does not switch");
    p.tick(true);
    Test.assertMessage(p.row, "nor does the ride");
    Test.assertMessage(p.tick(false), "the reset: forgotten, store it");
    Test.assertMessage(!p.row && !(p.serialize()["k"] as Boolean), "one row from the reset on");
    p.answered(true, 1000);
    p.tick(false);
    Test.assertMessage(p.row, "it answers again: back at once, no ride running");

    p = new PhoneLink();
    p.restore({"k" => true, "m" => PhoneLink.LOST_RIDES});
    Test.assertMessage(!p.row, "field opened again without a reset seen: one row from the first frame");
    p.tick(false);
    p.tick(true);
    Test.assertMessage(!p.row, "and it stays so");

    p = new PhoneLink();
    p.restore({"k" => true, "m" => 4});
    phoneRide(p, 1);
    Test.assertMessage(p.row && (p.serialize()["m"] as Number) == 0, "one answer starts the count again");
    return true;
}

// The first answer arrives just before the timer starts, before any tick saw it: the start must not switch the layout.
(:test)
function phoneNoSwitchAtTheStart(logger as Test.Logger) as Boolean {
    var p = new PhoneLink();
    p.tick(false);
    p.answered(true, 1000);
    p.tick(true);
    Test.assertMessage(!p.row, "not at the start");
    p.tick(true);
    Test.assertMessage(!p.row, "not during the ride");
    p.tick(false);
    Test.assertMessage(p.row, "after the reset");
    return true;
}

(:test)
function phoneResumedRideIsNotCounted(logger as Test.Logger) as Boolean {
    var p = new PhoneLink();
    p.restore({"k" => true, "m" => 2});
    Test.assertMessage(!p.tick(true), "the field restarted during a ride");
    Test.assertMessage((p.serialize()["m"] as Number) == 2, "not a new ride");
    Test.assertMessage(p.row, "the row is there at once");
    return true;
}

(:test)
function phoneReadingAges(logger as Test.Logger) as Boolean {
    var p = new PhoneLink();
    p.answered(true, 46000);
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

// The first frame is drawn before the first tick: the restored memory alone gives the row, without a number.
(:test)
function phoneBeforeTheFirstTick(logger as Test.Logger) as Boolean {
    var p = new PhoneLink();
    Test.assertMessage(!p.row && !p.fresh(0), "nothing stored yet: no row");
    p.restore({"k" => true, "m" => 0});
    Test.assertMessage(p.row && !p.fresh(0), "known app: the row at once, no data");
    return true;
}

// A known app, the field opened at 0.
(:testOnly)
function phoneKnown() as PhoneLink {
    var p = new PhoneLink();
    p.opened(0);
    p.restore({"k" => true, "m" => 0});
    return p;
}

// watch() once per second from `from` to `to` s.
(:testOnly)
function phoneWatch(p as PhoneLink, phone as Boolean, from as Number, to as Number) as Void {
    for (var s = from; s <= to; s++) {
        p.watch(phone, s * 1000);
    }
}

(:test)
function phoneStateConnectingThenNoReading(logger as Test.Logger) as Boolean {
    var p = phoneKnown();
    Test.assertEqualMessage(p.state(0), PhoneLink.CONNECTING, "frame 1, before any watch");
    phoneWatch(p, false, 0, 89);
    Test.assertEqualMessage(p.state(89999), PhoneLink.CONNECTING, "no connection yet: still connecting for 90 s");
    Test.assertEqualMessage(p.state(90000), PhoneLink.AWAY, "then: not connected");
    p = phoneKnown();
    phoneWatch(p, true, 0, 90);
    p.asked(0);
    p.answered(false, 1000);
    Test.assertEqualMessage(p.state(89999), PhoneLink.CONNECTING, "a failed request does not end the first 90 s");
    Test.assertEqualMessage(p.state(90000), PhoneLink.ASLEEP, "connected: open the app");
    p.answered(true, 95000);
    Test.assertEqualMessage(p.state(95000), PhoneLink.FRESH, "an answer: at once");
    return true;
}

(:test)
function phoneStateOldReading(logger as Test.Logger) as Boolean {
    var p = phoneKnown();
    phoneWatch(p, true, 0, 1);
    p.answered(true, 1000);
    phoneWatch(p, false, 2, 600);
    Test.assertEqualMessage(p.state(600999), PhoneLink.FRESH, "a gap under 10 min changes nothing");
    Test.assertEqualMessage(p.state(601000), PhoneLink.LOST, "older, no connection: not connected");
    phoneWatch(p, true, 601, 610);
    Test.assertEqualMessage(p.state(610000), PhoneLink.LOST, "connected for 9 s: the text waits");
    p.watch(true, 611000);
    Test.assertEqualMessage(p.state(611000), PhoneLink.SILENT, "10 s: open the app");
    phoneWatch(p, false, 612, 615);
    phoneWatch(p, true, 616, 617);
    Test.assertEqualMessage(p.state(617000), PhoneLink.SILENT, "a drop of seconds: no flicker");
    phoneWatch(p, false, 618, 628);
    Test.assertEqualMessage(p.state(628000), PhoneLink.LOST, "gone for 10 s: not connected");
    p.answered(true, 630000);
    Test.assertEqualMessage(p.state(630000), PhoneLink.FRESH, "a new answer: at once");
    return true;
}

(:test)
function phoneStateConnectionComesBack(logger as Test.Logger) as Boolean {
    var p = phoneKnown();
    phoneWatch(p, false, 0, 200);
    Test.assertEqualMessage(p.state(200000), PhoneLink.AWAY, "not connected");
    p.watch(true, 201000);
    Test.assertEqualMessage(p.state(201000), PhoneLink.CONNECTING, "back: connecting");
    p.asked(201000);
    Test.assertEqualMessage(p.state(202000), PhoneLink.CONNECTING, "waiting for the answer");
    p.answered(false, 203000);
    Test.assertEqualMessage(p.state(203000), PhoneLink.ASLEEP, "it failed: open the app");

    p = phoneKnown();
    phoneWatch(p, false, 0, 200);
    p.watch(true, 201000);
    Test.assertEqualMessage(p.state(290999), PhoneLink.CONNECTING, "no answer at all");
    Test.assertEqualMessage(p.state(291000), PhoneLink.ASLEEP, "at most 90 s");

    p = phoneKnown();
    phoneWatch(p, true, 0, 1);
    p.asked(1000);
    phoneWatch(p, false, 2, 200);
    p.watch(true, 201000);
    p.answered(false, 202000);   // the request from before the connection was lost
    Test.assertEqualMessage(p.state(202000), PhoneLink.CONNECTING, "an old request failing does not count");
    p.asked(203000);
    p.answered(true, 204000);
    Test.assertEqualMessage(p.state(204000), PhoneLink.FRESH, "answered");
    return true;
}
