import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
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
    private var _fTab as Graphics.FontType = Graphics.FONT_XTINY;   // 32 (avg / max)
    private var _fTime2 as Graphics.FontType = Graphics.FONT_XTINY; // 60, 52: riding time from 10 h on
    private var _fTime3 as Graphics.FontType = Graphics.FONT_XTINY;
    private var _fUnit as Graphics.FontType = Graphics.FONT_XTINY;  // 44
    private var _cur as Dictionary or Null = null;      // matched stored route (candidate), null = none
    private var _matchKey as String or Null = null;      // identity of the loaded match (name + length), null = none
    private var _how as String = "";                     // how it was matched (GEO, LEN, PROV-GEO, PROV-NAME, NAME)
    private var _prov as Boolean = false;                // provisional: rider not on the course yet
    private var _joined as Boolean = false;               // real progress on the matched route seen (see startSample)
    private var _ignoring as Boolean = false;            // inside a run of ignored distance-to-destination samples
    private var _failN as Number = 0;                    // consecutive failed re-validations while on the course
    private var _dirty as Boolean = true;                // new data arrived: match again at once
    private var _lastTry as Number = -100000;            // System.getTimer() of the last matching run
    private var _idleSince as Number or Null = null;     // timer since when there is no course at all
    private var _onSince as Number or Null = null;       // timer since when the rider is continuously on the course
    private var _active as Boolean = false;              // a course is active on the Edge
    private var _onLong as Boolean = false;              // on the course for NOPROFILE_MS and still nothing matched
    private var _anyTrack as Boolean = false;            // some stored route has a track
    private var _trkCache as Dictionary = {};            // track text -> decoded track
    private var _stLog as String = "";                   // last logged state
    (:nodemo) private var _lastStep as Number = -1;       // last logged checklist step (-1 = no checklist)
    private var _su as SetupModel;                      // setup / pairing flow (screen, skip, hint)
    private var _fCode as Graphics.FontType = Graphics.FONT_XTINY;   // 84: pairing code (loaded only while setup shows)
    private var _fBtn as Graphics.FontType = Graphics.FONT_XTINY;    // 40: Skip / Done
    private var _setupFonts as Boolean = false;
    private var _ticks as Number = 0;
    private var _lay as RouteLayout = new RouteLayout(true, true);   // which optional blocks show (settings) and where
    (:nodemo) private var _lastSetupState as Number = -1;
    private const MATCH_EVERY_MS = 5000;
    private const IDLE_DROP_MS = 10000;
    private const NOPROFILE_MS = 30000;
    private const LABEL_GAP = 6;   // least distance between the avg / max words and the widest number ("00.0")

    function initialize() {
        EpField.initialize();
        _su = new SetupModel(ServerConfig.URL.length() > 0);
        _su.load();
        demoSetup();
        settingsChanged();
    }

    // The two on/off settings "Riding time" and "Daylight" (default on; anything that is not a Boolean counts as on).
    // Called at start and by RouteApp.onSettingsChanged: the layout is recomputed, the profile gets its new height and the
    // next onUpdate draws the new screen.
    function settingsChanged() as Void {
        var riding = flag("showRiding");
        var daylight = flag("showDaylight");
        var d = demoHide();   // demo builds: forced by the scenario, "" in normal builds
        riding = riding && d.find("riding") == null;
        daylight = daylight && d.find("daylight") == null;
        _lay = new RouteLayout(riding, daylight);
        _m.shape.setHeight(_lay.profileH());
    }

    private function flag(key as String) as Boolean {
        var v = true;
        try {
            v = Application.Properties.getValue(key);
        } catch (e) {
            v = true;
        }
        return !(v instanceof Boolean) || v;
    }

    (:demo)
    private function demoHide() as String {
        var d = _demo;
        return (d != null) ? d.hide : "";
    }

    (:nodemo)
    private function demoHide() as String {
        return "";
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
        _su.failed = false;
        _su.nRoutes = 0;
        _su.courseSkip = false;
        _su.qrDoneAt = null;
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
            _su.doneAt = now - 60;     // Done a minute ago: inside the 1 h window
            _su.phone = s.equals("waiting");
            _su.sched = true;
            _su.nextAt = now + 130;
        } else if (s.equals("noprofile")) {
            _su.paired = true;         // paired, but nothing matches this course
            _su.apply(null, DemoSetup.REAL_SITE, null, true);
            _su.sched = true;
            _su.nextAt = now + 130;
        } else if (s.find("steps-") == 0) {
            demoSteps(s, now);
        } else if (s.equals("setup-paired")) {
            _su.sched = true;   // the rest is set below
        } else if (s.equals("skipped-paired")) {   // a paired rider skipped adding a route for this course
            _su.apply(null, DemoSetup.REAL_SITE, null, true);
            _su.courseSkip = true;
            _su.nRoutes = 1;
            _su.sched = true;
            _su.nextAt = now + 130;
        } else {
            _su.urlSet = false;   // the other scenarios show the screen as it is for a build without a server
        }
        if (s.equals("setup")) {
            _su.apply(DemoSetup.CODE, DemoSetup.REAL_SITE, DemoSetup.QR, false);
        } else if (s.equals("setup-paired")) {   // a paired rider tapped the checklist: the QR for the next upload
            _su.apply(DemoSetup.CODE, DemoSetup.REAL_SITE, DemoSetup.QR, true);   // first: apply() closes at unpaired -> paired
            _su.opened = true;
            _su.byTap = true;
            _su.sched = true;
            _su.nextAt = now + 272;
            _su.nRoutes = 1;
        }
    }

    // Demo "steps-*": one state of the checklist. The course is active; the Edge side (position, distances) is set per
    // frame by demoCourse().
    (:demo)
    private function demoSteps(s as String, now as Number) as Void {
        _su.phone = !s.equals("steps-phone");
        _su.sched = true;
        _su.nextAt = now + 130;
        if (s.equals("steps-code") || s.equals("steps-done")) {
            _su.apply(DemoSetup.CODE, DemoSetup.REAL_SITE, DemoSetup.QR, false);
            if (s.equals("steps-code")) {
                _su.seenAt = now - 100;
            } else {
                _su.doneAt = now - 60;
            }
        } else if (s.equals("steps-error")) {
            _su.failed = true;
            _su.netErr = true;
            _su.errCode = -1001;
        } else if (s.equals("steps-upload")) {
            _su.apply(null, DemoSetup.REAL_SITE, null, true);
        } else if (!s.equals("steps-phone")) {
            _su.apply(null, DemoSetup.REAL_SITE, null, true);   // gps / course / away / match: paired, routes received
            _su.nRoutes = (s.equals("steps-upload-new") || s.equals("steps-waiting-new")) ? 1 : 2;
            if (s.equals("steps-waiting-new")) {
                _su.qrDoneAt = now - 60;   // Done on the QR a minute ago: a GPX may be on its way
            }
        }
    }

    // Demo "steps-*": the Edge side of the course (no phone position in the demo, no course data in the simulator).
    (:demo)
    private function demoCourse() as Void {
        var s = demoScenario();
        if (s.find("steps-") != 0) {
            return;
        }
        var fix = !s.equals("steps-gps");
        _m.posLat = fix ? 41.98 : null;
        _m.posLon = fix ? 2.82 : null;
        _m.dtdRaw = s.equals("steps-match") ? 5000.0 : 0.0;
        _m.offDist = (s.equals("steps-away") || s.equals("steps-upload-new") || s.equals("steps-waiting-new")) ? 1800.0 : 0.0;
    }

    // Demo "noprofile": a course is active and no uploaded route matches it.
    (:demo)
    private function demoNoProfile() as Void {
        if (demoScenario().equals("noprofile")) {
            _cur = null;
            _m.loadRoute(null, null, null, null);
            _active = true;
            _onLong = true;
            _anyTrack = true;
        }
    }

    (:nodemo)
    private function demoNoProfile() as Void {}

    (:nodemo)
    private function demoCourse() as Void {}

    (:nodemo)
    private function demoSetup() as Void {}

    // Tap at (x, y) in screen pixels. true = handled (Skip, Done, or the profile area while it is tappable), false = not ours.
    function onTapAt(x as Number, y as Number) as Boolean {
        var now = Time.now().value();
        var lay = SetupLogic.buttons(_su.state());   // which buttons the setup screen has
        var v = noMatchView(now);
        var a = SetupLogic.tapAction(_su.show(), _su.urlSet && v >= 0 && Steps.tappable(v, _su.paired), x, y,
                                     SetupScreen.skipRect(lay), SetupScreen.doneRect(lay), _lay.profileRect());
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
        demoCourse();
        var now = System.getTimer();
        _su.tick(_m.timerMs > 0);
        _ticks++;
        syncFetch(false);      // once per second: the phone link decides when an event is registered
        liveSetup();
        var dtd = _m.dtdRaw;
        var seen = (dtd != null && dtd > 0);   // the model already zeroed a dtd far from the course (RideModel)
        _active = seen || _m.offDist != null;
        if (_active) {
            _idleSince = null;
        } else if (_idleSince == null) {
            _idleSince = now;
        } else if (now - (_idleSince as Number) >= IDLE_DROP_MS && (_cur != null || _m.hasCourse || _su.courseSkip)) {
            endCourse();   // no course any more (stopped / finished): "No route", no stale profile
        }
        var start = seen && startSample();   // rejected before matching: re-validation must not confirm it
        if (_active && (_dirty || now - _lastTry >= MATCH_EVERY_MS)) {
            _dirty = false;
            _lastTry = now;
            matchRoute(start ? null : dtd);
            start = start || (seen && startSample());   // a route was just matched
        }
        var onCourse = seen && !start;
        if (start) {
            _m.unjoin();
        }
        var ign = _m.dtdSeen != null && (_m.dtdSeen as Numeric) > 0 && !onCourse;
        if (ign && !_ignoring) {
            System.println(Fmt.hms() + " IGNORED dtd=" + _m.dtdSeen + " off=" + _m.offDist);
        }
        _ignoring = ign;
        if (!onCourse) {
            _onSince = null;
        } else if (_onSince == null) {
            _onSince = now;
        }
        var os = _onSince;
        _onLong = _cur == null && os != null && now - os >= NOPROFILE_MS;
        if (_cur != null) {
            _su.matched();   // a paired rider's QR screen never hides a matched profile
        }
        // place on the matched route: on the course = length - distance to go; off it = frozen at the last on-course
        // value; never on it yet = before the start
        var pos = 0;
        var pre = false;
        if (_cur != null) {
            var len = _m.profile.length();
            if (onCourse && dtd != null) {
                pos = len - dtd.toNumber();
                _joined = _joined || RouteMatch.joinedAt(pos);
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
        logStep();
        return r;
    }

    // The view of the profile area while no route is matched (Steps.VIEW_*); -1 = a route is matched.
    private function noMatchView(now as Number) as Number {
        return (_cur != null) ? -1 : _su.view(_active, _onLong, _anyTrack, now);
    }

    // What the checklist needs: the pairing model plus what the Edge reports about the course.
    private function stepCtx() as Steps.StepCtx {
        var c = new Steps.StepCtx();
        var dtd = _m.dtdRaw;
        var off = _m.offDist;
        c.phone = _su.phone;
        c.paired = _su.paired;
        c.code = _su.hasCode();
        c.ack = _su.ack();
        c.nRoutes = _su.nRoutes;
        c.failed = _su.failed && _su.phone;
        c.active = _active;
        c.hasPos = _m.posLat != null;
        c.ready = (dtd != null && dtd > 0) || (off != null && off > 0);
        c.away = off != null && off > RouteMatch.OFF_MIN;
        c.url = _su.urlSet;
        c.waiting = SetupLogic.uploadWaiting(_su.lastDone(), Time.now().value());
        return c;
    }

    // One log line per change of the current checklist step: "EU t=<epoch> step-<name> code=- phone=<0|1>".
    (:nodemo)
    private function logStep() as Void {
        var step = -1;
        var now = Time.now().value();
        if (noMatchView(now) == Steps.VIEW_STEPS) {
            step = Steps.currentFor(stepCtx());
        }
        if (step != _lastStep) {
            _lastStep = step;
            if (step >= 0) {
                System.println(FetchSchedule.line(now, "step-" + Steps.stepName(step), null, _su.phone));
            }
        }
    }

    (:demo)
    private function logStep() as Void {}

    // "EU t=<epoch> wind-cur|wind-hour|wind-none code=- phone=<0|1>" when the source of the wind data changes.
    (:nodemo)
    protected function logWind(src as String) as Void {
        System.println(FetchSchedule.line(Time.now().value(), src, null, _su.phone));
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
    // dtd: the distance to destination to match with (null / 0 = not on the course).
    private function matchRoute(dtd as Numeric or Null) as Void {
        var cands = candidates();
        var cur = _cur;
        var onCourse = (dtd != null && dtd > 0);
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

    // Is this sample Garmin's path to the start of a loop rather than progress on the matched route? Only until real
    // progress was seen (_joined); the decision is RouteMatch.startOfLoop. The track comes from the candidate cache.
    private function startSample() as Boolean {
        var cur = _cur;
        if (_joined || cur == null) {
            return false;
        }
        var len = cur["len"];
        if (!(len instanceof Number)) {
            return false;
        }
        return RouteMatch.startOfLoop(RouteMatch.trackOf(cur), len, _m.posLat, _m.posLon, _m.dtdRaw, _m.done);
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
        _m.loadRoute(p as String, (e instanceof String) ? e : null, pick["hi"] as Object or Null, pick["lo"] as Object or Null);
        if (!_m.profile.hasProfile()) {
            System.println(Fmt.hms() + " picked profile invalid, ignored");
            _m.loadRoute(null, null, null, null);
            return;
        }
        _cur = pick;
        _joined = false;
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
        _joined = false;
        _failN = 0;
        _m.loadRoute(null, null, null, null);
    }

    private function endCourse() as Void {
        dropMatch("course ended");
        _m.clearCourse();
        _su.courseEnded();
    }

    // Log the screen state only when it changes.
    private function logState() as Void {
        var st = (_cur != null) ? "PROFILE" : (_active ? (_onLong ? "NO-PROFILE" : "WAITING") : "NO-ROUTE");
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
                       "t" => t, "trk" => trk, "hi" => rt["hi"], "lo" => rt["lo"]});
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

    // Grey "Tap to add elevation" (tap opens the setup screen).
    private function drawAdd(dc as Dc, base as Number) as Void {
        Gfx.text(dc, 240, base, _fLbl, "Tap to add elevation", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // Paired, a course without a matching route: a tap shows the QR to upload it, and when the Edge looks again.
    private function drawUpload(dc as Dc, base as Number) as Void {
        Gfx.text(dc, 240, base, _fLbl, "Tap for QR", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
        if (_su.sched) {
            Gfx.text(dc, 240, base + 30, _fLbl, "Next check in " + FetchSchedule.countdown(_su.nextAt - Time.now().value()),
                     Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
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
        } else {
            drawNoMatch(dc);
        }
        drawToGo(dc);
        if (_lay.showRiding) {
            drawTime(dc, _lay.dy(RouteLayout.B_RIDING));
        }
        if (_lay.showDaylight) {
            drawStrip(dc, _lay.dy(RouteLayout.B_DAYLIGHT));
        }
    }

    // Top of the plain progress bar: the middle of the profile area.
    private function barY() as Number {
        return RouteLayout.PROFILE_TOP + _lay.profileH() / 2 - 5;
    }

    // Plain progress bar in the profile area (no profile of this course).
    private function drawBar(dc as Dc, pct as Float) as Void {
        var y = barY();
        dc.setColor(Gfx.PAST, Gfx.BG);
        dc.fillRoundedRectangle(24, y, 432, 10, 5);
        dc.setColor(Gfx.FG, Gfx.BG);
        var w = (432 * pct).toNumber();
        dc.fillRoundedRectangle(24, y, (w < 10) ? 10 : w, 10, 5);   // stays inside 24..456
    }

    // The profile area without a matched route: see Steps.view for which of these shows.
    private function drawNoMatch(dc as Dc) as Void {
        var v = noMatchView(Time.now().value());
        var mid = RouteLayout.PROFILE_TOP + _lay.profileH() / 2;   // 123 with the design height
        var noRoute = mid + 11;
        if (v == Steps.VIEW_STEPS) {
            var c = stepCtx();
            StepsScreen.draw(dc, c, Steps.currentFor(c), _fLbl, _su.sched,
                             _su.nextAt - Time.now().value(), mid - 123);
        } else if (v == Steps.VIEW_MATCHLINE) {
            Gfx.text(dc, 240, noRoute, _fLbl, Steps.matchText(stepCtx()), Gfx.DIM, Graphics.TEXT_JUSTIFY_CENTER);
        } else if (v == Steps.VIEW_NOPROFILE || v == Steps.VIEW_ADD_BAR) {
            var pct = (_m.routeFraction() * 100 + 0.5).toNumber().format("%d") + "% done";
            if (v == Steps.VIEW_NOPROFILE) {
                Gfx.text(dc, 240, mid - 23, _fLbl, "No elevation for this route", Gfx.DIM, Graphics.TEXT_JUSTIFY_CENTER);
            }
            drawBar(dc, _m.routeFraction());
            if (v == Steps.VIEW_ADD_BAR) {
                drawAdd(dc, mid + 67);
            } else if (_su.paired) {
                drawUpload(dc, mid + 67);
            }
            drawDone(dc, pct);
        } else {
            Gfx.text(dc, 240, noRoute, _fLbl, "No route", Gfx.DIM, Graphics.TEXT_JUSTIFY_CENTER);
            if (v == Steps.VIEW_ADD) {
                drawAdd(dc, mid + 57);
            }
        }
    }

    // ---- 1. elevation profile 480 x 210 at y=18: grade colours, ridden part grey, dashed position line + dot. The marker
    // sits on the line at x = fraction * 480 (no clamp, the screen edge may cut it) with y interpolated between the
    // samples; the grey part ends exactly there and the colour runs go on from the same point.
    private function drawProfile(dc as Dc, pct as Float) as Void {
        var sh = _m.shape;
        var y0 = RouteLayout.PROFILE_TOP;
        var h = sh.profileH;
        if (!sh.hasShape() || !_m.profileUsable()) {   // no shape of THIS course: plain progress bar
            drawBar(dc, pct);
            return;
        }
        var n = sh.count - 1;
        var mk = sh.pointAt(pct);
        var cut = pct * n;
        var k = cut.toNumber();                  // intervals 0..k-1 are fully ridden
        k = (k > n) ? n : k;
        var partial = k < n && mk[0] > sh.xs[k];   // the marker is inside interval k
        if (k > 0 || partial) {
            var pts = samples(sh, y0, 0, k);
            if (partial) {
                pts.add([mk[0], y0 + mk[1]] as Graphics.Point2D);
            }
            fillSpan(dc, y0 + h, pts, Gfx.PAST);
        }
        var i = k;
        var start = (partial ? [mk[0], y0 + mk[1]] : [sh.xs[k], y0 + sh.ys[k]]) as Graphics.Point2D;
        while (i < n) {
            var j = i;
            while (j < n && sh.cols[j] == sh.cols[i]) {
                j++;
            }
            var pts = [start] as Array<Graphics.Point2D>;
            pts.addAll(samples(sh, y0, i + 1, j));
            fillSpan(dc, y0 + h, pts, Gfx.GRADE[sh.cols[i]]);
            start = [sh.xs[j], y0 + sh.ys[j]] as Graphics.Point2D;
            i = j;
        }
        dc.setColor(Gfx.FG, Gfx.BG);
        for (var y = y0; y < y0 + h; y += 14) {
            dc.fillRectangle(mk[0] - 1, y, 3, (y + 8 > y0 + h) ? y0 + h - y : 8);
        }
        dc.fillCircle(mk[0], y0 + mk[1], 8);
    }

    // Profile points of samples a..b (inclusive) in screen coordinates.
    private function samples(sh as RouteShape, y0 as Number, a as Number, b as Number) as Array<Graphics.Point2D> {
        var pts = [] as Array<Graphics.Point2D>;
        for (var q = a; q <= b; q++) {
            pts.add([sh.xs[q], y0 + sh.ys[q]] as Graphics.Point2D);
        }
        return pts;
    }

    // The area under a polyline down to `bottom`, in polygons of at most 60 line points (fillPolygon limit 64).
    private function fillSpan(dc as Dc, bottom as Number, pts as Array<Graphics.Point2D>, color as Number) as Void {
        dc.setColor(color, Gfx.BG);
        var s = 0;
        var last = pts.size() - 1;
        while (s < last) {
            var e = (last - s > 60) ? s + 60 : last;
            var poly = [[pts[s][0], bottom] as Graphics.Point2D];
            for (var q = s; q <= e; q++) {
                poly.add(pts[q]);
            }
            poly.add([pts[e][0], bottom] as Graphics.Point2D);
            dc.fillPolygon(poly);
            s = e;
        }
    }

    // ---- 2. to go / to climb (centred columns) + ridden / climbed
    private function drawToGo(dc as Dc) as Void {
        var cl = 141;
        var cr = 357;
        var dy = _lay.dy(RouteLayout.B_TOGO);
        Gfx.iconLabel(dc, cl, 290 + dy, _fLbl, Gfx.ICON_FLAG, "TO GO", Gfx.DIST, Graphics.TEXT_JUSTIFY_CENTER);
        Gfx.iconLabel(dc, cr, 290 + dy, _fLbl, Gfx.ICON_MOUNTAIN, "TO CLIMB", Gfx.CLIMB, Graphics.TEXT_JUSTIFY_CENTER);
        var approx = _m.estimate();
        var c = approx ? Gfx.DIM : Gfx.FG;
        var uc = approx ? Gfx.DIM : Gfx.LABEL;
        var base = 410 + dy;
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
        Gfx.text(dc, cl, 446 + dy, _fSub, Fmt.km1(_m.done) + " km ridden", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
        Gfx.text(dc, cr, 446 + dy, _fSub, _m.ascentDone.toNumber().format("%d") + " m climbed", Gfx.SUBTLE,
                 Graphics.TEXT_JUSTIFY_CENTER);
    }

    // ---- 3. riding time, average speed, riding / total bar
    private function drawTime(dc as Dc, dy as Number) as Void {
        Gfx.text(dc, 24, 498 + dy, _fLbl, "RIDING TIME", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 456, 498 + dy, _fLbl, "NOW KM/H", Gfx.LABEL, Graphics.TEXT_JUSTIFY_RIGHT);
        var base = 564 + dy;
        var room = drawSpeed(dc, base) - 6 - 24;   // 6: "0:00:00" at full size must fit beside the avg / max words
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
        dc.fillRoundedRectangle(24, 577 + dy, 432, 10, 5);
        dc.setColor(Gfx.FG, Gfx.BG);
        var bw = (432 * f).toNumber();
        if (bw > 0) {
            dc.fillRoundedRectangle(24, 577 + dy, (bw < 10) ? 10 : bw, 10, 5);
        }
        Gfx.text(dc, 24, 613 + dy, _fSub, Fmt.ridingNote(_m.timerMs, total), Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function kmh(v as Float or Null) as String {
        return (v != null) ? (v * 3.6).format("%.1f") : "--";
    }

    // Current speed big and white; left of it a small grey table avg / max, as tall as the big digits. The table keeps its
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
        var xl = x - ((w > w0) ? w : w0) - LABEL_GAP;   // labels: one left-aligned column
        var lw = Gfx.textW(dc, "max", _fLbl);
        Gfx.text(dc, xl - lw, base - 29, _fLbl, "avg", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, xl - lw, base, _fLbl, "max", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, x, base - 29, _fTab, avg, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        Gfx.text(dc, x, base, _fTab, max, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        return xl - lw;
    }

    // Grey line under the profile: "49% done" left, "~1h 26m left" right, and with a matched route the highest and
    // lowest point ("▲400 ▼4 m") between them.
    private function drawDone(dc as Dc, txt as String) as Void {
        var left = _m.timeLeftText();
        var rs = 456;
        var dy = _lay.dy(RouteLayout.B_LINE);
        if (left != null) {
            Gfx.text(dc, 456, 257 + dy, _fSub, left, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
            rs -= Gfx.textW(dc, left, _fSub);
        }
        Gfx.text(dc, 24, 257 + dy, _fSub, txt, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        if (_cur != null) {
            drawMinMax(dc, 24 + Gfx.textW(dc, txt, _fSub), rs, dy);
        }
    }

    // Highest and lowest point as one block: drawn triangles, number, number + " m", on the baseline of the line. Centred
    // between the widest left and right texts (no jitter), dropped when it would come closer than 12 px to a neighbour.
    private function drawMinMax(dc as Dc, leftEnd as Number, rightStart as Number, dy as Number) as Void {
        var hi = _m.routeHi;
        var lo = _m.routeLo;
        if (hi == null || lo == null) {
            return;
        }
        var sHi = hi.format("%d");
        var sLo = lo.format("%d") + " m";
        var wHi = Gfx.textW(dc, sHi, _fSub);
        var w = MinMax.blockW(wHi, Gfx.textW(dc, sLo, _fSub));
        var x = MinMax.place(leftEnd, rightStart, 24 + Gfx.textW(dc, "100% done", _fSub),
                             456 - Gfx.textW(dc, "~00h 00m left", _fSub), w);
        if (x < 0) {
            return;
        }
        var t = MinMax.TRI;
        dc.setColor(Gfx.SUBTLE, Gfx.BG);
        dc.fillPolygon([[x + t / 2, 243 + dy], [x + t, 255 + dy], [x, 255 + dy]] as Array<Graphics.Point2D>);
        x += t + MinMax.GAP_TRI;
        Gfx.text(dc, x, 257 + dy, _fSub, sHi, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        x += wHi + MinMax.GAP_MID;
        dc.setColor(Gfx.SUBTLE, Gfx.BG);
        dc.fillPolygon([[x + t / 2, 256 + dy], [x + t, 244 + dy], [x, 244 + dy]] as Array<Graphics.Point2D>);
        Gfx.text(dc, x + t + MinMax.GAP_TRI, 257 + dy, _fSub, sLo, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // Whole day: 00:00 left, 24:00 right (night riding must show its real share).
    private function hx(t as Float) as Number {
        var c = (t < 0.0) ? 0.0 : ((t > 24.0) ? 24.0 : t);
        return 24 + (c * 432.0 / 24.0 + 0.5).toNumber();
    }

    // ---- 4. daylight strip 00:00-24:00, now marker, finish cursor, sunset / finish line
    private function drawStrip(dc as Dc, dy as Number) as Void {
        var by = 654 + dy;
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
        Gfx.text(dc, 24, 702 + dy, _fSub, sun.note(_m.nowHours), Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        if (_m.hasCourse) {   // no route -> no finish
            Gfx.text(dc, 456, 702 + dy, _fSub, Fmt.finishNote(eta), fc, Graphics.TEXT_JUSTIFY_RIGHT);
        }
    }
}
