import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
import Toybox.Time;
import Toybox.WatchUi;

// Unit tests of the pairing flow: QR parsing, when the setup screen shows, Skip persistence, the 1 h window after Skip,
// 401 re-registration, "paired" closing the screen, tap areas. QR fixtures come from segno (Python) for
// https://example.org/#HX7K2P: QR_M = 29 modules (EC level M), QR_L = 25 modules (EC level L); the module counts and
// spot checks below were computed on the Python matrix, not by QrCode.
(:test)
module SetupFx {
    const QR_M = "29;1fca987f10537a41174ad55d1740e05d1754405d104a87411fd5557f000edc00154161121523604915528c7712062d921d5e1fcb1f85bcc903c67cbb12b2d9aa1ee061cb043a6dcd15fe85d30828283a16fe15f00011b9171fc8775b104bd919175565f01741e194175d8a391046a3421fdf9333";
    const QR_L = "25;1fde87f10529411748c5d1742e5d1753c5d105cc411fd557f00187001cdb5f31a20aeb1aff29d1d145280d6e76105853631ae77cd060a5b81b4e9f2001e9111fc2d51105e3131749bf2174dc96175afbb10573f01fda549";
    const SKIP = [24, 630, 432, 130] as Array<Number>;
    const SKIP_L = [24, 630, 204, 130] as Array<Number>;
    const DONE_R = [252, 630, 204, 130] as Array<Number>;
    const HINT = [24, 18, 432, 210] as Array<Number>;

    function count(q as Dictionary) as Number {
        var n = q["n"] as Number;
        var rows = q["rows"] as Array<String>;
        var k = 0;
        for (var r = 0; r < n; r++) {
            for (var c = 0; c < n; c++) {
                k += QrCode.dark(rows, n, r, c) ? 1 : 0;
            }
        }
        return k;
    }

    // A stored cache entry with a code; at = time of the reply (left out when null).
    function stash(at as Number or Null) as Void {
        if (at == null) {
            Application.Storage.setValue("su", {"c" => "HX7K2P", "s" => "example.org", "q" => QR_L, "p" => 0});
        } else {
            Application.Storage.setValue("su", {"c" => "HX7K2P", "s" => "example.org", "q" => QR_L, "p" => 0, "at" => at});
        }
    }

    function clean() as Void {
        Application.Storage.deleteValue("skip");
        Application.Storage.deleteValue("done");
        Application.Storage.deleteValue("seen");
        Application.Storage.deleteValue("dev");
        Application.Storage.deleteValue("su");
        Application.Storage.deleteValue("net");
    }
}

(:test)
function testQrParseGood(logger as Test.Logger) as Boolean {
    var q = QrCode.parse(SetupFx.QR_M);
    Test.assertMessage(q != null, "parses M");
    var m = q as Dictionary;
    var n = m["n"] as Number;
    var rows = m["rows"] as Array<String>;
    Test.assertEqualMessage(n, 29, "n");
    Test.assertEqualMessage(rows.size(), 29, "rows");
    Test.assertEqualMessage(rows[0].length(), 8, "ceil(29/4) digits per row");
    Test.assertEqualMessage(SetupFx.count(m), 420, "dark modules");
    // spot checks computed on the Python matrix: (row, col) = 1 0 1 0 1 1 1 1
    Test.assertMessage(QrCode.dark(rows, n, 0, 0), "(0,0) finder corner");
    Test.assertMessage(!QrCode.dark(rows, n, 0, 7), "(0,7) separator");
    Test.assertMessage(QrCode.dark(rows, n, 0, 28), "(0,28) finder corner");
    Test.assertMessage(!QrCode.dark(rows, n, 7, 0), "(7,0) separator");
    Test.assertMessage(QrCode.dark(rows, n, 14, 14), "(14,14)");
    Test.assertMessage(QrCode.dark(rows, n, 28, 0), "(28,0)");
    Test.assertMessage(QrCode.dark(rows, n, 20, 9), "(20,9)");
    Test.assertMessage(QrCode.dark(rows, n, 12, 25), "(12,25)");
    var d1 = 0;
    var d2 = 0;
    for (var i = 0; i < n; i++) {
        d1 += QrCode.dark(rows, n, i, i) ? 1 : 0;
        d2 += QrCode.dark(rows, n, i, n - 1 - i) ? 1 : 0;
    }
    Test.assertEqualMessage(d1, 15, "main diagonal");
    Test.assertEqualMessage(d2, 21, "anti diagonal");
    var l = QrCode.parse(SetupFx.QR_L);
    Test.assertMessage(l != null, "parses L (25 modules, 7 digits per row)");
    Test.assertEqualMessage(((l as Dictionary)["n"] as Number), 25, "n of L");
    Test.assertEqualMessage(SetupFx.count(l as Dictionary), 332, "dark modules L");
    var rest = SetupFx.QR_M.substring(3, SetupFx.QR_M.length());
    var up = QrCode.parse("29;" + ((rest != null) ? rest.toUpper() : ""));
    Test.assertMessage(up != null, "upper-case hex parses");
    Test.assertEqualMessage(SetupFx.count(up as Dictionary), 420, "same modules from upper-case hex");
    return true;
}

(:test)
function testQrParseBad(logger as Test.Logger) as Boolean {
    var good = SetupFx.QR_M;
    var body = good.substring(3, good.length()) as String;
    Test.assertMessage(QrCode.parse(null) == null, "null");
    Test.assertMessage(QrCode.parse("") == null, "empty");
    Test.assertMessage(QrCode.parse("29") == null, "no separator");
    Test.assertMessage(QrCode.parse("29;") == null, "no rows");
    Test.assertMessage(QrCode.parse(";" + body) == null, "no size");
    Test.assertMessage(QrCode.parse("29;abc") == null, "short");
    Test.assertMessage(QrCode.parse(good.substring(0, good.length() - 1)) == null, "one digit missing");
    Test.assertMessage(QrCode.parse(good + "0") == null, "one digit too many");
    Test.assertMessage(QrCode.parse("29;" + body.substring(0, body.length() - 1) + "g") == null, "non-hex char");
    Test.assertMessage(QrCode.parse("29;" + body.substring(0, 5) + " " + body.substring(6, body.length())) == null, "space");
    Test.assertMessage(QrCode.parse("30;" + body) == null, "n is not 17 + 4v");
    Test.assertMessage(QrCode.parse("25;" + body) == null, "n does not match the data length");
    Test.assertMessage(QrCode.parse("17;" + body) == null, "n below version 1");
    Test.assertMessage(QrCode.parse("21;" + body.substring(0, 126)) != null, "any valid-length data of size 21 parses");
    Test.assertMessage(QrCode.parse("61;" + body) == null, "n above the limit");
    Test.assertMessage(QrCode.parse("-29;" + body) == null, "negative");
    Test.assertMessage(QrCode.parse("x;" + body) == null, "not a number");
    Test.assertMessage(QrCode.parse("029;" + body) == null, "size field too long");
    return true;
}

