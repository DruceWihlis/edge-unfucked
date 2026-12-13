import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.System;
import Toybox.WatchUi;

// Screen 1 "Edge Unfucked: Route": elevation profile, to go / to climb,
// riding time and average speed, daylight strip with finish ETA.
class RouteView extends EpField {
    private var _fBig as Graphics.FontType = Graphics.FONT_XTINY;   // Barlow Condensed Bold 108
    private var _fMid as Graphics.FontType = Graphics.FONT_XTINY;   // 84
    private var _fTime as Graphics.FontType = Graphics.FONT_XTINY;  // 72
    private var _fCap as Graphics.FontType = Graphics.FONT_XTINY;   // Barlow Bold 23, tight (AVG / MAX captions)
    private var _fTab as Graphics.FontType = Graphics.FONT_XTINY;   // 32 (avg / max)
    private var _fTime2 as Graphics.FontType = Graphics.FONT_XTINY; // 60, 52: riding time from 10 h on
    private var _fTime3 as Graphics.FontType = Graphics.FONT_XTINY;
    private var _fUnit as Graphics.FontType = Graphics.FONT_XTINY;  // 44
    private var _cur as Dictionary or Null = null;      // matched stored route (candidate), null = none
    private var _matchKey as String or Null = null;      // identity of the loaded match (name + length), null = none
    private var _how as String = "";                     // how it was matched (GEO, LEN, PROV-GEO, PROV-NAME, NAME)
    private var _prov as Boolean = false;                // provisional: rider not on the course yet
    private var _failN as Number = 0;                    // consecutive failed re-validations while on the course
    private var _dirty as Boolean = true;                // new data arrived: match again at once
    private var _lastTry as Number = -100000;            // System.getTimer() of the last matching run
    private var _idleSince as Number or Null = null;     // timer since when there is no course at all
    private var _onSince as Number or Null = null;       // timer since when the rider is continuously on the course
    private var _active as Boolean = false;              // a course is active on the Edge
    private var _noProf as Boolean = false;              // on the course long enough, tracks stored, nothing matches
    private var _anyTrack as Boolean = false;            // some stored route has a track
    private var _trkCache as Dictionary = {};            // track text -> decoded track
    private var _stLog as String = "";                   // last logged state
    private var _su as SetupModel;                      // setup / pairing flow (screen, skip, hint)
    private var _fCode as Graphics.FontType = Graphics.FONT_XTINY;   // 84: pairing code (loaded only while setup shows)
    private var _fBtn as Graphics.FontType = Graphics.FONT_XTINY;    // 40: SKIP
    private var _setupFonts as Boolean = false;
    private var _ticks as Number = 0;
    (:nodemo) private var _lastSetupState as Number = -1;
    private const MATCH_EVERY_MS = 5000;
    private const IDLE_DROP_MS = 10000;
    private const NOPROFILE_MS = 30000;

    function initialize() {
        EpField.initialize();
        _su = new SetupModel(ServerConfig.URL.length() > 0);
        _su.load();
        demoSetup();
    }

    // New data from the background (server routes, pairing info): match again at once.
    function refresh() as Void {
        _trkCache = {};
        _dirty = true;
        _su.load();
    }

    // Demo builds: the setup scenarios. Fake code and example.org; nothing is read from or written to Storage.
    (:demo)
    private function demoSetup() as Void {
        var s = demoScenario();
        var now = Time.now().value();
        _su.persist = false;
        _su.skipAt = null;
        _su.doneAt = null;
        _su.seenAt = null;
        _su.paired = false;
        _su.netErr = false;
        _su.code = null;
        _su.qr = null;
        _su.urlSet = true;
        _su.ready = true;
        _su.timerSeen = true;
        _su.opened = false;
        _su.byTap = false;
        _su.phone = true;
        _su.sched = false;
        if (s.equals("setup") || s.equals("setup-wait") || s.equals("setup-error") || s.equals("setup-phone")) {
            _su.opened = true;
            _su.byTap = true;
            _su.netErr = s.equals("setup-error");
            _su.errCode = s.equals("setup-error") ? -104 : null;
            _su.phone = !s.equals("setup-phone");
            _su.nextAt = now + 272;
        } else if (s.equals("skipped")) {
            _su.skipAt = 1;
        } else if (s.equals("waiting") || s.equals("waiting-phone")) {
            _su.doneAt = now - 60;     // DONE a minute ago: inside the 1 h window
            _su.phone = s.equals("waiting");
            _su.sched = true;
            _su.nextAt = now + 130;
        } else if (s.equals("noprofile")) {
            _su.paired = true;         // paired, but nothing matches this course
            _su.apply(null, DemoSetup.REAL_SITE, null, true);
            _su.sched = true;
            _su.nextAt = now + 130;
        } else {
            _su.urlSet = false;   // the other scenarios show the screen as it is for a build without a server
        }
        if (s.equals("setup")) {
            _su.apply(DemoSetup.CODE, DemoSetup.REAL_SITE, DemoSetup.QR, false);
        }
    }

