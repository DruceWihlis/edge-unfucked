import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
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
    const HINT = [24, 140, 432, 100] as Array<Number>;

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
    Test.assertEqualMessage(m.status(false, 5100), SetupLogic.STATUS_ADD, "skipped: tap to add profile");
    // old state without a skip, unpaired: a screen that was never answered still opens once
    SetupFx.clean();
    Application.Storage.setValue("su", {"c" => "HX7K2P", "s" => "example.org", "q" => SetupFx.QR_L, "p" => 0});
    var n = new SetupModel(true);
    n.load();
    n.tick(false);
    Test.assertMessage(n.show() && n.state() == 2, "never answered: opens with the stored code");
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
function testStatusTable(logger as Test.Logger) as Boolean {
    var none = SetupLogic.STATUS_NONE;
    var add = SetupLogic.STATUS_ADD;
    var wait = SetupLogic.STATUS_WAIT;
    var up = SetupLogic.STATUS_UPLOAD;
    var t = 10000;
    var in = t + 100;       // inside the window
    var out = t + 3600;     // window over
    // (urlSet, paired, ack, winAt, now, noProfile, showing)
    Test.assertEqualMessage(SetupLogic.status(true, false, SetupLogic.ACK_DONE, t, in, false, false), wait, "DONE, in window");
    Test.assertEqualMessage(SetupLogic.status(true, false, SetupLogic.ACK_SEEN, t, in, false, false), wait, "seen only, in window");
    Test.assertEqualMessage(SetupLogic.status(true, false, SetupLogic.ACK_DONE, t, in, true, false), wait, "DONE, in window, no profile");
    Test.assertEqualMessage(SetupLogic.status(true, false, SetupLogic.ACK_DONE, t, out, false, false), add, "DONE, window over");
    Test.assertEqualMessage(SetupLogic.status(true, false, SetupLogic.ACK_SEEN, t, out, false, false), add, "seen, window over");
    Test.assertEqualMessage(SetupLogic.status(true, false, SetupLogic.ACK_SKIP, t, in, false, false), add, "skipped");
    Test.assertEqualMessage(SetupLogic.status(true, false, SetupLogic.ACK_SKIP, t, out, false, false), add, "skipped, window over");
    Test.assertEqualMessage(SetupLogic.status(true, false, SetupLogic.ACK_NONE, null, in, true, false), add, "never seen, course without profile");
    Test.assertEqualMessage(SetupLogic.status(true, false, SetupLogic.ACK_NONE, null, in, false, false), none, "never seen, nothing to say");
    Test.assertEqualMessage(SetupLogic.status(true, true, SetupLogic.ACK_DONE, t, in, true, false), up, "paired, course, no profile");
    Test.assertEqualMessage(SetupLogic.status(true, true, SetupLogic.ACK_NONE, null, in, true, false), up, "paired, never acknowledged");
    Test.assertEqualMessage(SetupLogic.status(true, true, SetupLogic.ACK_DONE, t, in, false, false), none, "paired, no course: nothing extra");
    Test.assertEqualMessage(SetupLogic.status(false, false, SetupLogic.ACK_SKIP, t, in, true, false), none, "no server: never");
    Test.assertEqualMessage(SetupLogic.status(true, false, SetupLogic.ACK_DONE, t, in, true, true), none, "not while the setup screen shows");
    // texts of the waiting status: the countdown only while a fetch is really scheduled
    Test.assertEqualMessage(SetupLogic.waitSub(true, true, 130), "Next check in 2:10 \u00b7 tap for QR", "scheduled");
    Test.assertEqualMessage(SetupLogic.waitSub(false, true, 130), "Connect your phone \u00b7 tap for QR", "no phone");
    Test.assertEqualMessage(SetupLogic.waitSub(true, false, 130), "Tap for QR", "nothing scheduled: no countdown");
    Test.assertMessage(SetupLogic.expectsRoutes(true, true), "routes expected");
    Test.assertMessage(!SetupLogic.expectsRoutes(true, false) && !SetupLogic.expectsRoutes(false, true), "none expected");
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
    var sn = SetupLogic.STATUS_NONE;
    var sa = SetupLogic.STATUS_ADD;
    var sw = SetupLogic.STATUS_WAIT;
    var su = SetupLogic.STATUS_UPLOAD;
    // no code: one full-width SKIP, no DONE
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 240, 700, SetupFx.SKIP, null, SetupFx.HINT), sk, "full-width button");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 24, 630, SetupFx.SKIP, null, SetupFx.HINT), sk, "top-left corner is inside");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 455, 759, SetupFx.SKIP, null, SetupFx.HINT), sk, "bottom-right is inside");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 456, 700, SetupFx.SKIP, null, SetupFx.HINT), none, "right of the area");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 23, 700, SetupFx.SKIP, null, SetupFx.HINT), none, "left of the area");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 240, 629, SetupFx.SKIP, null, SetupFx.HINT), none, "above the area");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 240, 760, SetupFx.SKIP, null, SetupFx.HINT), none, "below the area");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 240, 300, SetupFx.SKIP, null, SetupFx.HINT), none, "QR: not ours");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sw, 240, 180, SetupFx.SKIP, null, SetupFx.HINT), none, "status area is dead while setup shows");
    // a code: SKIP left, DONE right, a dead gap between them
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 100, 700, SetupFx.SKIP_L, SetupFx.DONE_R, SetupFx.HINT), sk, "SKIP");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 380, 700, SetupFx.SKIP_L, SetupFx.DONE_R, SetupFx.HINT), dn, "DONE");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 227, 700, SetupFx.SKIP_L, SetupFx.DONE_R, SetupFx.HINT), sk, "last column of SKIP");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 228, 700, SetupFx.SKIP_L, SetupFx.DONE_R, SetupFx.HINT), none, "gap");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 251, 700, SetupFx.SKIP_L, SetupFx.DONE_R, SetupFx.HINT), none, "gap");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 252, 700, SetupFx.SKIP_L, SetupFx.DONE_R, SetupFx.HINT), dn, "first column of DONE");
    Test.assertEqualMessage(SetupLogic.tapAction(true, sn, 456, 700, SetupFx.SKIP_L, SetupFx.DONE_R, SetupFx.HINT), none, "right of DONE");
    // normal screen: only a tappable status line
    Test.assertEqualMessage(SetupLogic.tapAction(false, sa, 240, 180, SetupFx.SKIP, null, SetupFx.HINT), op, "add profile opens setup");
    Test.assertEqualMessage(SetupLogic.tapAction(false, sw, 240, 180, SetupFx.SKIP, null, SetupFx.HINT), op, "waiting opens setup");
    Test.assertEqualMessage(SetupLogic.tapAction(false, sa, 240, 400, SetupFx.SKIP, null, SetupFx.HINT), none, "elsewhere: Garmin's");
    Test.assertEqualMessage(SetupLogic.tapAction(false, sn, 240, 180, SetupFx.SKIP, null, SetupFx.HINT), none, "no status, no tap");
    Test.assertEqualMessage(SetupLogic.tapAction(false, sn, 240, 700, SetupFx.SKIP, null, SetupFx.HINT), none, "Skip area is dead when hidden");
    Test.assertEqualMessage(SetupLogic.tapAction(false, su, 240, 180, SetupFx.SKIP, null, SetupFx.HINT), none, "the upload status is text only");
    return true;
}