(:test)
function testAutoOpenAndAck(logger as Test.Logger) as Boolean {
    var none = SetupLogic.ACK_NONE;
    // (urlSet, paired, ack, timerSeen)
    Test.assertMessage(SetupLogic.autoOpen(true, false, none, false), "fresh: opens by itself");
    Test.assertMessage(!SetupLogic.autoOpen(false, false, none, false), "no server: never");
    Test.assertMessage(!SetupLogic.autoOpen(true, true, none, false), "paired: never");
    Test.assertMessage(!SetupLogic.autoOpen(true, false, none, true), "timer already ran: not mid-ride");
    Test.assertMessage(!SetupLogic.autoOpen(true, false, SetupLogic.ACK_SEEN, false), "seen: never again");
    Test.assertMessage(!SetupLogic.autoOpen(true, false, SetupLogic.ACK_DONE, false), "done: never again");
    Test.assertMessage(!SetupLogic.autoOpen(true, false, SetupLogic.ACK_SKIP, false), "skipped: never again");
    // the latest of skip / done / seen wins
    Test.assertEqualMessage(SetupLogic.ackKind(null, null, null), none, "nothing stored");
    Test.assertEqualMessage(SetupLogic.ackKind(5000, null, null), SetupLogic.ACK_SKIP, "only skip (older version)");
    Test.assertEqualMessage(SetupLogic.ackKind(null, 5000, 4000), SetupLogic.ACK_DONE, "done after seen");
    Test.assertEqualMessage(SetupLogic.ackKind(4000, null, 5000), SetupLogic.ACK_SEEN, "reopened after skip");
    Test.assertMessage(SetupLogic.ackAt(4000, 6000, 5000) == 6000, "window starts at the latest");
    Test.assertMessage(SetupLogic.ackAt(null, null, null) == null, "no window");
    Test.assertMessage(SetupLogic.windowOpen(1000, 1000 + 3599) && !SetupLogic.windowOpen(1000, 1000 + 3600), "1 h window");
    Test.assertMessage(!SetupLogic.windowOpen(null, 1000) && !SetupLogic.windowOpen(1000, 999), "no window / clock back");
    // a code must stay on screen for 5 s without a gap
    var s = SetupLogic.seenSince(null, 0, 10000, true);
    Test.assertMessage(s == 10000, "first draw with a code");
    s = SetupLogic.seenSince(s, 10000, 11000, true);
    Test.assertMessage(s == 10000, "kept");
    Test.assertMessage(!SetupLogic.seenEnough(s, 14999) && SetupLogic.seenEnough(s, 15000), "5 s");
    Test.assertMessage(SetupLogic.seenSince(s, 11000, 20000, true) == 20000, "a gap restarts the count");
    Test.assertMessage(SetupLogic.seenSince(s, 11000, 12000, false) == null, "no code on screen: reset");
    return true;
}

(:test)
function testModelOpensOnce(logger as Test.Logger) as Boolean {
    SetupFx.clean();
    var m = new SetupModel(true);
    m.load();
    Test.assertMessage(!m.show(), "not before the first tick");
    m.tick(false);
    Test.assertMessage(m.show(), "fresh start opens by itself");
    m.timerSeen = false;
    m.apply("HX7K2P", "example.org", SetupFx.QR_M, false);
    m.at = Time.now().value();
    m.drawn(1000, 100);
    m.drawn(2000, 101);
    Test.assertMessage(m.ack() == SetupLogic.ACK_NONE, "2 s: not seen yet");
    m.drawn(3000, 102);
    m.drawn(4000, 103);
    m.drawn(5000, 104);
    m.drawn(6000, 105);
    Test.assertMessage(m.ack() == SetupLogic.ACK_SEEN && m.winAt() == 105, "5 s on screen: seen, window starts");
    Test.assertMessage(m.show(), "it stays up while the rider looks at it");
    // field re-created (course selected / reopened / restart): never opens again by itself
    var again = new SetupModel(true);
    again.load();
    again.tick(false);
    Test.assertMessage(!again.show() && again.ack() == SetupLogic.ACK_SEEN, "re-created field: quiet");
    // 401 re-registration clears dev, su and routes, not the ack
    Application.Storage.deleteValue("su");
    Application.Storage.deleteValue("dev");
    var after401 = new SetupModel(true);
    after401.load();
    after401.tick(false);
    Test.assertMessage(!after401.show(), "after a 401 re-registration: quiet");
    // tap on the status: opens again and restarts the window; DONE closes it and remembers
    after401.reopen(900);
    Test.assertMessage(after401.show() && after401.winAt() == 900 && after401.byTap, "tap opens, window restarted");
    after401.tick(true);
    Test.assertMessage(after401.show(), "opened by a tap: stays mid-ride");
    after401.done(950);
    Test.assertMessage(!after401.show() && after401.ack() == SetupLogic.ACK_DONE, "DONE closes it");
    var third = new SetupModel(true);
    third.load();
    Test.assertMessage(third.ack() == SetupLogic.ACK_DONE && third.winAt() == 950 && third.doneAt == 950, "DONE survives a restart");
    Test.assertMessage(third.skipAt == null && third.seenAt == null, "only the newest ack is stored");
    third.skip(1000);
    Test.assertMessage(third.skipped() && !third.show(), "SKIP");
    // an automatic screen steps aside when the ride starts
    SetupFx.clean();
    var r = new SetupModel(true);
    r.load();
    r.tick(false);
    r.tick(true);
    Test.assertMessage(!r.show(), "ride started: the automatic screen closes");
    var p = new SetupModel(true);
    p.persist = false;
    p.tick(false);
    p.apply("HX7K2P", "example.org", SetupFx.QR_M, false);
    p.apply(null, "example.org", null, true);
    Test.assertMessage(!p.show(), "paired closes it");
    p.apply(null, "example.org", null, false);
    Test.assertMessage(!p.show(), "and it does not come back by itself");
    SetupFx.clean();
    return true;
}

(:test)
function testMigrationFromOldVersion(logger as Test.Logger) as Boolean {
    SetupFx.clean();
    // the previous version stored `skip`, `su` and `dev` only
    Application.Storage.setValue("skip", 5000);
    Application.Storage.setValue("dev", "token-not-logged");
    Application.Storage.setValue("su", {"c" => "HX7K2P", "s" => "example.org", "q" => SetupFx.QR_L, "p" => 0});
    var m = new SetupModel(true);
    m.load();
    m.tick(false);
    Test.assertMessage(m.ack() == SetupLogic.ACK_SKIP && m.winAt() == 5000 && !m.show(), "old skip = skipped, stays closed");
    Test.assertMessage(SetupLogic.storedWindow() == 5000, "the background reads the same window");
    Test.assertEqualMessage(m.view(false, false, false, 5100), Steps.VIEW_ADD, "skipped, no course: tap to add profile");
    // old state without a skip, unpaired: a screen that was never answered still opens once
    SetupFx.clean();
    Application.Storage.setValue("su", {"c" => "HX7K2P", "s" => "example.org", "q" => SetupFx.QR_L, "p" => 0});
    var n = new SetupModel(true);
    n.load();
    n.tick(false);
    Test.assertMessage(n.show() && n.state() == 0 && !n.hasCode(), "never answered: opens, old entry has no time: no code");
    SetupFx.stash(Time.now().value() - 100);
    n = new SetupModel(true);
    n.load();
    n.tick(false);
    Test.assertMessage(n.show() && n.state() == 2, "never answered: opens with the stored fresh code");
    // old paired state
    Application.Storage.setValue("su", {"c" => null, "s" => "example.org", "q" => null, "p" => 1});
    var p = new SetupModel(true);
    p.load();
    p.tick(false);
    Test.assertMessage(!p.show() && p.paired, "paired: never opens");
    SetupFx.clean();
    return true;
}

