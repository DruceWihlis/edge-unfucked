import Toybox.Lang;
import Toybox.Test;

// Unit tests of the foreground poll rules (FgPoll), and the Off route label.

(:test)
function testFgPollSchedule(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(FgPoll.due(false, null, null, 0, 0), false, "not wanted");
    Test.assertEqualMessage(FgPoll.due(true, null, null, 0, 0), true, "first try at once");
    Test.assertEqualMessage(FgPoll.due(true, null, 1000, 0, 10999), false, "10 s not over");
    Test.assertEqualMessage(FgPoll.due(true, null, 1000, 0, 11000), true, "10 s over");
    Test.assertEqualMessage(FgPoll.due(true, null, 1000, 1, 30999), false, "after an error 30 s");
    Test.assertEqualMessage(FgPoll.due(true, null, 1000, 3, 31000), true, "30 s over (no further growth)");
    Test.assertEqualMessage(FgPoll.due(true, 1000, 1000, 0, 20000), false, "one request in flight at most");
    Test.assertEqualMessage(FgPoll.due(true, 1000, 1000, 0, 46000), true, "a stuck request is given up after 45 s");
    Test.assertEqualMessage(FgPoll.nextIn(null, 0, 5000), 0, "never tried: now");
    Test.assertEqualMessage(FgPoll.nextIn(1000, 0, 4000), 7, "7 s left");
    Test.assertEqualMessage(FgPoll.nextIn(1000, 2, 4000), 27, "27 s left after errors");
    Test.assertEqualMessage(FgPoll.nextIn(1000, 0, 99000), 0, "overdue");
    Test.assertEqualMessage(FgPoll.failsAfter(0, "neterr"), 1, "failure");
    Test.assertEqualMessage(FgPoll.failsAfter(2, "neterr"), 3, "failures add up");
    Test.assertEqualMessage(FgPoll.failsAfter(2, null), 0, "a reply resets");
    Test.assertEqualMessage(FgPoll.failsAfter(2, "auth"), 0, "401 is a working link");
    Test.assertEqualMessage(FgPoll.pollState(false, true), FgPoll.POLL_NONE, "off");
    Test.assertEqualMessage(FgPoll.pollState(true, false), FgPoll.POLL_IDLE, "between tries");
    Test.assertEqualMessage(FgPoll.pollState(true, true), FgPoll.POLL_BUSY, "in flight");
    return true;
}

(:test)
function testFgPollWanted(logger as Test.Logger) as Boolean {
    // urlSet, allowed, paired, matched, nRoutes, uploadWaiting, awayNoMatch, courseSkip, surfWait, qrOpen
    Test.assertEqualMessage(FgPoll.wanted(false, true, false, false, 0, false, false, false, false, false), false, "no server");
    Test.assertEqualMessage(FgPoll.wanted(true, false, false, false, 0, false, false, false, false, false), false, "1 h window over");
    Test.assertEqualMessage(FgPoll.wanted(true, true, false, false, 0, false, false, false, false, false), true, "waiting for the pairing");
    Test.assertEqualMessage(FgPoll.wanted(true, true, true, false, 0, false, false, false, false, false), true, "paired, no route yet");
    Test.assertEqualMessage(FgPoll.wanted(true, true, true, false, 2, false, false, false, false, false), false, "paired, routes stored, nothing awaited");
    Test.assertEqualMessage(FgPoll.wanted(true, true, true, false, 2, true, false, false, false, false), true, "after Done on the QR");
    Test.assertEqualMessage(FgPoll.wanted(true, true, true, false, 2, false, true, false, false, false), true, "away from the course, no match");
    Test.assertEqualMessage(FgPoll.wanted(true, true, true, true, 0, true, true, false, false, false), false, "matched: stop");
    Test.assertEqualMessage(FgPoll.wanted(true, true, true, false, 0, true, true, true, false, false), false, "course skipped");
    Test.assertEqualMessage(FgPoll.wanted(true, true, true, true, 2, false, false, false, true, false), true, "matched, surface pending: go on");
    Test.assertEqualMessage(FgPoll.wanted(true, true, true, true, 2, false, false, false, false, false), false, "matched, surface there: stop");
    Test.assertEqualMessage(FgPoll.wanted(true, false, true, true, 2, false, false, false, true, false), false, "1 h window over");
    Test.assertEqualMessage(FgPoll.wanted(true, true, true, false, 2, false, false, true, true, false), false, "course skipped");
    Test.assertEqualMessage(FgPoll.wanted(true, true, true, false, 2, false, false, false, false, true), true, "QR screen open without a code: ask, routes stored");
    Test.assertEqualMessage(FgPoll.wanted(true, true, true, false, 2, false, false, true, false, true), true, "QR screen open, course skipped");
    Test.assertEqualMessage(FgPoll.wanted(true, false, true, false, 2, false, false, false, false, true), false, "QR screen open, 1 h window over");
    Test.assertEqualMessage(FgPoll.wanted(false, true, true, false, 2, false, false, false, false, true), false, "QR screen open, no server");
    return true;
}

(:test)
function testFgPollSurfaceWait(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(FgPoll.surfaceWait(true, false, 1), true, "matched, no s, sp=1");
    Test.assertEqualMessage(FgPoll.surfaceWait(true, true, 1), false, "s arrived");
    Test.assertEqualMessage(FgPoll.surfaceWait(true, false, null), false, "no sp: failed / old server / over budget");
    Test.assertEqualMessage(FgPoll.surfaceWait(true, false, 0), false, "sp=0");
    Test.assertEqualMessage(FgPoll.surfaceWait(true, false, "1"), false, "wrong type");
    Test.assertEqualMessage(FgPoll.surfaceWait(false, false, 1), false, "no match: other rules");
    return true;
}

(:test)
function testOffRoutePillOnEveryScreen(logger as Test.Logger) as Boolean {
    var m = new RideModel();
    m.offDist = 1800.0;
    m.preStart = true;   // matched, the rider still rides to the route start: the label shows as on the other screens
    Test.assertMessage(m.offRoute(), "label while riding to the route");
    m.preStart = false;
    Test.assertMessage(m.offRoute(), "label off the course");
    m.offDist = 0.0;
    Test.assertMessage(!m.offRoute(), "no label on the course");
    return true;
}

(:test)
function testFgPollAppOnly(logger as Test.Logger) as Boolean {
    Test.assertMessage(FgPoll.appOnly(true, false, false, true, true, false), "restarted on a course, pairing lost, window over: look for the app");
    Test.assertMessage(!FgPoll.appOnly(true, true, false, true, true, false), "the server may be asked: the usual rules");
    Test.assertMessage(!FgPoll.appOnly(true, false, true, true, true, false), "matched");
    Test.assertMessage(!FgPoll.appOnly(true, false, false, false, true, false), "no course");
    Test.assertMessage(!FgPoll.appOnly(true, false, false, true, false, false), "no phone");
    Test.assertMessage(!FgPoll.appOnly(true, false, false, true, true, true), "course skipped");
    Test.assertMessage(!FgPoll.appOnly(false, false, false, true, true, false), "build without a server");
    return true;
}