    // Demo "noprofile": a course is active and no uploaded route matches it.
    (:demo)
    private function demoNoProfile() as Void {
        if (demoScenario().equals("noprofile")) {
            _cur = null;
            _m.loadRoute(null, null);
            _active = true;
            _noProf = true;
        }
    }

    (:nodemo)
    private function demoNoProfile() as Void {}

    (:nodemo)
    private function demoSetup() as Void {}

    // Tap at (x, y) in screen pixels. true = handled (SKIP, DONE, or the status line in the profile area), false = not ours.
    function onTapAt(x as Number, y as Number) as Boolean {
        var now = Time.now().value();
        var two = _su.state() == 2;   // a code is shown: SKIP and DONE side by side
        var a = SetupLogic.tapAction(_su.show(), _su.status(_active && _noProf, now), x, y,
                                     two ? SetupScreen.SKIP_L : SetupScreen.SKIP_FULL, two ? SetupScreen.DONE_R : null,
                                     SetupScreen.HINT_RECT);
        if (a == SetupLogic.TAP_NONE) {
            return false;
        }
        if (a == SetupLogic.TAP_SKIP) {
            _su.skip(now);
        } else if (a == SetupLogic.TAP_DONE) {
            _su.done(now);
        } else {
            _su.reopen(now);
        }
        syncFetch(a == SetupLogic.TAP_OPEN);
        WatchUi.requestUpdate();
        return true;
    }

    // Phone link and next allowed fetch for the setup screen; one log line per change of the screen state.
    (:nodemo)
    private function liveSetup() as Void {
        _su.phone = System.getDeviceSettings().phoneConnected;
        var app = Application.getApp() as RouteApp;
        _su.nextAt = app.nextTryAt();
        _su.sched = app.scheduled();
        var st = _su.state();
        if (st != _lastSetupState) {
            _lastSetupState = st;
            System.println(FetchSchedule.line(Time.now().value(), "screen" + st.format("%d"), _su.errCode, _su.phone));
        }
    }

    (:demo)
    private function liveSetup() as Void {}

    // After Skip: the window of 1 h keeps running (nothing to do now). After the hint: contact the server again.
    private function syncFetch(reopened as Boolean) as Void {
        var app = Application.getApp() as RouteApp;
        if (reopened) {
            app.scheduleFetch();
        } else {
            app.syncSchedule();
        }
    }

    function compute(info as Activity.Info) as Numeric or Duration or String or Null {
        var r = EpField.compute(info);
        readPosition(info);
        var now = System.getTimer();
        _su.tick(_m.timerMs > 0);
        _ticks++;
        syncFetch(false);      // once per second: the phone link decides when an event is registered
        liveSetup();
        var dtd = _m.dtdRaw;
        var onCourse = (dtd != null && dtd > 0);
        _active = onCourse || _m.offDist != null;
        if (_active) {
            _idleSince = null;
        } else if (_idleSince == null) {
            _idleSince = now;
        } else if (now - (_idleSince as Number) >= IDLE_DROP_MS && (_cur != null || _m.hasCourse)) {
            endCourse();   // no course any more (stopped / finished): "NO ROUTE", no stale profile
        }
        if (!onCourse) {
            _onSince = null;
        } else if (_onSince == null) {
            _onSince = now;
        }
        if (_active && (_dirty || now - _lastTry >= MATCH_EVERY_MS)) {
            _dirty = false;
            _lastTry = now;
            matchRoute(onCourse);
        }
        var os = _onSince;
        _noProf = _cur == null && os != null && now - os >= NOPROFILE_MS
            && (_anyTrack || !SetupLogic.expectsRoutes(_su.urlSet, _su.paired));
        // place on the matched route: on the course = length - distance to go; off it = frozen at the last on-course
        // value; never on it yet = before the start
        var pos = 0;
        var pre = false;
        if (_cur != null) {
            var len = _m.profile.length();
            if (onCourse && dtd != null) {
                pos = len - dtd.toNumber();
            } else if (_m.hasCourse) {
                pos = len - _m.lastDtd().toNumber();   // off the course after being on it: frozen at the last position
            } else {
                pre = true;
            }
            pos = (pos < 0) ? 0 : ((pos > len) ? len : pos);
        }
        _m.setRoutePos(pos, pre);
        demoNoProfile();
        logState();
        return r;
    }