(:test)
function testViewTable(logger as Test.Logger) as Boolean {
    var no = Steps.VIEW_NONE;
    var add = Steps.VIEW_ADD;
    var st = Steps.VIEW_STEPS;
    var none = SetupLogic.ACK_NONE;
    var seen = SetupLogic.ACK_SEEN;
    var done = SetupLogic.ACK_DONE;
    var skip = SetupLogic.ACK_SKIP;
    // (showing, urlSet, paired, ack, winOpen, active, onLong, anyTrack)
    Test.assertEqualMessage(Steps.view(true, true, false, done, true, true, true, true, false), Steps.VIEW_SETUP, "setup screen up: unchanged");
    Test.assertEqualMessage(Steps.view(true, false, false, none, false, false, false, false, false), Steps.VIEW_SETUP, "setup wins over all");
    // 2. no server: nothing in the profile area
    Test.assertEqualMessage(Steps.view(false, false, false, none, false, false, false, false, false), no, "no server, no course");
    Test.assertEqualMessage(Steps.view(false, false, false, none, false, true, false, false, false), no, "no server, course, first 30 s");
    Test.assertEqualMessage(Steps.view(false, false, false, none, false, true, true, false, false), no, "no server, 30 s on the course");
    Test.assertEqualMessage(Steps.view(false, false, true, skip, false, true, true, true, false), no, "no server beats everything else");
    // 3. on the course for 30 s, tracks stored, no match
    Test.assertEqualMessage(Steps.view(false, true, true, done, true, true, true, true, false), add, "paired: no profile for this route");
    Test.assertEqualMessage(Steps.view(false, true, false, skip, false, true, true, true, false), add, "unpaired but tracks stored");
    Test.assertEqualMessage(Steps.view(false, true, true, done, true, true, true, false, false), st, "30 s but no tracks stored: checklist");
    Test.assertEqualMessage(Steps.view(false, true, true, done, true, true, false, true, false), st, "tracks stored, not yet 30 s: checklist");
    // 4. not paired and skipped / the window is over
    Test.assertEqualMessage(Steps.view(false, true, false, skip, true, true, false, false, false), add, "skipped, course: bar at once");
    Test.assertEqualMessage(Steps.view(false, true, false, skip, true, false, false, false, false), add, "skipped, no course");
    Test.assertEqualMessage(Steps.view(false, true, false, done, false, true, false, false, false), add, "DONE, window over, course");
    Test.assertEqualMessage(Steps.view(false, true, false, seen, false, false, false, false, false), add, "seen, window over, no course");
    // 5. the checklist
    Test.assertEqualMessage(Steps.view(false, true, false, none, false, true, false, false, false), st, "never seen, course");
    Test.assertEqualMessage(Steps.view(false, true, false, none, false, false, false, false, false), st, "never seen, no course");
    Test.assertEqualMessage(Steps.view(false, true, false, done, true, true, false, false, false), st, "DONE, window open, course");
    Test.assertEqualMessage(Steps.view(false, true, false, seen, true, false, false, false, false), st, "seen, window open, no course");
    Test.assertEqualMessage(Steps.view(false, true, true, done, true, true, false, false, false), st, "paired, course");
    Test.assertEqualMessage(Steps.view(false, true, true, skip, false, true, false, false, false), st, "paired always wins over an earlier SKIP");
    // 6. paired without a course
    Test.assertEqualMessage(Steps.view(false, true, true, done, true, false, false, false, false), add, "paired, no course");
    Test.assertEqualMessage(Steps.view(false, true, true, skip, false, false, false, false, false), add, "paired, skipped before, no course");
    // taps: the profile area opens the setup screen only while unpaired (checklist) or inviting
    Test.assertMessage(Steps.tappable(st, false) && Steps.tappable(st, true), "checklist: tappable, also when paired");
    Test.assertMessage(Steps.tappable(add, false) && Steps.tappable(add, true), "tap line: tappable");
    Test.assertMessage(!Steps.tappable(no, true) && !Steps.tappable(no, false), "no server: not tappable");
    Test.assertMessage(!Steps.tappable(Steps.VIEW_SETUP, false), "setup has its own buttons");
    return true;
}

(:test)
function testStepRows(logger as Test.Logger) as Boolean {
    var ph = Steps.STEP_PHONE;
    var rt = Steps.STEP_ROUTES;
    var mt = Steps.STEP_MATCH;
    // current step: the first thing missing, paired or not
    var c = new Steps.StepCtx();
    c.phone = false;
    Test.assertEqualMessage(Steps.currentFor(c), ph, "no phone");
    c.paired = true;
    c.edge = true;
    Test.assertEqualMessage(Steps.currentFor(c), ph, "no phone, paired, Edge ready: still Phone");
    c.phone = true;
    Test.assertEqualMessage(Steps.currentFor(c), rt, "phone back: Elevation");
    c.edge = false;
    Test.assertEqualMessage(Steps.currentFor(c), mt, "Edge not ready: Route");
    c.paired = false;
    Test.assertEqualMessage(Steps.currentFor(c), mt, "not paired: Route as well");
    // row states
    Test.assertEqualMessage(Steps.rowState(0, mt), Steps.ROW_DONE, "before the current one");
    Test.assertEqualMessage(Steps.rowState(1, mt), Steps.ROW_CUR, "the current one");
    Test.assertEqualMessage(Steps.rowState(2, mt), Steps.ROW_PENDING, "after it");
    Test.assertEqualMessage(Steps.rowState(1, ph), Steps.ROW_PENDING, "no phone: the rest is pending");
    Test.assertEqualMessage(Steps.stepName(ph) + Steps.stepName(mt) + Steps.stepName(rt), "phonematchroutes", "log names");
    // left texts: one fixed word per row in every state
    Test.assertEqualMessage(Steps.rowName(0) + "/" + Steps.rowName(1) + "/" + Steps.rowName(2), "Phone/Route/Elevation", "fixed words");
    // the phone dropout grace: 5 s after it was last seen
    Test.assertMessage(Steps.listPhone(true, null, 100), "there");
    Test.assertMessage(!Steps.listPhone(false, null, 100), "never there: no grace at the start");
    Test.assertMessage(Steps.listPhone(false, 1000, 5999), "gone 4.999 s: still counts");
    Test.assertMessage(!Steps.listPhone(false, 1000, 6000), "gone 5 s: gone");
    return true;
}

