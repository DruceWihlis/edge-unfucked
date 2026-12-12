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
function testSetupShowsWhen(logger as Test.Logger) as Boolean {
    // (urlSet, paired, skipped, timerSeen, forced)
    Test.assertMessage(SetupLogic.showSetup(true, false, false, false, false), "fresh: shows");
    Test.assertMessage(!SetupLogic.showSetup(false, false, false, false, false), "no server: never");
    Test.assertMessage(!SetupLogic.showSetup(true, true, false, false, false), "paired: closed");
    Test.assertMessage(!SetupLogic.showSetup(true, false, true, false, false), "skipped: closed");
    Test.assertMessage(!SetupLogic.showSetup(true, false, false, true, false), "timer started: not shown");
    Test.assertMessage(SetupLogic.showSetup(true, false, false, true, true), "asked for with the hint: shows mid-ride");
    Test.assertMessage(!SetupLogic.showSetup(true, true, false, true, true), "paired beats forced");
    Test.assertMessage(!SetupLogic.showSetup(true, false, true, true, true), "skipped beats forced");
    // the model: nothing shows before the first compute() (timerSeen unknown)
    var m = new SetupModel(true);
    Test.assertMessage(!m.show(), "not ready: hidden");
    m.ready = true;
    Test.assertMessage(m.show(), "ready, public, unpaired: shown");
    m.timerSeen = true;
    Test.assertMessage(!m.show(), "timer started");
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
function testPairedClosesSetup(logger as Test.Logger) as Boolean {
    var m = new SetupModel(true);
    m.persist = false;
    m.ready = true;
    m.apply("HX7K2P", "example.org", SetupFx.QR_M, false);
    Test.assertMessage(m.show(), "shown with a code");
    m.apply(null, "example.org", null, true);
    Test.assertMessage(!m.show(), "paired closes it by itself");
    m.forced = true;
    Test.assertMessage(!m.show(), "also when forced");
    return true;
}

(:test)
function testSkipPersistence(logger as Test.Logger) as Boolean {
    SetupFx.clean();
    var m = new SetupModel(true);
    m.ready = true;
    m.load();
    Test.assertMessage(!m.skipped() && m.show(), "fresh start shows");
    m.skip(5000);
    Test.assertMessage(m.skipped() && !m.show(), "skip hides it");
    var again = new SetupModel(true);   // a restart
    again.ready = true;
    again.load();
    Test.assertMessage(again.skipped() && again.skipAt == 5000 && !again.show(), "skip survives a restart");
    again.reopen();
    Test.assertMessage(again.forced && !again.skipped() && again.show(), "the hint opens it again");
    var third = new SetupModel(true);
    third.load();
    Test.assertMessage(!third.skipped(), "reopen removed the stored skip");
    again.skip(6000);
    Test.assertMessage(!again.forced, "skip clears forced");
    // stored server reply is read back too
    Application.Storage.setValue("su", {"c" => "HX7K2P", "s" => "example.org", "q" => SetupFx.QR_L, "p" => 0});
    var s = new SetupModel(true);
    s.load();
    Test.assertMessage(s.state() == 2 && s.qr != null && s.site != null, "stored reply is shown after a restart");
    SetupFx.clean();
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
    m.reopen();
    Test.assertMessage(m.fetchAllowed(t + 90000), "hint tapped: contacting the server again");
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
    var op = SetupLogic.TAP_OPEN;
    var hn = SetupLogic.HINT_NONE;
    var ha = SetupLogic.HINT_ADD;
    // setup screen showing: only the Skip area
    Test.assertEqualMessage(SetupLogic.tapAction(true, hn, 240, 700, SetupFx.SKIP, SetupFx.HINT), sk, "button");
    Test.assertEqualMessage(SetupLogic.tapAction(true, hn, 24, 630, SetupFx.SKIP, SetupFx.HINT), sk, "top-left corner is inside");
    Test.assertEqualMessage(SetupLogic.tapAction(true, hn, 455, 759, SetupFx.SKIP, SetupFx.HINT), sk, "bottom-right is inside");
    Test.assertEqualMessage(SetupLogic.tapAction(true, hn, 456, 700, SetupFx.SKIP, SetupFx.HINT), none, "right of the area");
    Test.assertEqualMessage(SetupLogic.tapAction(true, hn, 23, 700, SetupFx.SKIP, SetupFx.HINT), none, "left of the area");
    Test.assertEqualMessage(SetupLogic.tapAction(true, hn, 240, 629, SetupFx.SKIP, SetupFx.HINT), none, "above the area");
    Test.assertEqualMessage(SetupLogic.tapAction(true, hn, 240, 760, SetupFx.SKIP, SetupFx.HINT), none, "below the area");
    Test.assertEqualMessage(SetupLogic.tapAction(true, hn, 240, 300, SetupFx.SKIP, SetupFx.HINT), none, "QR: not ours");
    Test.assertEqualMessage(SetupLogic.tapAction(true, ha, 240, 180, SetupFx.SKIP, SetupFx.HINT), none, "hint area is dead while setup shows");
    // normal screen: only the "tap to add profile" hint
    Test.assertEqualMessage(SetupLogic.tapAction(false, ha, 240, 180, SetupFx.SKIP, SetupFx.HINT), op, "hint opens setup");
    Test.assertEqualMessage(SetupLogic.tapAction(false, ha, 240, 400, SetupFx.SKIP, SetupFx.HINT), none, "elsewhere: Garmin's");
    Test.assertEqualMessage(SetupLogic.tapAction(false, hn, 240, 180, SetupFx.SKIP, SetupFx.HINT), none, "no hint, no tap");
    Test.assertEqualMessage(SetupLogic.tapAction(false, hn, 240, 700, SetupFx.SKIP, SetupFx.HINT), none, "Skip area is dead when hidden");
    Test.assertEqualMessage(SetupLogic.tapAction(false, SetupLogic.HINT_UPLOAD, 240, 180, SetupFx.SKIP, SetupFx.HINT), none,
                            "the upload hint is text only");
    return true;
}

(:test)
function testHintKinds(logger as Test.Logger) as Boolean {
    var none = SetupLogic.HINT_NONE;
    // (urlSet, paired, skipped, noProfile, showing)
    Test.assertEqualMessage(SetupLogic.hint(true, false, true, false, false), SetupLogic.HINT_ADD, "skipped: add profile");
    Test.assertEqualMessage(SetupLogic.hint(true, false, false, true, false), SetupLogic.HINT_ADD, "route without profile");
    Test.assertEqualMessage(SetupLogic.hint(true, false, false, false, false), none, "nothing to say yet");
    Test.assertEqualMessage(SetupLogic.hint(true, true, false, true, false), SetupLogic.HINT_UPLOAD, "paired, route without profile");
    Test.assertEqualMessage(SetupLogic.hint(true, true, true, false, false), none, "paired, all fine");
    Test.assertEqualMessage(SetupLogic.hint(false, false, true, true, false), none, "no server: never");
    Test.assertEqualMessage(SetupLogic.hint(true, false, true, true, true), none, "not while the setup screen shows");
    Test.assertMessage(SetupLogic.expectsRoutes(true, true), "routes expected");
    Test.assertMessage(!SetupLogic.expectsRoutes(true, false) && !SetupLogic.expectsRoutes(false, true), "none expected");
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