    private function readPosition(info as Activity.Info) as Void {
        var loc = info.currentLocation;
        if (loc == null) {
            return;
        }
        var deg = loc.toDegrees();
        var la = deg[0].toFloat();
        var lo = deg[1].toFloat();
        if (!(la == 0.0 && lo == 0.0)) {   // (0, 0) = no fix
            _m.posLat = la;
            _m.posLon = lo;
        }
    }

    // One matching run (every MATCH_EVERY_MS while a course is active, at once on new data).
    private function matchRoute(onCourse as Boolean) as Void {
        var cands = candidates();
        var cur = _cur;
        var dtd = _m.dtdRaw;
        if (cur != null && onCourse && dtd != null && (_prov || _how.equals("GEO"))) {
            // re-validate the match against the rider's position (the rider may have switched courses); a length
            // match stays (the odometer drifts from the course length after detours)
            var fit = RouteMatch.check(cur, _m.posLat, _m.posLon, dtd, _m.offDist, _m.done);
            if (fit != null) {
                _failN = 0;
                if (_prov) {
                    _prov = false;
                    System.println(Fmt.hms() + " CONFIRMED d=" + fit[0].format("%d") + " a=" + fit[1].format("%d"));
                }
                return;
            }
            _failN++;
            if (_prov || _failN >= 3) {
                _failN = 0;
                var res = RouteMatch.find(cands, _m.posLat, _m.posLon, dtd, _m.offDist, _m.done, _m.destName);
                if (res != null) {
                    adopt(res);
                } else {
                    dropMatch("re-validation failed");
                }
            }
            return;
        }
        if (cur == null || _prov) {
            var res = RouteMatch.find(cands, _m.posLat, _m.posLon, dtd, _m.offDist, _m.done, _m.destName);
            if (res != null) {
                adopt(res);
            }
        }
    }

    // Load the matched route (sticky: the same route again changes nothing but the provisional flag).
    private function adopt(res as Dictionary) as Void {
        var pick = res["cand"] as Dictionary;
        var n = pick["name"];
        var nm = (n instanceof String) ? n : "?";
        var key = nm + ":" + (pick["len"] as Number).format("%d");
        var prov = res["prov"] as Boolean;
        var how = res["how"] as String;
        var k = _matchKey;
        if (k != null && k.equals(key) && _cur != null) {
            _prov = prov;
            _how = how;
            return;
        }
        var p = pick["p"];
        var e = pick["e"];
        _m.loadRoute(p as String, (e instanceof String) ? e : null);
        if (!_m.profile.hasProfile()) {
            System.println(Fmt.hms() + " picked profile invalid, ignored");
            _m.loadRoute(null, null);
            return;
        }
        _cur = pick;
        _matchKey = key;
        _how = how;
        _prov = prov;
        _failN = 0;
        System.println(Fmt.hms() + " MATCH " + how + " d=" + (res["d"] as Float).format("%d") + " a="
                       + (res["a"] as Float).format("%d") + " len=" + (pick["len"] as Number) + " dtd=" + _m.dtdRaw
                       + " off=" + _m.offDist);
    }