(:test)
function testStepMatchAndRight(logger as Test.Logger) as Boolean {
    var c = new Steps.StepCtx();
    c.active = true;
    c.hasPos = true;
    var cur = Steps.ROW_CUR;
    var ph = Steps.STEP_PHONE;
    var rt = Steps.STEP_ROUTES;
    var mt = Steps.STEP_MATCH;
    Test.assertEqualMessage(Steps.rightText(ph, cur, c), "not connected", "phone, current");
    Test.assertEqualMessage(Steps.rightText(ph, Steps.ROW_DONE, c), "", "phone, done: empty");
    // Elevation, not paired (the QR pairs and adds the GPX)
    Test.assertEqualMessage(Steps.rightText(rt, cur, c), "loading…", "no code yet");
    c.code = true;
    Test.assertEqualMessage(Steps.rightText(rt, cur, c), "tap for QR", "fresh code");
    c.waiting = true;
    Test.assertEqualMessage(Steps.rightText(rt, cur, c), "waiting for GPX…", "after Done");
    c.failed = true;
    Test.assertEqualMessage(Steps.rightText(rt, cur, c), "no server", "failed fetch beats waiting");
    c.failed = false;
    c.waiting = false;
    Test.assertEqualMessage(Steps.rightText(rt, cur, c), "tap for QR", "Done older than 10 min: the code again");
    c.code = false;
    Test.assertEqualMessage(Steps.rightText(rt, cur, c), "loading…", "Done older than 10 min, no code");
    Test.assertEqualMessage(Steps.rightText(rt, Steps.ROW_PENDING, c), "", "pending row: empty");
    // Elevation, paired
    c.paired = true;
    Test.assertEqualMessage(Steps.rightText(rt, cur, c), "loading…", "the server has not been asked yet");
    c.asked = true;
    Test.assertEqualMessage(Steps.rightText(rt, cur, c), "tap for QR", "asked");
    c.waiting = true;
    Test.assertEqualMessage(Steps.rightText(rt, cur, c), "waiting for GPX…", "paired, after Done");
    c.failed = true;
    Test.assertEqualMessage(Steps.rightText(rt, cur, c), "no server", "failed fetch beats waiting");
    c.failed = false;
    c.waiting = false;
    Test.assertEqualMessage(Steps.rightText(rt, Steps.ROW_DONE, c), "", "done row: empty");
    // Route
    Test.assertEqualMessage(Steps.rightText(mt, cur, c), "loading…", "position known, Edge not ready");
    c.hasPos = false;
    Test.assertEqualMessage(Steps.rightText(mt, cur, c), "waiting for GPS…", "no GPS");
    c.active = false;
    Test.assertEqualMessage(Steps.rightText(mt, cur, c), "not selected", "no course");
    Test.assertEqualMessage(Steps.rightText(mt, Steps.ROW_PENDING, c), "", "pending: empty");
    return true;
}

(:test)
function testModelViewAfterDone(logger as Test.Logger) as Boolean {
    SetupFx.clean();
    var m = new SetupModel(true);
    m.persist = false;
    m.tick(false);
    Test.assertEqualMessage(m.view(true, false, false, 100), Steps.VIEW_SETUP, "opened by itself: setup");
    m.apply("HX7K2P", "example.org", SetupFx.QR_M, false);
    m.done(100);
    Test.assertMessage(!m.show(), "DONE closes the screen");
    Test.assertEqualMessage(m.view(true, false, false, 101), Steps.VIEW_STEPS, "next frame: the checklist");
    Test.assertEqualMessage(m.view(false, false, false, 101), Steps.VIEW_STEPS, "also without a course");
    Test.assertEqualMessage(m.view(true, false, false, 100 + 3600), Steps.VIEW_ADD, "window over: add profile");
    m.apply(null, "example.org", null, true);
    Test.assertMessage(!m.show() && m.paired, "a fetch that says paired closes the setup screen");
    Test.assertEqualMessage(m.view(true, false, false, 100 + 3600), Steps.VIEW_STEPS, "paired wins over a window that is over");
    m.skip(200);
    Test.assertEqualMessage(m.view(true, false, false, 300), Steps.VIEW_ADD, "paired Skip: this course is left alone");
    m.courseEnded();
    m.skipAt = 200;   // an old stored Skip (from before the pairing)
    Test.assertEqualMessage(m.view(true, false, false, 300), Steps.VIEW_STEPS, "paired wins over an old SKIP");
    Test.assertEqualMessage(m.view(false, false, false, 300), Steps.VIEW_ADD, "paired, no course");
    return true;
}

(:test)
function testSetupStates(logger as Test.Logger) as Boolean {
    var m = new SetupModel(true);
    m.persist = false;
    Test.assertEqualMessage(m.state(), 0, "waiting for the first reply");
    m.netErr = true;
    Test.assertEqualMessage(m.state(), 1, "network error");
    m.apply("HX7K2P", "example.org", SetupFx.QR_M, false);
    Test.assertEqualMessage(m.state(), 2, "code ready");
    Test.assertMessage(!m.netErr, "a reply clears the error");
    Test.assertMessage(m.qr != null && !m.paired, "qr parsed, not paired");
    m.apply("HX7K2P", "example.org", "garbage", false);
    Test.assertMessage(m.qr == null && m.code != null, "bad qr: code only");
    m.apply(null, null, null, true);
    Test.assertMessage(m.paired && m.code == null, "paired reply has no code");
    m.apply(7, 8, 9, "yes");
    Test.assertMessage(!m.paired && m.code == null && m.site == null, "wrong types are ignored");
    m.apply("TOOLONGCODEXXXXX", "example.org", null, 1);
    Test.assertMessage(m.code == null && m.paired, "over-long code is ignored, 1 means paired");
    return true;
}

(:test)
function testFetchWindow(logger as Test.Logger) as Boolean {
    var t = 100000;
    Test.assertMessage(SetupLogic.fetchAllowed(true, false, null, t), "not skipped: fetching");
    Test.assertMessage(SetupLogic.fetchAllowed(true, false, t, t), "skipped just now: still fetching");
    Test.assertMessage(SetupLogic.fetchAllowed(true, false, t, t + 3599), "59 min 59 s after Skip");
    Test.assertMessage(!SetupLogic.fetchAllowed(true, false, t, t + 3600), "1 h after Skip: stop");
    Test.assertMessage(!SetupLogic.fetchAllowed(true, false, t, t + 90000), "long after Skip: stop");
    Test.assertMessage(!SetupLogic.fetchAllowed(true, false, t + 10, t), "clock went back: stop");
    Test.assertMessage(SetupLogic.fetchAllowed(true, true, t, t + 90000), "paired: always");
    Test.assertMessage(!SetupLogic.fetchAllowed(false, false, null, t), "no server: never");
    Test.assertEqualMessage(SetupLogic.FETCH_S, 300, "5 min: less throws InvalidBackgroundTimeException");
    // the model, after the reopen the window is open again
    var m = new SetupModel(true);
    m.persist = false;
    m.skip(t);
    Test.assertMessage(m.fetchAllowed(t + 100) && !m.fetchAllowed(t + 3600), "model: window");
    m.reopen(t + 90000);
    Test.assertMessage(m.fetchAllowed(t + 90010) && !m.fetchAllowed(t + 90000 + 3600), "status tapped: a new 1 h window");
    m.done(t + 100000);
    Test.assertMessage(m.fetchAllowed(t + 100100) && !m.fetchAllowed(t + 100000 + 3600), "DONE: 1 h window");
    return true;
}