// The delegate declines taps that are not ours (Garmin's page controls keep working). The no-server test build
// never shows the setup screen, so any tap is declined.
(:test, :typecheck(false))
function testDelegateDeclinesForeignTaps(logger as Test.Logger) as Boolean {
    var d = new RouteInputDelegate(new RouteView());
    Test.assertMessage(!d.onTap(new WatchUi.ClickEvent(240, 400, WatchUi.CLICK_TYPE_TAP)), "mid-screen tap");
    Test.assertMessage(!d.onTap(new WatchUi.ClickEvent(240, 700, WatchUi.CLICK_TYPE_TAP)), "tap where the Skip button would be");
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
                  "len" => 46991, "p" => p, "e" => e, "t" => t});
    }
    var mem = System.getSystemStats().usedMemory - before;
    var b2 = System.getSystemStats().usedMemory;
    var q = QrCode.parse(SetupFx.QR_M);
    logger.debug("parsed QR (29 modules, " + (q != null) + "): " + (System.getSystemStats().usedMemory - b2) + " bytes of heap");
    var ok = true;
    try {
        Application.Storage.setValue("routes", list);
        Application.Storage.setValue("su", {"c" => "HX7K2P", "s" => "example.org", "q" => SetupFx.QR_M, "p" => 0});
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