    private function dropMatch(why as String) as Void {
        if (_cur != null) {
            System.println(Fmt.hms() + " DROP (" + why + ")");
        }
        _cur = null;
        _matchKey = null;
        _how = "";
        _prov = false;
        _failN = 0;
        _m.loadRoute(null, null);
    }

    private function endCourse() as Void {
        dropMatch("course ended");
        _m.clearCourse();
    }

    // Log the screen state only when it changes.
    private function logState() as Void {
        var st = (_cur != null) ? "PROFILE" : (_active ? (_noProf ? "NO-PROFILE" : "LOADING") : "NO-ROUTE");
        if (!st.equals(_stLog)) {
            _stLog = st;
            System.println(Fmt.hms() + " STATE " + st + " along=" + _m.routePos + " pre=" + _m.preStart);
        }
    }

    // Candidates: stored server routes (`routes`, with the decoded track under "trk"), the
    // setting `routeProfile` and the baked resource. Every one is a candidate; the matcher decides (never a foreign profile).
    private function candidates() as Array<Dictionary> {
        var c = [] as Array<Dictionary>;
        var any = false;
        var routes = Application.Storage.getValue("routes");
        if (routes instanceof Array) {
            for (var i = 0; i < routes.size(); i++) {
                var rt = routes[i];
                if (!(rt instanceof Dictionary)) {
                    continue;
                }
                var t = rt["t"];
                var trk = null;
                if (t instanceof String) {
                    trk = _trkCache[t];
                    if (trk == null) {
                        trk = RouteTrack.decode(t);
                        if (trk != null) {
                            _trkCache[t] = trk;
                        }
                    }
                }
                if (trk != null) {
                    any = true;
                }
                c.add({"id" => rt["id"], "name" => rt["name"], "len" => rt["len"], "p" => rt["p"], "e" => rt["e"],
                       "t" => t, "trk" => trk});
            }
        }
        _anyTrack = any;
        addLocal(c);
        return c;
    }

    // Setting `routeProfile` (Store install) and the baked resource as last candidates.
    private function addLocal(c as Array<Dictionary>) as Void {
        try {
            var v = Application.Properties.getValue("routeProfile");
            if (v instanceof String && v.length() > 0) {
                c.add({"name" => "setting", "len" => RouteMatch.profileLen(v), "p" => v});
            }
        } catch (ex) {
        }
        var b = WatchUi.loadResource(Rez.Strings.RouteProfile) as String;
        c.add({"name" => "baked", "len" => RouteMatch.profileLen(b), "p" => b,
               "e" => WatchUi.loadResource(Rez.Strings.RouteElevation) as String});
    }

    protected function loadFonts() as Void {
        EpField.loadFonts();
        _fBig = WatchUi.loadResource(Rez.Fonts.n108) as Graphics.FontType;
        _fMid = WatchUi.loadResource(Rez.Fonts.n84) as Graphics.FontType;
        _fTime = WatchUi.loadResource(Rez.Fonts.n72) as Graphics.FontType;
        _fCap = WatchUi.loadResource(Rez.Fonts.c23) as Graphics.FontType;
        _fTab = WatchUi.loadResource(Rez.Fonts.n32) as Graphics.FontType;
        _fTime2 = WatchUi.loadResource(Rez.Fonts.t60) as Graphics.FontType;
        _fTime3 = WatchUi.loadResource(Rez.Fonts.t52) as Graphics.FontType;
        _fUnit = WatchUi.loadResource(Rez.Fonts.u44) as Graphics.FontType;
    }

    protected function fallbackLabel() as String {
        return "TO GO";
    }

    protected function fallbackValue() as String {
        var r = _m.remaining;
        return (r != null) ? Fmt.km1(r) : "--";
    }

    protected function overlayShown() as Boolean {
        return _su.show();
    }

    // Setup fonts (84 and 40 px, ~19 KB of the graphics pool) only while the setup screen is up.
    private function drawSetup(dc as Dc) as Void {
        if (!_setupFonts) {
            _fCode = WatchUi.loadResource(Rez.Fonts.q84) as Graphics.FontType;
            _fBtn = WatchUi.loadResource(Rez.Fonts.b40) as Graphics.FontType;
            _setupFonts = true;
        }
        _su.drawn(System.getTimer(), Time.now().value());
        SetupScreen.draw(dc, _su, _fLbl, _fSub, _fCode, _fBtn);
    }