(:test)
function testReRegister(logger as Test.Logger) as Boolean {
    Test.assertMessage(SetupLogic.reRegister(401, true), "401 with a stored device token");
    Test.assertMessage(!SetupLogic.reRegister(401, false), "401 with a new token: no loop");
    Test.assertMessage(!SetupLogic.reRegister(200, true), "200");
    Test.assertMessage(!SetupLogic.reRegister(-104, true), "no phone");
    Test.assertMessage(!SetupLogic.reRegister(429, true), "rate limited");
    Test.assertMessage(!SetupLogic.reRegister(500, true), "server error");
    return true;
}

(:test)
function testTapAreas(logger as Test.Logger) as Boolean {
    var none = SetupLogic.TAP_NONE;
    var sk = SetupLogic.TAP_SKIP;
    var dn = SetupLogic.TAP_DONE;
    var op = SetupLogic.TAP_OPEN;
    var sn = false;   // the profile area is not tappable
    var sa = true;
    // no code: one full-width SKIP, no DONE
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 240, 700, SetupFx.SKIP, null, SetupFx.HINT), sk, "full-width button");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 24, 630, SetupFx.SKIP, null, SetupFx.HINT), sk, "top-left corner is inside");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 455, 759, SetupFx.SKIP, null, SetupFx.HINT), sk, "bottom-right is inside");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 456, 700, SetupFx.SKIP, null, SetupFx.HINT), none, "right of the area");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 23, 700, SetupFx.SKIP, null, SetupFx.HINT), none, "left of the area");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 240, 629, SetupFx.SKIP, null, SetupFx.HINT), none, "above the area");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 240, 760, SetupFx.SKIP, null, SetupFx.HINT), none, "below the area");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 240, 300, SetupFx.SKIP, null, SetupFx.HINT), none, "QR: not ours");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sa, 240, 180, SetupFx.SKIP, null, SetupFx.HINT), none, "status area is dead while setup shows");
    // a code: SKIP left, DONE right, a dead gap between them
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 100, 700, SetupFx.SKIP_L, SetupFx.DONE_R, SetupFx.HINT), sk, "SKIP");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 380, 700, SetupFx.SKIP_L, SetupFx.DONE_R, SetupFx.HINT), dn, "DONE");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 227, 700, SetupFx.SKIP_L, SetupFx.DONE_R, SetupFx.HINT), sk, "last column of SKIP");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 228, 700, SetupFx.SKIP_L, SetupFx.DONE_R, SetupFx.HINT), none, "gap");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 251, 700, SetupFx.SKIP_L, SetupFx.DONE_R, SetupFx.HINT), none, "gap");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 252, 700, SetupFx.SKIP_L, SetupFx.DONE_R, SetupFx.HINT), dn, "first column of DONE");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 456, 700, SetupFx.SKIP_L, SetupFx.DONE_R, SetupFx.HINT), none, "right of DONE");
    // normal screen: only a tappable profile area
    Test.assertEqualMessage(SetupLogic.tapAction(false, sa, 240, 180, SetupFx.SKIP, null, SetupFx.HINT), op, "add profile opens setup");
    Test.assertEqualMessage(SetupLogic.tapAction(false, sa, 240, 20, SetupFx.SKIP, null, SetupFx.HINT), op, "the whole profile area");
    Test.assertEqualMessage(SetupLogic.tapAction(false, sa, 240, 227, SetupFx.SKIP, null, SetupFx.HINT), op, "down to y 227");
    Test.assertEqualMessage(SetupLogic.tapAction(false, sa, 240, 228, SetupFx.SKIP, null, SetupFx.HINT), none, "below the area: Garmin's");
    Test.assertEqualMessage(SetupLogic.tapAction(false, sa, 23, 100, SetupFx.SKIP, null, SetupFx.HINT), none, "left of the area");
    Test.assertEqualMessage(SetupLogic.tapAction(false, sa, 240, 400, SetupFx.SKIP, null, SetupFx.HINT), none, "elsewhere: Garmin's");
    Test.assertEqualMessage(SetupLogic.tapAction(false, sn, 240, 180, SetupFx.SKIP, null, SetupFx.HINT), none, "no status, no tap");
    Test.assertEqualMessage(SetupLogic.tapAction(false, sn, 240, 700, SetupFx.SKIP, null, SetupFx.HINT), none, "Skip area is dead when hidden");
    return true;
}

// The largest server reply (JSON <= 4500 bytes) as kept in Storage and what it costs in
// memory. Every string is built separately, like the parsed reply the foreground receives.
(:test, :typecheck(false))
function testLargestReplyStorage(logger as Test.Logger) as Boolean {
    var before = System.getSystemStats().usedMemory;
    var list = [] as Array<Dictionary>;
    for (var i = 0; i < 4; i++) {
        var p = "";
        var e = "";
        var t = "t1;49;419802,28201;";
        for (var k = 0; k < 600; k++) {
            p += "A";
        }
        for (var k = 0; k < 125; k++) {
            e += "AB";
        }
        for (var k = 0; k < 49; k++) {
            t += "ABCD";
        }
        list.add({"id" => "12345678" + i, "name" => "0123456789012345678901234567890123456789012345678901234567" + i,
                  "len" => 46991, "p" => p, "e" => e, "t" => t, "hi" => 1035, "lo" => 4,
                  "changed" => 1788000000});
    }
    var mem = System.getSystemStats().usedMemory - before;
    var b2 = System.getSystemStats().usedMemory;
    var q = QrCode.parse(SetupFx.QR_M);
    logger.debug("parsed QR (29 modules, " + (q != null) + "): " + (System.getSystemStats().usedMemory - b2) + " bytes of heap");
    var ok = true;
    try {
        Application.Storage.setValue("routes", list);
        Application.Storage.setValue("su", {"c" => "HX7K2P", "s" => "example.org", "q" => SetupFx.QR_M, "p" => 1});
    } catch (ex) {
        ok = false;
    }
    logger.debug("4 routes of ~1.1 KB (reply ~4.4 KB): " + mem + " bytes of heap; stored in Storage without exception: " + ok);
    var big = [] as Array<Dictionary>;   // twice the cap, still far below the 32 KB limit of one value
    for (var i = 0; i < 8; i++) {
        big.add(list[i % 4]);
    }
    var bigOk = true;
    try {
        Application.Storage.setValue("routes", big);
    } catch (ex) {
        bigOk = false;
    }
    logger.debug("8 such routes (~9 KB) in one value: " + (bigOk ? "stored" : "StorageFullException / rejected"));
    Application.Storage.deleteValue("routes");
    SetupFx.clean();
    Test.assertMessage(ok, "the largest reply fits in Storage");
    return true;
}

(:test)
function testFetchScheduleNextAllowed(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(FetchSchedule.nextAllowed(null, 1000), 1000, "never fetched: now");
    Test.assertEqualMessage(FetchSchedule.nextAllowed(900, 1000), 1200, "100 s after the last event: last + 300");
    Test.assertEqualMessage(FetchSchedule.nextAllowed(700, 1000), 1000, "exactly 300 s: now");
    Test.assertEqualMessage(FetchSchedule.nextAllowed(100, 1000), 1000, "long ago: now");
    Test.assertMessage(FetchSchedule.nextAllowed(990, 1000) >= 990 + 300, "never earlier than last + 300");
    return true;
}

(:test)
function testFetchScheduleReady(logger as Test.Logger) as Boolean {
    Test.assertMessage(!FetchSchedule.ready(0, 0), "no phone, just started");
    Test.assertMessage(!FetchSchedule.ready(9, 9), "phone for 9 s: not yet");
    Test.assertMessage(FetchSchedule.ready(10, 10), "phone for 10 s");
    Test.assertMessage(!FetchSchedule.ready(0, 59), "no phone flag for 59 s");
    Test.assertMessage(FetchSchedule.ready(0, 60), "no phone flag for 60 s: try anyway");
    return true;
}

(:test)
function testFetchScheduleAction(logger as Test.Logger) as Boolean {
    var none = FetchSchedule.ACT_NONE;
    var reg = FetchSchedule.ACT_REGISTER;
    var del = FetchSchedule.ACT_DELETE;
    // (wanted, pending, ready, byPhone, connected)
    Test.assertEqualMessage(FetchSchedule.action(true, false, true, true, true), reg, "phone ready: register");
    Test.assertEqualMessage(FetchSchedule.action(true, false, false, true, true), none, "phone not stable yet: wait");
    Test.assertEqualMessage(FetchSchedule.action(true, false, false, true, false), none, "no phone: wait");
    Test.assertEqualMessage(FetchSchedule.action(true, true, true, true, true), none, "pending and phone there");
    Test.assertEqualMessage(FetchSchedule.action(true, true, false, true, false), del, "pending, phone gone: delete");
    Test.assertEqualMessage(FetchSchedule.action(true, true, true, false, false), none, "registered anyway: keep");
    Test.assertEqualMessage(FetchSchedule.action(false, true, true, true, true), del, "not wanted (skip window over): delete");
    Test.assertEqualMessage(FetchSchedule.action(false, false, true, true, true), none, "not wanted, nothing pending");
    return true;
}

(:test)
function testWaitStateAndTexts(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(SetupLogic.waitState(true, false, true), 2, "code beats everything");
    Test.assertEqualMessage(SetupLogic.waitState(false, false, false), 3, "no phone");
    Test.assertEqualMessage(SetupLogic.waitState(false, false, true), 3, "no phone, failed before");
    Test.assertEqualMessage(SetupLogic.waitState(false, true, false), 0, "connected, waiting");
    Test.assertEqualMessage(SetupLogic.waitState(false, true, true), 1, "connected, failed");
    Test.assertEqualMessage(FetchSchedule.countdown(272), "4:32", "countdown");
    Test.assertEqualMessage(FetchSchedule.countdown(300), "5:00", "full gap");
    Test.assertEqualMessage(FetchSchedule.countdown(9), "0:09", "seconds padded");
    Test.assertEqualMessage(FetchSchedule.countdown(-3), "0:00", "never negative");
    Test.assertEqualMessage(FetchSchedule.line(1234, "fetch-fail", -104, false), "EU t=1234 fetch-fail code=-104 phone=0", "log line");
    Test.assertEqualMessage(FetchSchedule.line(5, "phone", null, true), "EU t=5 phone code=- phone=1", "log line, no code");
    var m = new SetupModel(true);
    m.persist = false;
    m.netErr = true;
    m.phone = false;
    Test.assertEqualMessage(m.state(), 3, "model: phone first");
    m.phone = true;
    Test.assertEqualMessage(m.state(), 1, "model: failed");
    return true;
}

(:test)
function testCodeFresh(logger as Test.Logger) as Boolean {
    var t = 100000;
    Test.assertMessage(SetupLogic.codeFresh(t - 5, t, false), "just replied");
    Test.assertMessage(SetupLogic.codeFresh(t - 360, t, false), "360 s: still shown");
    Test.assertMessage(!SetupLogic.codeFresh(t - 361, t, false), "361 s: unknown");
    Test.assertMessage(!SetupLogic.codeFresh(null, t, false), "old entry without a time");
    Test.assertMessage(!SetupLogic.codeFresh(null, t, true), "no time, even live");
    Test.assertMessage(!SetupLogic.codeFresh(t + 1, t, false), "clock set backwards");
    Test.assertMessage(!SetupLogic.codeFresh(t + 1, t, true), "clock set backwards, live");
    Test.assertMessage(SetupLogic.codeFresh(t - 900, t, true), "reply in this run and fetches go on: kept");
    Test.assertMessage(!SetupLogic.codeFresh(t - 900, t, false), "phone gone, no fetch: unknown");
    return true;
}

(:test)
function testModelLoadsCodeOnlyWhenFresh(logger as Test.Logger) as Boolean {
    var now = Time.now().value();
    var ats = [now - 10, now - 400, null, now + 600] as Array<Number or Null>;
    for (var i = 0; i < ats.size(); i++) {
        var want = (i == 0);
        SetupFx.clean();
        SetupFx.stash(ats[i]);
        var m = new SetupModel(true);
        m.load();
        Test.assertEqualMessage(m.hasCode(), want, "fresh code, case " + i.format("%d"));
        Test.assertEqualMessage(m.state(), want ? 2 : 0, "state, case " + i.format("%d"));
        var c = new Steps.StepCtx();
        c.code = m.hasCode();
        Test.assertEqualMessage(Steps.rightText(Steps.STEP_ROUTES, Steps.ROW_CUR, c),
                                want ? "tap for QR" : "loading…", "pairing right text, case " + i.format("%d"));
    }
    // stale code and a failed fetch: the setup screen says so; paired from the cache stays trusted
    SetupFx.clean();
    SetupFx.stash(now - 1000);
    var f = new SetupModel(true);
    f.load();
    Application.Storage.setValue("net", {"at" => now - 20, "c" => -104});
    f.load();
    Test.assertEqualMessage(f.state(), 1, "stale code after a failed fetch: Couldn't reach the server");
    f.phone = false;
    Test.assertEqualMessage(f.state(), 3, "no phone: Connect your phone");
    Application.Storage.setValue("su", {"c" => null, "s" => "example.org", "q" => null, "p" => 1});
    var p = new SetupModel(true);
    p.load();
    Test.assertMessage(p.paired, "paired without a time stays trusted");
    // a code on screen goes stale: gone, and the tap areas and the seen count follow the state
    SetupFx.clean();
    SetupFx.stash(now - 359);
    var g = new SetupModel(true);
    g.load();
    g.tick(false);
    Test.assertMessage(g.state() == 2, "just inside the limit");
    g.at = now - 361;
    Test.assertMessage(g.state() == 0, "went stale on screen");
    var two = g.state() == 2;
    Test.assertEqualMessage(SetupLogic.tapAction(true, false, 300, 700, two ? SetupFx.SKIP_L : SetupFx.SKIP,
                            two ? SetupFx.DONE_R : null, SetupFx.HINT), SetupLogic.TAP_SKIP, "the DONE area is gone with the code");
    Test.assertEqualMessage(SetupLogic.tapAction(true, false, 200, 700, SetupFx.SKIP, null, SetupFx.HINT), SetupLogic.TAP_SKIP,
                            "full-width SKIP");
    g.drawn(1000, 100);
    g.drawn(7000, 106);
    Test.assertMessage(g.ack() == SetupLogic.ACK_NONE, "a stale code is never counted as seen");
    SetupFx.clean();
    return true;
}