    // The quiet status (at most two lines, grey) in the profile area: the way back to the setup screen, the wait for the
    // first route, or (already paired) where to upload this course. A matched profile never reaches this.
    private function drawHint(dc as Dc, base as Number) as Void {
        var now = Time.now().value();
        var h = _su.status(_active && _noProf, now);
        var secs = _su.nextAt - now;
        if (h == SetupLogic.STATUS_ADD) {
            Gfx.text(dc, 240, base, _fLbl, "TAP TO ADD PROFILE", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
        } else if (h == SetupLogic.STATUS_WAIT) {
            Gfx.text(dc, 240, base, _fLbl, "WAITING FOR YOUR ROUTE", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
            Gfx.text(dc, 240, base + 30, _fLbl, SetupLogic.waitSub(_su.phone, _su.sched, secs), Gfx.SUBTLE,
                     Graphics.TEXT_JUSTIFY_CENTER);
        } else if (h == SetupLogic.STATUS_UPLOAD) {
            var site = _su.site;
            var up = (site != null) ? "Upload it at " + site : "Upload it on the site";
            if (Gfx.textW(dc, up, _fLbl) > 432 && site != null) {
                up = "Upload at " + site;
            }
            Gfx.text(dc, 240, base, _fLbl, up, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
            if (_su.sched) {
                Gfx.text(dc, 240, base + 30, _fLbl, "Next check in " + FetchSchedule.countdown(secs), Gfx.SUBTLE,
                         Graphics.TEXT_JUSTIFY_CENTER);
            }
        }
    }

    protected function drawScreen(dc as Dc) as Void {
        if (_su.show()) {
            drawSetup(dc);
            return;
        }
        if (_setupFonts) {
            _fCode = Graphics.FONT_XTINY;   // drop the references: the pool entries are freed
            _fBtn = Graphics.FONT_XTINY;
            _setupFonts = false;
        }
        if (_cur != null) {
            var pct = _m.routeFraction();
            drawProfile(dc, pct);
            var txt = (pct * 100 + 0.5).toNumber().format("%d") + "% done";
            var off = _m.offDist;
            if (_m.preStart && off != null && off > 0) {   // matched, the rider is still on the way to the route
                txt = ((off >= 1000) ? Fmt.km1(off) + " km" : off.toNumber().format("%d") + " m") + " to route";
            }
            drawDone(dc, txt);
        } else if (_active && _noProf) {
            // on the course, tracks stored, no route matches: the course has no uploaded route
            Gfx.text(dc, 240, 100, _fLbl, "NO PROFILE FOR THIS ROUTE", Gfx.DIM, Graphics.TEXT_JUSTIFY_CENTER);
            drawBar(dc, _m.routeFraction());
            drawHint(dc, 190);
            drawDone(dc, (_m.routeFraction() * 100 + 0.5).toNumber().format("%d") + "% done");
        } else if (_active) {
            drawSpinner(dc);   // a profile may still come (Edge not ready, waiting for data, ambiguous)
        } else {
            Gfx.text(dc, 240, 18 + 105 + 11, _fLbl, "NO ROUTE", Gfx.DIM, Graphics.TEXT_JUSTIFY_CENTER);
            drawHint(dc, 180);
        }
        drawToGo(dc);
        drawTime(dc);
        drawStrip(dc);
    }

    // Plain progress bar in the profile area (no profile of this course).
    private function drawBar(dc as Dc, pct as Float) as Void {
        var y = 18 + _m.shape.PROFILE_H / 2 - 5;
        dc.setColor(Gfx.PAST, Gfx.BG);
        dc.fillRoundedRectangle(24, y, 432, 10, 5);
        dc.setColor(Gfx.FG, Gfx.BG);
        var w = (432 * pct).toNumber();
        dc.fillRoundedRectangle(24, y, (w < 10) ? 10 : w, 10, 5);   // stays inside 24..456
    }

    // "LOADING ROUTE" with a ring of 8 dots; the bright dot (and its fading tail) advances once per second (onUpdate ~1 Hz).
    private function drawSpinner(dc as Dc) as Void {
        var cx = 240;
        var cy = 105;
        var r = 26;
        var phase = (System.getTimer() / 1000) % 8;
        var tail = [Gfx.FG, 0xb0b0b0, 0x7a7a7a, 0x4f4f4f] as Array<Number>;
        for (var i = 0; i < 8; i++) {
            var a = i * Math.PI / 4.0 - Math.PI / 2.0;   // dot 0 at 12 o'clock, clockwise
            var back = (phase - i + 8) % 8;
            dc.setColor((back < 4) ? tail[back] : 0x333333, Gfx.BG);
            dc.fillCircle(cx + (r * Math.cos(a)).toNumber(), cy + (r * Math.sin(a)).toNumber(), 6);
        }
        Gfx.text(dc, cx, 172, _fLbl, "LOADING ROUTE", Gfx.LABEL, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // ---- 1. elevation profile 480x210 at y=18: grade colours, ridden part grey, dashed position line + dot
    private function drawProfile(dc as Dc, pct as Float) as Void {
        var sh = _m.shape;
        var y0 = 18;
        var h = sh.PROFILE_H;
        if (!sh.hasShape() || !_m.profileUsable()) {   // no shape of THIS course: plain progress bar
            drawBar(dc, pct);
            return;
        }
        var n = sh.count - 1;
        var cut = pct * n;
        var i = 0;
        while (i < n) {
            var past = (i + 1 <= cut);
            var j = i;
            while (j < n && ((j + 1 <= cut) == past) && (past || sh.cols[j] == sh.cols[i])) {
                j++;
            }
            fillRun(dc, sh, y0, h, i, j, past ? Gfx.PAST : Gfx.GRADE[sh.cols[i]]);
            i = j;
        }
        var px = (pct * sh.PROFILE_W).toNumber();
        px = (px < Gfx.SAFE_L + 8) ? Gfx.SAFE_L + 8 : ((px > Gfx.SAFE_R - 8) ? Gfx.SAFE_R - 8 : px);   // marker stays in the safe area
        var idx = (cut + 0.5).toNumber();
        dc.setColor(Gfx.FG, Gfx.BG);
        for (var y = y0; y < y0 + h; y += 14) {
            dc.fillRectangle(px - 1, y, 3, (y + 8 > y0 + h) ? y0 + h - y : 8);
        }
        dc.fillCircle(px, y0 + sh.ys[idx], 8);
    }

    // One colour run as polygons of at most 60 elevation points (fillPolygon limit 64).
    private function fillRun(dc as Dc, sh as RouteShape, y0 as Number, h as Number, a as Number, b as Number,
                             color as Number) as Void {
        dc.setColor(color, Gfx.BG);
        var s = a;
        while (s < b) {
            var e = (b - s > 60) ? s + 60 : b;
            var pts = [] as Array<Graphics.Point2D>;
            pts.add([sh.xs[s], y0 + h] as Graphics.Point2D);
            for (var k = s; k <= e; k++) {
                pts.add([sh.xs[k], y0 + sh.ys[k]] as Graphics.Point2D);
            }
            pts.add([sh.xs[e], y0 + h] as Graphics.Point2D);
            dc.fillPolygon(pts);
            s = e;
        }
    }

    // ---- 2. to go / to climb (centred columns) + ridden / climbed
    private function drawToGo(dc as Dc) as Void {
        var cl = 141;
        var cr = 357;
        Gfx.iconLabel(dc, cl, 290, _fLbl, Gfx.ICON_FLAG, "TO GO", Gfx.DIST, Graphics.TEXT_JUSTIFY_CENTER);
        Gfx.iconLabel(dc, cr, 290, _fLbl, Gfx.ICON_MOUNTAIN, "TO CLIMB", Gfx.CLIMB, Graphics.TEXT_JUSTIFY_CENTER);
        var approx = _m.estimate();
        var c = approx ? Gfx.DIM : Gfx.FG;
        var uc = approx ? Gfx.DIM : Gfx.LABEL;
        var base = 410;
        var rem = _m.remaining;
        var remS = "--";
        if (rem != null) {
            remS = approx ? ((rem / 1000.0 + 0.5).toNumber()).format("%d") : Fmt.km1(rem);
        }
        var asc = _m.ascentRemaining;
        var ascS = "--";
        if (asc != null) {
            ascS = approx ? (((asc + 5) / 10) * 10).format("%d") : asc.format("%d");
        }
        var fonts = [_fBig, _fMid, _fTime] as Array<Graphics.FontType>;
        var caps = [76, 59, 51] as Array<Number>;   // numeral cap heights of n108 / n84 / n72
        Gfx.valueFit(dc, cl, Gfx.SAFE_L, 232, base, fonts, caps, remS, _fUnit, rem != null ? "km" : null, _fUnit, c, uc,
                     approx && rem != null);
        Gfx.valueFit(dc, cr, 244, Gfx.SAFE_R, base, fonts, caps, ascS, _fUnit, asc != null ? "m" : null, _fUnit, c, uc,
                     approx && asc != null);
        Gfx.text(dc, cl, 446, _fSub, "Ridden " + Fmt.km1(_m.done) + " km", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
        Gfx.text(dc, cr, 446, _fSub, "Climbed " + _m.ascentDone.toNumber().format("%d") + " m", Gfx.SUBTLE,
                 Graphics.TEXT_JUSTIFY_CENTER);
    }

    // ---- 3. riding time, average speed, riding / total bar
    private function drawTime(dc as Dc) as Void {
        Gfx.text(dc, 24, 498, _fLbl, "RIDING TIME", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 456, 498, _fLbl, "NOW KM/H", Gfx.LABEL, Graphics.TEXT_JUSTIFY_RIGHT);
        var base = 564;
        var room = drawSpeed(dc, base) - 10 - 24;
        // "1:14:05" fits at full size; "12:34:56" (10 h+) steps down. Measured with zeros, so the size never flickers.
        var tm = Fmt.timer(_m.timerMs);
        var wide = (tm.length() > 7) ? "00:00:00" : ((tm.length() > 5) ? "0:00:00" : "00:00");
        var tf = _fTime;
        if (Gfx.textW(dc, wide, tf) > room) {
            tf = (Gfx.textW(dc, wide, _fTime2) > room) ? _fTime3 : _fTime2;
        }
        Gfx.text(dc, 24, base, tf, tm, Gfx.FG, Graphics.TEXT_JUSTIFY_LEFT);
        var total = _m.elapsedMs;
        var f = (total > 0) ? _m.timerMs / total.toFloat() : 0.0;
        f = (f > 1.0) ? 1.0 : f;
        dc.setColor(0x4a4a4a, Gfx.BG);
        dc.fillRoundedRectangle(24, 577, 432, 10, 5);
        dc.setColor(Gfx.FG, Gfx.BG);
        var bw = (432 * f).toNumber();
        if (bw > 0) {
            dc.fillRoundedRectangle(24, 577, (bw < 10) ? 10 : bw, 10, 5);
        }
        // "88% riding · stopped 10m · 1h 24m total", one secondary grey
        var stopped = Fmt.durTxt((total - _m.timerMs) / 3600000.0);
        var share = (total > 0) ? (f * 100 + 0.5).toNumber().format("%d") + "%" : "--%";
        Gfx.text(dc, 24, 613, _fSub, share + " riding · stopped " + stopped + " · " + Fmt.durTxt(total / 3600000.0) + " total",
                 Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function kmh(v as Float or Null) as String {
        return (v != null) ? (v * 3.6).format("%.1f") : "--";
    }

    // Current speed big and white; left of it a small grey table AVG / MAX, as tall as the big digits. The table keeps its
    // place (room for "00.0" is reserved), so it does not jump while the speed changes; only 100+ km/h pushes it left.
    // Returns the left edge of the table.
    private function drawSpeed(dc as Dc, base as Number) as Number {
        var now = kmh(_m.speed);
        Gfx.text(dc, 456, base, _fTime, now, Gfx.FG, Graphics.TEXT_JUSTIFY_RIGHT);
        var x = 456 - Gfx.textW(dc, (now.length() > 4) ? "000.0" : "00.0", _fTime) - 15;
        var mx = _m.maxSpeed;
        var avg = (_m.timerMs > 0) ? kmh(_m.avgSpeedMoving()) : "--";
        var max = (mx != null && mx > 0.0) ? kmh(mx) : "--";
        var wa = Gfx.textW(dc, avg, _fTab);
        var wm = Gfx.textW(dc, max, _fTab);
        var w0 = Gfx.textW(dc, "00.0", _fTab);
        var w = (wa > wm) ? wa : wm;
        var xl = x - ((w > w0) ? w : w0) - 5;   // labels: one left-aligned column
        var lw = Gfx.textW(dc, "MAX", _fCap);
        Gfx.text(dc, xl - lw, base - 29, _fCap, "AVG", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, xl - lw, base, _fCap, "MAX", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, x, base - 29, _fTab, avg, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        Gfx.text(dc, x, base, _fTab, max, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        return xl - lw;
    }

    // Grey line under the profile: "49% done" left, "~1h 26m left" right.
    private function drawDone(dc as Dc, txt as String) as Void {
        var left = _m.timeLeftText();
        if (left != null) {
            Gfx.text(dc, 456, 257, _fSub, left, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        }
        Gfx.text(dc, 24, 257, _fSub, txt, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // Whole day: 00:00 left, 24:00 right (night riding must show its real share).
    private function hx(t as Float) as Number {
        var c = (t < 0.0) ? 0.0 : ((t > 24.0) ? 24.0 : t);
        return 24 + (c * 432.0 / 24.0 + 0.5).toNumber();
    }

    // ---- 4. daylight strip 00:00-24:00, now marker, finish cursor, sunset / finish line
    private function drawStrip(dc as Dc) as Void {
        var by = 654;
        var bh = 16;
        var sun = _m.sun;
        var nowX = hx(_m.nowHours);
        if (sun.valid) {
            var t = [0.0, sun.dawn, sun.rise, sun.rise + 1.0, sun.set - 1.0, sun.set, sun.dusk, 24.0] as Array<Float>;
            var col = [Gfx.NIGHT, Gfx.TWILIGHT, Gfx.GOLDEN, Gfx.DAY, Gfx.GOLDEN, Gfx.TWILIGHT, Gfx.NIGHT] as Array<Number>;
            for (var i = 0; i < 7; i++) {
                var x1 = hx(t[i]);
                var x2 = hx(t[i + 1]);
                if (x2 <= x1) {
                    continue;
                }
                dc.setColor(col[i], Gfx.BG);
                dc.fillRectangle(x1, by, x2 - x1, bh);
            }
        } else {
            dc.setColor(0x222222, Gfx.BG);
            dc.fillRectangle(24, by, 432, bh);
        }
        dc.setColor(Gfx.FG, Gfx.BG);
        dc.fillRectangle(nowX - 2, by - 8, 4, bh + 16);

        var eta = _m.finishEta();
        var fc = Gfx.DIST;   // the finish is always blue, also after sunset / midnight
        if (eta != null) {
            var ex = hx(Fmt.dayHour(eta));   // after midnight: wraps to the left part
            dc.setColor(fc, Gfx.BG);   // plain cursor, same size as the white "now" one
            dc.fillRectangle(ex - 2, by - 8, 4, bh + 16);
        }
        var base = 702;
        var left = "";
        var lc = Gfx.SUBTLE;
        if (sun.valid) {
            var now = _m.nowHours;
            if (now < sun.rise || now > sun.dusk) {
                // night / dawn: next sunrise (after dusk it is tomorrow's, ~ the same time)
                var toRise = sun.rise - now + ((now > sun.dusk) ? 24.0 : 0.0);
                left = "Sunrise " + Fmt.hm(sun.rise) + " · in " + Fmt.durTxt(toRise);
            } else if (now < sun.set) {
                left = "Sunset " + Fmt.hm(sun.set) + " · " + Fmt.durTxt(sun.set - now) + " of sun";
            } else {
                left = "Last light " + Fmt.hm(sun.dusk);
            }
        }
        Gfx.text(dc, 24, base, _fSub, left, lc, Graphics.TEXT_JUSTIFY_LEFT);
        if (_m.hasCourse) {   // no route -> no finish
            Gfx.text(dc, 456, base, _fSub, "Finish ~" + ((eta != null) ? Fmt.hm(eta) : "--"), fc,
                     Graphics.TEXT_JUSTIFY_RIGHT);
        }
    }
}