// With the phone there the checklist only moves forward; a dropout under 5 s changes nothing, a longer one goes to Phone and back.
(:test)
function testCurrentNeverGoesBack(logger as Test.Logger) as Boolean {
    var c = new Steps.StepCtx();
    c.active = true;
    var seq = [[false, false, false], [true, false, false], [true, true, false], [true, true, true]] as Array<Array<Boolean>>;
    var last = -1;
    for (var i = 0; i < seq.size(); i++) {
        c.hasPos = seq[i][0];
        c.edge = seq[i][1];
        c.asked = seq[i][2];
        for (var pd = 0; pd < 2; pd++) {
            c.paired = pd == 1;
            var cur = Steps.currentFor(c);
            Test.assertMessage(cur >= last, "never back, step " + i.format("%d"));
            c.phone = false;
            Test.assertEqualMessage(Steps.currentFor(c), Steps.STEP_PHONE, "no phone: Phone");
            c.phone = true;
            Test.assertEqualMessage(Steps.currentFor(c), cur, "phone back: the step it was at");
        }
        last = Steps.currentFor(c);
    }
    // a dropout of 3 s and one of 8 s, through the grace function
    var up = 1000;
    Test.assertEqualMessage(Steps.listPhone(false, up, up + 3000), true, "3 s dropout: the list does not move");
    Test.assertEqualMessage(Steps.listPhone(false, up, up + 8000), false, "8 s dropout: Phone");
    // the incident: Route "waiting for GPS…", then Elevation "loading…", "tap for QR" only once asked
    var d = new Steps.StepCtx();
    d.paired = true;
    d.active = true;
    Test.assertEqualMessage(Steps.currentFor(d), Steps.STEP_MATCH, "no GPS: Route");
    Test.assertEqualMessage(Steps.rightText(Steps.STEP_MATCH, Steps.ROW_CUR, d), "waiting for GPS…", "Route: waiting for GPS");
    d.hasPos = true;
    d.edge = true;
    Test.assertEqualMessage(Steps.currentFor(d), Steps.STEP_ROUTES, "Edge ready: Elevation");
    Test.assertEqualMessage(Steps.rightText(Steps.STEP_ROUTES, Steps.ROW_CUR, d), "loading…", "loading, never tap for QR before asked");
    d.asked = true;
    Test.assertEqualMessage(Steps.rightText(Steps.STEP_ROUTES, Steps.ROW_CUR, d), "tap for QR", "asked: tap for QR");
    return true;
}

// A failure stored before the field started (or before the QR screen was reopened) is old news; a newer one counts.
(:test)
function testStaleFailureIgnored(logger as Test.Logger) as Boolean {
    var now = Time.now().value();
    SetupFx.clean();
    Application.Storage.setValue("su", {"c" => null, "s" => "example.org", "q" => null, "p" => 1, "at" => now - 50});
    Application.Storage.setValue("net", {"at" => now - 30, "c" => -104});
    var m = new SetupModel(true);
    m.load();
    Test.assertMessage(!m.failed && m.errCode == null, "old failure at the start is ignored");
    m.load();
    Test.assertMessage(!m.failed, "still ignored on the next load");
    Application.Storage.setValue("net", {"at" => now - 5, "c" => -300});
    m.load();
    Test.assertMessage(m.failed && m.errCode == -300, "a newer failure counts");
    m.reopen(now);
    Test.assertMessage(!m.failed && m.errCode == null, "reopen clears it");
    m.load();
    Test.assertMessage(!m.failed, "the same failure stays ignored after reopen");
    Application.Storage.setValue("net", {"at" => now + 3, "c" => -104});
    m.load();
    Test.assertMessage(m.failed && m.errCode == -104, "a failure after reopen counts");
    m.reopen(now);
    Application.Storage.setValue("net", {"at" => now - 60, "c" => -300});
    m.load();
    Test.assertMessage(m.failed && m.errCode == -300, "also when the clock was set back");
    SetupFx.clean();
    return true;
}

// The setup screen: buttons, texts and tap areas, all pure.
(:test)
function testSetupLayout(logger as Test.Logger) as Boolean {
    Test.assertEqualMessage(SetupLogic.buttons(2), SetupLogic.BTN_BOTH, "code: Skip + Done");
    for (var st = 0; st < 4; st++) {
        if (st != 2) {
            Test.assertEqualMessage(SetupLogic.buttons(st), SetupLogic.BTN_SKIP, "no code: full-width Skip, state " + st.format("%d"));
        }
    }
    Test.assertEqualMessage(SetupLogic.setupLine(2, true), "Scan and add your GPX", "QR");
    Test.assertEqualMessage(SetupLogic.setupLine(2, false), "Enter this code on the site", "code without QR");
    Test.assertEqualMessage(SetupLogic.setupLine(0, false), "Scan and add your GPX", "waiting");
    Test.assertEqualMessage(SetupLogic.setupLine(3, false), "Scan and add your GPX", "no phone");
    Test.assertEqualMessage(SetupLogic.setupHint(2), "Added the GPX? Tap Done", "code");
    Test.assertEqualMessage(SetupLogic.setupHint(0), "Everything else works without it", "no code");
    Test.assertMessage(SetupLogic.uploadWaiting(1000, 1000) && SetupLogic.uploadWaiting(1000, 1599), "10 min after Done");
    Test.assertMessage(!SetupLogic.uploadWaiting(1000, 1600) && !SetupLogic.uploadWaiting(null, 1000) && !SetupLogic.uploadWaiting(1000, 999),
                       "over / never / clock back");
    return true;
}

// A paired rider opens the screen with a tap: a fetch (every 5 min) does not close it, Done does and writes nothing,
// a matched route and the unpaired -> paired transition close it.
(:test)
function testPairedModelFlow(logger as Test.Logger) as Boolean {
    SetupFx.clean();
    var m = new SetupModel(true);
    m.persist = false;
    m.tick(true);   // timer running: never opens by itself
    m.apply("HX7K2P", "example.org", SetupFx.QR_M, true);
    Test.assertMessage(m.paired && !m.show(), "paired: nothing opens by itself");
    m.reopen(500);
    Test.assertMessage(m.show() && m.byTap && m.ack() == SetupLogic.ACK_NONE && m.winAt() == null, "tap opens it, no acknowledgement");
    m.apply("HX7K2P", "example.org", SetupFx.QR_M, true);   // a fetch arrives
    Test.assertMessage(m.show(), "still open after a fetch reply");
    m.tick(true);
    Test.assertMessage(m.show(), "still open mid-ride");
    m.drawn(1000, 100);
    m.drawn(9000, 108);
    Test.assertMessage(m.ack() == SetupLogic.ACK_NONE, "seen is not recorded for a paired rider");
    Test.assertMessage(m.fetchAllowed(100000), "fetching is never stopped");
    m.done(600);
    Test.assertMessage(!m.show() && m.qrDoneAt == 600 && m.lastDone() == 600, "Done closes it and starts the countdown");
    Test.assertMessage(m.skipAt == null && m.doneAt == null && m.seenAt == null && m.fetchAllowed(100000), "no skip / done / seen written");
    m.apply("HX7K2P", "example.org", SetupFx.QR_M, true);
    Test.assertMessage(!m.show(), "a fetch does not open it");
    // a matched route closes it
    m.reopen(700);
    Test.assertMessage(m.show(), "reopened");
    m.matched();
    Test.assertMessage(!m.show(), "matched route: closed");
    // unpaired -> paired closes it, a paired one does not close on later replies
    var u = new SetupModel(true);
    u.persist = false;
    u.tick(false);
    Test.assertMessage(u.show(), "unpaired: opens by itself");
    u.apply("HX7K2P", "example.org", SetupFx.QR_M, false);
    Test.assertMessage(u.show(), "unpaired reply: stays");
    u.apply("HX7K2P", "example.org", SetupFx.QR_M, true);
    Test.assertMessage(!u.show(), "the state changes to paired: closed");
    u.reopen(800);
    u.apply("HX7K2P", "example.org", SetupFx.QR_M, true);
    Test.assertMessage(u.show(), "then it stays open");
    u.matched();
    var w = new SetupModel(true);
    w.persist = false;
    w.tick(true);
    w.reopen(900);   // unpaired: unchanged, writes the seen acknowledgement
    Test.assertMessage(w.show() && w.ack() == SetupLogic.ACK_SEEN && w.winAt() == 900, "unpaired reopen unchanged");
    w.matched();
    Test.assertMessage(w.show(), "unpaired: a match does not touch it");
    w.done(950);
    Test.assertMessage(w.ack() == SetupLogic.ACK_DONE && w.qrDoneAt == null, "unpaired Done unchanged");
    SetupFx.clean();
    return true;
}

// Paired Skip: memory only, the profile area leaves the rider alone until a tap, a match, Done or the end of the course.
(:test)
function testPairedSkipFlow(logger as Test.Logger) as Boolean {
    SetupFx.clean();
    var m = new SetupModel(true);
    m.persist = false;
    m.tick(true);
    m.apply("HX7K2P", "example.org", SetupFx.QR_M, true);
    Test.assertEqualMessage(m.view(true, true, true, 100), Steps.VIEW_ADD, "before: no profile for this route");
    m.reopen(100);
    m.skip(110);
    Test.assertMessage(!m.show() && m.courseSkip, "paired Skip closes the screen and sets the flag");
    Test.assertMessage(m.skipAt == null && m.doneAt == null && m.seenAt == null && m.ack() == SetupLogic.ACK_NONE, "nothing written");
    Test.assertMessage(m.fetchAllowed(100000), "fetching goes on");
    Test.assertEqualMessage(m.view(true, true, true, 111), Steps.VIEW_ADD, "course: hint Tap to add elevation & surface");
    Test.assertEqualMessage(m.view(true, false, false, 111), Steps.VIEW_ADD, "also before 30 s / without tracks");
    Test.assertEqualMessage(m.view(false, false, false, 111), Steps.VIEW_ADD, "no course: start one, tap to add");
    m.apply("HX7K2P", "example.org", SetupFx.QR_M, true);   // a fetch reply
    Test.assertEqualMessage(m.view(true, true, true, 112), Steps.VIEW_ADD, "still the bar after a reply");
    Test.assertMessage(Steps.tappable(Steps.VIEW_ADD, true), "tappable");
    m.reopen(120);
    Test.assertMessage(m.show() && !m.courseSkip, "a tap opens the screen and clears the skip");
    Test.assertEqualMessage(m.view(true, true, true, 121), Steps.VIEW_SETUP, "setup shows");
    // Done clears it, a match clears it, the end of the course clears it
    m.skip(130);
    m.done(131);
    Test.assertMessage(!m.courseSkip && !m.show(), "Done clears");
    m.skip(140);
    m.matched();
    Test.assertMessage(!m.courseSkip, "a matched route clears");
    Test.assertEqualMessage(m.view(true, true, true, 141), Steps.VIEW_ADD, "back to no profile");
    m.skip(150);
    m.courseEnded();
    Test.assertMessage(!m.courseSkip, "the end of the course clears");
    // unpaired Skip is unchanged: stored, no flag
    var u = new SetupModel(true);
    u.persist = false;
    u.tick(true);
    u.skip(200);
    Test.assertMessage(!u.courseSkip && u.skipped(), "unpaired Skip: the old way");
    // later of the two Done times
    var d = new SetupModel(true);
    d.persist = false;
    Test.assertMessage(d.lastDone() == null, "no Done");
    d.doneAt = 500;
    Test.assertMessage(d.lastDone() == 500, "pairing Done");
    d.qrDoneAt = 700;
    Test.assertMessage(d.lastDone() == 700, "QR Done is later");
    d.doneAt = 900;
    Test.assertMessage(d.lastDone() == 900, "pairing Done is later");
    SetupFx.clean();
    return true;
}

(:test)
function testPhoneApp(logger as Test.Logger) as Boolean {
    Test.assertMessage(PhoneApp.ask(true, true, 9, 1), "routes in the app: always asked, also by the background");
    Test.assertMessage(!PhoneApp.ask(false, true, 0, 0), "the background never looks for an unknown app");
    Test.assertMessage(PhoneApp.ask(false, false, 2, 1), "the foreground looks for it");
    Test.assertMessage(!PhoneApp.ask(false, false, 3, 7), "3 misses: not every time");
    Test.assertMessage(PhoneApp.ask(false, false, 3, 12), "but every 6th");
    var none = [] as Array<Dictionary>;
    Test.assertMessage(PhoneApp.owns(200, {"v" => 1, "routes" => none, "app" => 1}), "an empty list of the app counts");
    Test.assertMessage(!PhoneApp.owns(200, {"v" => 1, "routes" => none, "app" => 0}), "app only for the battery: the server");
    Test.assertMessage(!PhoneApp.owns(200, {"v" => 1}), "an older app or another answer");
    Test.assertMessage(!PhoneApp.owns(404, null), "404 of an older app");
    Test.assertMessage(!PhoneApp.owns(-300, null), "no app");
    // what the rider reads
    var c = new Steps.StepCtx();
    c.active = true;
    c.edge = true;
    c.paired = true;
    c.app = true;
    Test.assertEqualMessage(Steps.rightText(Steps.STEP_ROUTES, Steps.ROW_CUR, c), "loading…", "app not asked yet");
    c.asked = true;
    Test.assertEqualMessage(Steps.rightText(Steps.STEP_ROUTES, Steps.ROW_CUR, c), "add it in the app", "no such route in the app");
    c.failed = true;
    Test.assertEqualMessage(Steps.rightText(Steps.STEP_ROUTES, Steps.ROW_CUR, c), "open the phone app", "the app does not answer");
    Test.assertEqualMessage(Steps.addLine(true), "Add the GPX in the phone app", "the line, with the app");
    Test.assertEqualMessage(Steps.addLine(false), "Tap to add elevation & surface", "the line, without");
    return true;
}
