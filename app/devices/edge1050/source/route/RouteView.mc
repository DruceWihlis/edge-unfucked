import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.System;
import Toybox.WatchUi;

// Screen 1 "Edge Unfucked: Route": elevation profile with the surface band, to go / to climb, the surface of the
// next 20 km. Everything that needs no server (riding time, daylight) lives on "Daylight".
class RouteView extends EpField {
    private var _fL19 as Graphics.FontType = Graphics.FONT_XTINY;  // Barlow Bold 19 (pagers)
    private var _fBig as Graphics.FontType = Graphics.FONT_XTINY;   // Barlow Condensed Bold 108
    private var _fMid as Graphics.FontType = Graphics.FONT_XTINY;   // 84
    private var _fTime as Graphics.FontType = Graphics.FONT_XTINY;  // 72
    private var _fUnit as Graphics.FontType = Graphics.FONT_XTINY;  // 44
    private var _cur as Dictionary or Null = null;      // matched stored route (candidate), null = none
    private var _surf as Surface or Null = null;         // surface of the matched route, null = none / invalid
    private var _surfPend as Boolean = false;            // the server says the surface of the matched route is still being computed
    private var _rc as RouteClimbs or Null = null;       // climbs of the matched route, null = none / unknown
    private var _lock as TapLock = new TapLock();         // ignores taps until the draw that shows the last tap
    private var _nav as ClimbNav = new ClimbNav();         // which screen shows: Route, one climb, the list
    private var _cv as ClimbsView or Null = null;          // drawing of the climbs screens (made when first needed)
    private var _matchKey as String or Null = null;      // identity of the loaded match (name + length), null = none
    private var _how as String = "";                     // how it was matched (GEO, LEN, PROV-GEO, PROV-NAME, NAME)
    private var _prov as Boolean = false;                // provisional: rider not on the course yet
    private var _joined as Boolean = false;               // real progress on the matched route seen (see startSample)
    private var _surfOpen as Boolean = false;            // the surface of the whole route is shown (SurfaceScreen)
    private var _spans as Array<Array<Number>> = [] as Array<Array<Number>>;   // rain ahead on the profile (Rain.ahead)
    private var _surfTop as Number = -1;                 // top of the SURFACE block as drawn last, -1 = not on the screen
    private var _lastPos as Number = -1;                 // last place on the route we believed the Edge, m (-1 = none yet)
    private var _lastDone as Numeric = 0;                // odometer there
    private var _keeping as Boolean = false;             // our own place is shown, not the Edge's (RouteMatch.keepPlace)
    private var _ignoring as Boolean = false;            // inside a run of ignored distance-to-destination samples
    private var _failN as Number = 0;                    // consecutive failed re-validations while on the course
    private var _dirty as Boolean = true;                // new data arrived: match again at once
    private var _lastTry as Number = -100000;            // System.getTimer() of the last matching run
    private var _idleSince as Number or Null = null;     // timer since when there is no course at all
    private var _onSince as Number or Null = null;       // timer since when the rider is continuously on the course
    private var _active as Boolean = false;              // a course is active on the Edge
    private var _edge as Boolean = false;                // latched: course active, position known, the Edge reported a distance
    private var _asked as Boolean = false;               // the server answered since _edge became true
    private var _upAt as Number or Null = null;          // timer ms the phone was last seen connected (null: never)
    private var _listPhone as Boolean = true;            // the phone as the checklist sees it (5 s grace, Steps.listPhone)
    private var _onLong as Boolean = false;              // on the course for NOPROFILE_MS and still nothing matched
    private var _anyTrack as Boolean = false;            // some stored route has a track
    private var _trkCache as Dictionary = {};            // track text -> decoded track
    private var _stLog as String = "";                   // last logged state
    (:nodemo) private var _lastStep as Number = -1;       // last logged checklist step (-1 = no checklist)
    private var _su as SetupModel;                      // setup / pairing flow (screen, skip, hint)
    private var _fCode as Graphics.FontType = Graphics.FONT_XTINY;   // 84: pairing code (loaded only while setup shows)
    private var _fBtn as Graphics.FontType = Graphics.FONT_XTINY;    // 40: Skip / Done
    private var _fTitle as Graphics.FontType = Graphics.FONT_XTINY;  // 32: the title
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
        var was = _su.at;
        _su.load();
        var got = _su.at;
        if (got != null && got != was) {
            _asked = true;   // a successful reply: what the server has for this rider is known now
        }
        reloadSurface();
    }

    // New server data while a route is matched: all of its server data (profile, elevation, track, surface, climbs, hi / lo)
    // comes from the newest candidate with the same name:len (a GPX uploaded again has a new id and, now, more data).
    private function reloadSurface() as Void {
        var k = _matchKey;
        if (_cur == null || k == null) {
            return;
        }
        resync(k);
    }

    private function resync(key as String) as Void {
        var old = _cur;
        var pick = RouteMatch.newestWithKey(candidates(), key);
        if (old == null || pick == null) {
            return;
        }
        if (!RouteMatch.sameProfileData(old, pick)) {
            var pos = _m.routePos;
            var pre = _m.preStart;
            var e = pick["e"];
            _m.loadRoute(pick["p"] as String, (e instanceof String) ? e : null, pick["hi"] as Object or Null, pick["lo"] as Object or Null);
            if (!_m.profile.hasProfile()) {   // the new copy is garbage: keep the old one
                var oe = old["e"];
                _m.loadRoute(old["p"] as String, (oe instanceof String) ? oe : null, old["hi"] as Object or Null, old["lo"] as Object or Null);
                _m.setRoutePos(pos, pre);
                return;
            }
            _m.setRoutePos(pos, pre);
        }
        _cur = pick;
        _surf = surfaceOf(pick);
        _rc = climbsOf(pick);
        _surfPend = FgPoll.surfaceWait(true, _surf != null, pick["sp"] as Object or Null);
    }

    // Surface data of a candidate route, validated against its length; null = none.
    private function surfaceOf(pick as Dictionary) as Surface or Null {
        var t = pick["s"];
        var len = pick["len"];
        return (t instanceof String && len instanceof Number) ? Surface.parse(t, len) : null;
    }

    // Climbs of a candidate route; null = none / garbage.
    private function climbsOf(pick as Dictionary) as RouteClimbs or Null {
        var t = pick["c"];
        return (t instanceof String) ? RouteClimbs.parse(t) : null;
    }

    // Demo builds: the climbs string of the baked route (null = none).
    (:demo)
    private function demoClimbs() as String or Null {
        var d = _demo;
        return (d != null) ? d.climbs() : null;
    }

    (:nodemo)
    private function demoClimbs() as String or Null {
        return null;
    }

    // Demo builds: a synthetic surface string for the baked route (null = scenario "surface-none").
    (:demo)
    private function demoSurface(len as Number) as String or Null {
        var d = _demo;
        return (d != null) ? d.surface(len) : null;
    }

    (:nodemo)
    private function demoSurface(len as Number) as String or Null {
        return null;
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
        if (_edge) {   // (found by compute() from these values; the server has answered in the two "new" states)
            _asked = s.equals("steps-upload-new") || s.equals("steps-waiting-new") || s.equals("steps-upload");
        }
        var ready = s.equals("steps-away") || s.equals("steps-upload-new") || s.equals("steps-waiting-new") || s.equals("steps-code")
                    || s.equals("steps-done") || s.equals("steps-error") || s.equals("steps-upload");   // the Edge reports a distance
        _m.offDist = s.equals("steps-away") ? 1800.0 : (ready ? 60.0 : 0.0);   // 60 m: away enough for the checklist, not yet Off route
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

    // Tap at (x, y) in screen pixels. true = handled (Skip, Done, the profile area while it is tappable, the climbs header / rows /
    // pager), false = not ours. While the tap lock holds (a tap changed something and the new state is not drawn yet) a tap
    // inside one of our zones is swallowed (true, nothing happens); anywhere else it stays false (rule 32).
    function onTapAt(x as Number, y as Number) as Boolean {
        var t = System.getTimer();
        var act = !_lock.blocked(t);
        var rain = rainZone(x, y);
        if (rain || _rainOpen) {   // while RAIN is open nothing under it can be tapped
            if (rain && act) {
                toggleRain();
                _surfOpen = false;   // never both
                _lock.arm(t);
                WatchUi.requestUpdate();
            }
            return rain;
        }
        if (surfaceTap(x, y, act) || (!_surfOpen && climbsTap(x, y, act))) {
            if (act) {
                _lock.arm(t);
                WatchUi.requestUpdate();
            }
            return true;
        }
        var now = Time.now().value();
        var lay = SetupLogic.buttons(_su.state());   // which buttons the setup screen has
        var v = noMatchView(now);
        var a = SetupLogic.tapAction(_su.show(), _su.urlSet && !_su.app && v >= 0 && Steps.tappable(v, _su.paired), x, y,
                                     SetupScreen.skipRect(lay), SetupScreen.doneRect(lay), RouteLayout.profileRect());
        if (a == SetupLogic.TAP_NONE) {
            return false;
        }
        if (!act) {
            return true;
        }
        if (a == SetupLogic.TAP_SKIP) {
            _su.skip(now);
        } else if (a == SetupLogic.TAP_DONE) {
            _su.done(now);
        } else {
            _su.reopen(now);
        }
        syncFetch(a == SetupLogic.TAP_OPEN);
        if (a == SetupLogic.TAP_OPEN) {
            (Application.getApp() as RouteApp).pollNow();   // ask the server at once: no old failure, no 5 min countdown
        }
        _lock.arm(t);
        WatchUi.requestUpdate();
        return true;
    }

    // The end of every draw: the first one after a tap closes the tap lock (EpField.onUpdate) and logs the tap-to-draw latency.
    protected function afterDraw() as Void {
        var ms = _lock.drawn(System.getTimer());
        if (ms >= 0) {
            System.println("TAP->DRAW " + ms.format("%d"));
        }
    }

    protected function closeOverlays() as Void {
        EpField.closeOverlays();
        _surfOpen = false;
    }

    // A climb screen that opens by itself closes RAIN, as it closes SURFACE (no tap can change the screen while RAIN is up).
    protected function rainKeeps() as Boolean {
        var was = _nav.mode();
        var mode = _nav.resolve(climbs(), _m.routePos, _m.preStart, _m.offRoute());
        return mode != ClimbNav.CLIMB || was == ClimbNav.CLIMB;
    }

    // The climbs of the matched route when there is at least one, else null (no tab bar, no climbs screens).
    private function climbs() as RouteClimbs or Null {
        var rc = _rc;
        return (_cur != null && rc != null && rc.count() > 0) ? rc : null;
    }

    // The SURFACE block of Route opens the surface of the whole route, BACK closes it. true = in one of the two zones.
    private function surfaceTap(x as Number, y as Number, act as Boolean) as Boolean {
        if (_su.show()) {
            return false;
        }
        if (_surfOpen ? !RouteLayout.surfBackHit(x, y) : (_surfTop < 0 || !RouteLayout.surfBlockHit(x, y, _surfTop))) {
            return false;
        }
        if (act) {
            _surfOpen = !_surfOpen;
        }
        return true;
    }

    // Taps of the climbs screens: the header (ClimbHeader), the rows and the pager of the list. true = in one of our zones; the
    // screen only changes when act (not locked).
    private function climbsTap(x as Number, y as Number, act as Boolean) as Boolean {
        var rc = climbs();
        if (rc == null || _su.show()) {
            return false;
        }
        var mode = _nav.mode();
        var t = ClimbHeader.tap(mode, x, y);
        if (t >= 0) {
            if (act) {
                _nav.go(t);
            }
            return true;
        }
        if (mode == ClimbNav.LIST) {
            var rows = ClimbNav.rows(_nav.first, rc.count());
            var pager = rc.count() > ClimbNav.ROWS;
            var tops = RouteLayout.listTops(rows, pager, _surf != null, _m.routeHi != null);
            var s = pager ? RouteLayout.pagerHit(x, y, tops[3]) : -1;
            var k = RouteLayout.rowAt(y, tops[2], rows);
            if (s >= 0) {
                if (act) {
                    _nav.page(s == 0 ? -1 : 1, rc.count());
                }
            } else if (k >= 0) {
                if (act) {
                    _nav.pick(_nav.first + k);
                }
            } else {
                return false;
            }
            return true;
        }
        return false;
    }

    // A command from Settings (Storage `cmd`, see RouteSettings): "reset" = the route data was deleted: drop the match and ask the server at once.
    (:nodemo)
    private function settingsCommand() as Void {
        var c = null;
        try {
            c = Application.Storage.getValue("cmd");
            if (c != null) {
                Application.Storage.deleteValue("cmd");
            }
        } catch (e) {
            c = null;
        }
        if (!(c instanceof String)) {
            return;
        }
        var app = Application.getApp() as RouteApp;
        if (c.equals("reset")) {
            dropMatch("reset");
            _edge = false;
            _asked = false;
            _trkCache = {};
            _su.reset();
            _dirty = true;
            app.kickFetch();
        }
        WatchUi.requestUpdate();
    }

    (:demo)
    private function settingsCommand() as Void {}

    // Phone link and next allowed fetch for the setup screen; one log line per change of the screen state.
    (:nodemo)
    private function liveSetup() as Void {
        _su.phone = System.getDeviceSettings().phoneConnected;
        var app = Application.getApp() as RouteApp;
        _su.nextAt = app.nextTryAt();
        _su.sched = app.scheduled();
        var poll = app.pollState();
        if (poll != FgPoll.POLL_NONE) {   // the foreground poll asks the server itself: its schedule is the real one
            _su.sched = true;
            _su.nextAt = Time.now().value() + app.pollNextIn();
        }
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
        settingsCommand();
        _ticks++;
        syncFetch(false);      // once per second: the phone link decides when an event is registered
        liveSetup();
        if (_su.phone) {
            _upAt = now;
        }
        _listPhone = Steps.listPhone(_su.phone, _upAt, now);
        var dtd = _m.dtdRaw;
        var seen = (dtd != null && dtd > 0);   // the model already zeroed a dtd far from the course (RideModel)
        _active = seen || _m.offDist != null;
        if (_active) {
            _idleSince = null;
        } else if (_idleSince == null) {
            _idleSince = now;
        } else if (now - (_idleSince as Number) >= IDLE_DROP_MS) {
            _edge = false;   // no course any more: the checklist starts again with the next one
            _asked = false;
            if (_cur != null || _m.hasCourse || _su.courseSkip) {
                endCourse();   // stopped / finished: "No route", no stale profile
            }
        }
        var gps = _m.posLat;
        var off = _m.offDist;
        if (!_edge && _active && gps != null && ((dtd != null && dtd > 0) || (off != null && off > 0))) {
            _edge = true;    // the Edge is ready: match in this very second, then ask the server
            _dirty = true;
            _asked = false;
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
        if (_cur != null && onCourse && dtd != null) {
            dtd = checkJump(dtd);
        }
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
        pollFg();
        logState();
        logStep();
        return r;
    }

    // The distance to go to use for this sample: the Edge's, or ours when the Edge jumped to the other pass of a road that the
    // route uses twice (RouteMatch.keepPlace).
    private function checkJump(dtd as Numeric) as Numeric {
        var cur = _cur as Dictionary;
        var len = _m.profile.length();
        var garmin = len - dtd;
        var own = RouteMatch.keepPlace(RouteMatch.trackOf(cur), len, _m.posLat, _m.posLon, garmin, _lastPos,
                                       _m.done - _lastDone, _m.done);
        if ((own != null) != _keeping) {
            _keeping = own != null;
            System.println(Fmt.hms() + (_keeping ? " JUMP ignored dtd=" : " JUMP over dtd=") + dtd);
        }
        if (own == null) {
            _lastPos = (garmin < 0) ? 0 : garmin.toNumber();
            _lastDone = _m.done;
            return dtd;
        }
        var left = (len - own < 1) ? 1 : len - own;   // 0 would mean "not on the course"
        _m.correctDtd(left);
        return left;
    }

    // Ask the server from the foreground while something is awaited from it (rules: FgPoll.wanted; the reply is handled
    // like a background one in RouteApp).
    (:nodemo)
    private function pollFg() as Void {
        var off = _m.offDist;
        var away = _edge && _cur == null && ((off != null && off > RouteMatch.OFF_MIN) || (_su.phone && !_asked));
        var now = Time.now().value();
        var allowed = _su.fetchAllowed(now);
        var want = FgPoll.wanted(_su.urlSet, allowed, _su.paired, _cur != null, _su.nRoutes,
                                 SetupLogic.uploadWaiting(_su.lastDone(), now), away, _su.courseSkip,
                                 _cur != null && _surfPend, _su.show() && !_su.hasCode());
        (Application.getApp() as RouteApp).pollTick(want, FgPoll.appOnly(_su.urlSet, allowed, _cur != null, _active, _su.phone, _su.courseSkip));
    }

    (:demo)
    private function pollFg() as Void {
        if (_surfPend) {   // (no polling in demo builds; reads the flag so it is not "unused" there)
            return;
        }
    }

    // The view of the profile area while no route is matched (Steps.VIEW_*); -1 = a route is matched.
    private function noMatchView(now as Number) as Number {
        return (_cur != null) ? -1 : _su.view(_active || _edge, _onLong, _anyTrack, now);
    }

    // What the checklist needs: the pairing model plus what the Edge reports about the course.
    private function stepCtx() as Steps.StepCtx {
        var c = new Steps.StepCtx();
        c.phone = _listPhone;
        c.paired = _su.paired;
        c.app = _su.app;
        c.code = _su.hasCode();
        c.failed = _su.failed && _su.phone;
        c.active = _active;
        c.hasPos = _m.posLat != null;
        c.edge = _edge;
        c.asked = _asked && !_dirty;   // new routes must have been matched before we say something is missing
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
        var key = RouteMatch.keyOf(pick);
        var prov = res["prov"] as Boolean;
        var how = res["how"] as String;
        var k = _matchKey;
        if (k != null && k.equals(key) && _cur != null) {
            _prov = prov;
            _how = how;
            resync(key);   // (the pick may be an older copy: the newest one with this key wins)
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
        _surf = surfaceOf(pick);
        _rc = climbsOf(pick);
        _surfPend = FgPoll.surfaceWait(true, _surf != null, pick["sp"] as Object or Null);
        _joined = false;
        _lastPos = -1;
        _keeping = false;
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
        _asked = false;
        _cur = null;
        _surf = null;
        _rc = null;
        _surfPend = false;
        _matchKey = null;
        _how = "";
        _prov = false;
        _joined = false;
        _lastPos = -1;
        _keeping = false;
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
                       "t" => t, "trk" => trk, "hi" => rt["hi"], "lo" => rt["lo"], "s" => rt["s"], "sp" => rt["sp"], "c" => rt["c"]});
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
        var bl = RouteMatch.profileLen(b);
        c.add({"name" => "baked", "len" => bl, "p" => b, "s" => demoSurface(bl), "c" => demoClimbs(),
               "e" => WatchUi.loadResource(Rez.Strings.RouteElevation) as String});
    }

    protected function loadFonts() as Void {
        EpField.loadFonts();
        _fL19 = WatchUi.loadResource(Rez.Fonts.l19) as Graphics.FontType;
        _fBig = WatchUi.loadResource(Rez.Fonts.n108) as Graphics.FontType;
        _fMid = WatchUi.loadResource(Rez.Fonts.n84) as Graphics.FontType;
        _fTime = WatchUi.loadResource(Rez.Fonts.n72) as Graphics.FontType;
        _fUnit = WatchUi.loadResource(Rez.Fonts.u44) as Graphics.FontType;
    }

    // OFF ROUTE is in the tab bar (ClimbHeader); a route without climbs has none: the badge stands where the first tab would be.
    protected function drawOff(dc as Dc) as Void {
        if (climbs() == null && !_surfOpen) {
            Gfx.offBadge(dc, _fLbl, RouteLayout.PILL_X + RouteLayout.TAB_INSET, RouteLayout.HDR_TOP + RouteLayout.PILL_TEXT);
        }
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
            _fTitle = WatchUi.loadResource(Rez.Fonts.b32) as Graphics.FontType;
            _setupFonts = true;
        }
        _su.drawn(System.getTimer(), Time.now().value());
        SetupScreen.draw(dc, _su, _fLbl, _fTitle, _fCode, _fBtn);
    }

    protected function drawScreen(dc as Dc) as Void {
        _surfTop = -1;
        _spans = [] as Array<Array<Number>>;
        if (_su.show()) {
            _surfOpen = false;
            drawSetup(dc);
            return;
        }
        if (_setupFonts) {
            _fCode = Graphics.FONT_XTINY;   // drop the references: the pool entries are freed
            _fBtn = Graphics.FONT_XTINY;
            _fTitle = Graphics.FONT_XTINY;
            _setupFonts = false;
        }
        var rc = climbs();
        demoNav(true);
        var mode = _nav.resolve(rc, _m.routePos, _m.preStart, _m.offRoute());
        demoNav(false);
        if (rc != null && mode != ClimbNav.ROUTE) {
            _surfOpen = false;   // a climb has started: it comes first
            drawClimbs(dc, rc, mode);
            return;
        }
        if (_cv != null) {   // back on the route: the climbs drawing is freed (the button font stays while the route has climbs)
            _cv = null;
        }
        var surf = (_cur != null) ? _surf : null;   // surface band + NEXT 20 KM only with a matched route and its data
        demoSurfOpen();
        _surfOpen = _surfOpen && surf != null;
        if (_surfOpen && surf != null) {
            SurfaceScreen.draw(dc, surf, (_cur != null) ? _m.routePos : 0, _fLbl, _fSub, _fClock);
            return;
        }
        var tt = togoTexts();
        var tk = togoK(dc, tt);
        var togoH = RouteLayout.TOGO_H - (CAPS[0] - CAPS[tk]);
        var vNo = noMatchView(Time.now().value());
        var tops = RouteLayout.tops(surf != null, togoH);   // every state without a profile keeps the blocks where they are
        var base = RouteLayout.lineBase(surf != null);
        if (surf != null) {
            drawBand(dc, surf, 0, surf.total(), 0, 480);   // before the profile: the position line runs on through the band
        }
        if (_cur != null) {
            var pct = _m.routeFraction();
            var len = _m.profile.length();
            _spans = Rain.ahead(_m.rain, pct * len, len, _m.avgSpeedAll(), _m.nowHours, 480);
            drawProfile(dc, pct, surf != null);
            var txt = (pct * 100 + 0.5).toNumber().format("%d") + "% done";
            var off = _m.offDist;
            if (_m.preStart && off != null && off > 0) {   // matched, the rider is still on the way to the route
                txt = ((off >= 1000) ? Fmt.km1(off) + " km" : off.toNumber().format("%d") + " m") + " to route";
            }
            drawDone(dc, txt, base);
        } else {
            drawNoMatch(dc, vNo);
        }
        drawToGo(dc, tops[1], tt, tk);
        if (surf != null) {
            drawNext(dc, surf, tops[2]);
            _surfTop = tops[2];
        }
        if (rc != null) {
            ClimbHeader.draw(dc, _fLbl, ClimbNav.ROUTE, rc, _nav, _m.offRoute());   // the tab bar that opens the climbs
        }
    }

    // The climbs screens: the header (tab bar), then one climb or the list.
    private function drawClimbs(dc as Dc, rc as RouteClimbs, mode as Number) as Void {
        var cv = _cv;
        if (cv == null) {
            cv = new ClimbsView(_fLbl, _fSub, _fClock, _fBig, _fMid, _fTime, _fUnit, _fRange);
            _cv = cv;
        }
        cv.tab = _fL19;
        ClimbHeader.draw(dc, _fLbl, mode, rc, _nav, _m.offRoute());
        // the surface band as on Route, under the same graphic: of the climb, or of the whole route (before the graphic: the rider's
        // line runs on through it). Called from here, not from ClimbsView: short call chains (docs/findings.md)
        var surf = _surf;
        if (mode == ClimbNav.CLIMB) {
            if (surf != null) {
                drawBand(dc, surf, rc.start(_nav.index), rc.len(_nav.index), 24, 432);
                drawBandNames(dc, surf, rc.start(_nav.index), rc.len(_nav.index), 24, 432);
            }
            cv.drawClimb(dc, rc, _nav.index, _m.routePos, togoK(dc, togoTexts()), surf != null,
                         _nav.isLive(rc, _nav.index), _nav.isDone(rc, _nav.index));   // numbers as big as TO GO / TO CLIMB
            cv.drawGrade(dc, rc, _nav.index, _m.routePos, surf != null);
            var i = _nav.index;
            if (surf != null && _nav.isLive(rc, i)) {
                climbSurface(dc, surf, rc.start(i), rc.start(i) + rc.len(i), cv.surfaceTop());
            }
        } else {
            if (surf != null) {
                drawBand(dc, surf, 0, surf.total(), 0, 480);
                drawBandNames(dc, surf, 0, surf.total(), 0, 480);
            }
            var hi = _m.routeHi;
            var lo = _m.routeLo;
            cv.drawList(dc, rc, _m.routePos, _m.profile.length(), _nav.first, surf != null, hi != null);
            if (hi != null && lo != null) {
                drawMinMax(dc, hi, lo, cv.lineBase(), 432);
            }
        }
    }

    // SURFACE under GRADE: the same 2 km of the climb (start .. end, m on the route), ending where GRADE ends. top = label top.
    // Its own function: the frame of drawClimbs must stay small (docs/findings.md, call depth).
    private function climbSurface(dc as Dc, surf as Surface, start as Number, end as Number, top as Number) as Void {
        var q = (_m.routePos < start) ? start : _m.routePos;
        var left = end - q;
        if (left <= 0) {
            return;
        }
        var win = (left < 2000) ? left : 2000;
        Gfx.text(dc, 24, top + 16, _fLbl, "SURFACE", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        surfaceStrip(dc, surf, q, 2000, win, left > 2000, top + RouteLayout.PAIR_STRIP_Y, left);
    }

    // Demo builds: "climbs-list" / "climbs-list2" (second page) open the list by hand, "climbs-next" the CLIMB tab between climbs,
    // "climbs-later" the climb 8 picked in the list,
    // "climbs-done" the climb 3, already done. before = before resolving.
    (:demo)
    private function demoNav(before as Boolean) as Void {
        var s = demoScenario();
        if (s.equals("minmax-big") && before) {
            _nav.go(ClimbNav.LIST);
        }
        if (s.find("climbs-") != 0) {
            return;
        }
        if (before) {
            if (s.find("climbs-list") == 0 || s.equals("climbs-off")) {
                _nav.go(ClimbNav.LIST);
            } else if (s.equals("climbs-next")) {
                _nav.go(ClimbNav.CLIMB);
            } else if (s.equals("climbs-later")) {
                _nav.pick(7);
            } else if (s.equals("climbs-done")) {
                _nav.pick(2);
            }
        } else if (s.equals("climbs-list2")) {
            _nav.first = 6;
        }
    }

    (:nodemo)
    private function demoNav(before as Boolean) as Void {}

    // Demo builds: "surface-list" / "surface-list-asphalt" start with the surface screen open (BACK works).
    (:demo)
    private function demoSurfOpen() as Void {
        if (!_demoSurf && demoScenario().find("surface-list") == 0) {
            _demoSurf = true;
            _surfOpen = true;
        }
    }

    (:demo) private var _demoSurf as Boolean = false;

    (:nodemo)
    private function demoSurfOpen() as Void {}

    // Top of the plain progress bar: the middle of the profile area.
    private function barY() as Number {
        return RouteLayout.PROFILE_TOP + RouteLayout.PROFILE_H / 2 - 5;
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

    // The profile area without a matched route (see Steps.view): the checklist, or one grey tap line.
    private function drawNoMatch(dc as Dc, v as Number) as Void {
        var mid = RouteLayout.PROFILE_TOP + RouteLayout.PROFILE_H / 2;
        if (v == Steps.VIEW_STEPS) {
            var c = stepCtx();
            StepsScreen.draw(dc, c, Steps.currentFor(c), _fLbl, mid - 123);
            return;
        }
        if (v == Steps.VIEW_ADD) {   // the one thing shown: a grey tap line, the same words wherever a tap opens the QR
            Gfx.text(dc, 240, mid + 11, _fLbl, Steps.addLine(_su.app), Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    // ---- 1. elevation profile 480 x 242 at y=90 (RouteLayout, the box all three screens share): grade colours, ridden part grey, dashed position line (no dot). The marker
    // sits on the line at x = fraction * 480 (no clamp, the screen edge may cut it) with y interpolated between the
    // samples; the grey part ends exactly there and the colour runs go on from the same point.
    // With the surface band the dashed line goes on down through it (one line: where you are on the surface too).
    private function drawProfile(dc as Dc, pct as Float, band as Boolean) as Void {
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
        hatchRain(dc, y0, h);
        // One dashed line (8 on, 6 off) from the top of the profile down; with the surface band it runs on through the band and
        // ends 3 px below it. The rhythm is counted from the bottom, so the last dash always ends exactly there.
        dc.setColor(Gfx.FG, Gfx.BG);
        var end = band ? RouteLayout.bandTop() + RouteLayout.BAND_H + 3 : y0 + h;
        for (var y = end - 8; y > y0 - 8; y -= 14) {
            var top = (y < y0) ? y0 : y;
            if (y + 8 - top >= 3) {   // no 1-2 px crumbs at the top
                dc.fillRectangle(mk[0] - 1, top, 3, y + 8 - top);
            }
        }
    }

    // Rain ahead: diagonals rising to the right over the whole box, in the colour of the level, denser and thicker when it
    // is stronger. Their phase is fixed per level, so nothing flickers while the stretches move.
    private function hatchRain(dc as Dc, y0 as Number, h as Number) as Void {
        var spans = _spans;
        if (spans.size() == 0) {
            return;
        }
        dc.setAntiAlias(true);
        for (var i = 0; i < spans.size(); i++) {
            var s = spans[i];
            var l = s[2];
            var step = (l == Rain.LIGHT) ? 22 : ((l == Rain.MID) ? 14 : 9);
            dc.setPenWidth(l + 2);
            dc.setColor(Gfx.RAIN[l], Gfx.BG);
            dc.setClip(s[0], y0, s[1] - s[0], h);
            for (var x = (s[0] - 140) / step * step - step; x < s[1]; x += step) {
                dc.drawLine(x, y0 + h, x + 140, y0);
            }
        }
        dc.clearClip();
        dc.setPenWidth(1);
        dc.setAntiAlias(false);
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

    // ---- 2. to go / to climb (centred columns) + ridden / climbed. top = first ink row of the block (the icons).
    // Rule 11b: label -> numeral top and numeral baseline -> note top are both 16 px; the numerals step down together
    // (the block gets shorter, the inner gaps stay).
    private function togoTexts() as Array<String> {
        var approx = _m.estimate();
        var rem = _m.remaining;
        var asc = _m.ascentRemaining;
        var remS = "--";
        if (rem != null) {
            remS = approx ? ((rem / 1000.0 + 0.5).toNumber()).format("%d") : Fmt.km1(rem);
        }
        var ascS = "--";
        if (asc != null) {
            ascS = approx ? (((asc + 5) / 10) * 10).format("%d") : asc.format("%d");
        }
        return [remS, ascS] as Array<String>;
    }

    private const CAPS = [76, 59, 51] as Array<Number>;   // numeral cap heights of n108 / n84 / n72

    // Numeral size of both columns (index into n108 / n84 / n72).
    private function togoK(dc as Dc, t as Array<String>) as Number {
        var approx = _m.estimate();
        var fonts = [_fBig, _fMid, _fTime] as Array<Graphics.FontType>;
        var k1 = Gfx.fitK(dc, Gfx.SAFE_L, 232, fonts, t[0], _fUnit, _m.remaining != null ? "km" : null, _fUnit,
                          approx && _m.remaining != null);
        var k2 = Gfx.fitK(dc, 244, Gfx.SAFE_R, fonts, t[1], _fUnit, _m.ascentRemaining != null ? "m" : null, _fUnit,
                          approx && _m.ascentRemaining != null);
        return (k1 > k2) ? k1 : k2;
    }

    private function drawToGo(dc as Dc, top as Number, t as Array<String>, k as Number) as Void {
        var cl = 141;
        var cr = 357;
        Gfx.iconLabel(dc, cl, top - 3, _fLbl, Gfx.ICON_FLAG, "TO GO", Gfx.DIST, Graphics.TEXT_JUSTIFY_CENTER);
        Gfx.iconLabel(dc, cr, top - 3, _fLbl, Gfx.ICON_MOUNTAIN, "TO CLIMB", Gfx.CLIMB, Graphics.TEXT_JUSTIFY_CENTER);
        var approx = _m.estimate();
        var c = approx ? Gfx.SUBTLE : Gfx.FG;
        var uc = approx ? Gfx.SUBTLE : Gfx.LABEL;
        var rem = _m.remaining;
        var asc = _m.ascentRemaining;
        var fonts = [_fBig, _fMid, _fTime] as Array<Graphics.FontType>;
        var base = top + 41 + CAPS[k];
        Gfx.valueFit(dc, cl, Gfx.SAFE_L, 232, base, fonts[k], CAPS[k], t[0], _fUnit, rem != null ? "km" : null, _fUnit, c, uc,
                     approx && rem != null);
        Gfx.valueFit(dc, cr, 244, Gfx.SAFE_R, base, fonts[k], CAPS[k], t[1], _fUnit, asc != null ? "m" : null, _fUnit, c, uc,
                     approx && asc != null);
        Gfx.text(dc, cl, base + 33, _fSub, Fmt.km1(_m.done) + " km ridden", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
        Gfx.text(dc, cr, base + 33, _fSub, _m.ascentDone.toNumber().format("%d") + " m climbed", Gfx.SUBTLE,
                 Graphics.TEXT_JUSTIFY_CENTER);
    }

    // ---- 3. surface band under the graphic of all three Route screens: one colour per run, the stretch [from, from + len] m of
    // the route over the px [x0, x0 + w]
    private function drawBand(dc as Dc, surf as Surface, from as Number, len as Number, x0 as Number, w as Number) as Void {
        var y = RouteLayout.bandTop();
        for (var i = 0; i < surf.n; i++) {
            var s = surf.span(i, from, len, w);
            if (s != null) {
                Gfx.surfaceRect(dc, surf.cat[i], x0 + s[0], y, s[1] - s[0], RouteLayout.BAND_H, 256);
            }
        }
    }

    // The names under the band of the climbs screens, by the rule of SURFACE: at the left of its piece, only where it fits.
    private function drawBandNames(dc as Dc, surf as Surface, from as Number, len as Number, x0 as Number, w as Number) as Void {
        var base = RouteLayout.bandTop() + RouteLayout.BAND_H + RouteLayout.NAMES_H - 4;
        for (var i = 0; i < surf.n; i++) {
            var s = surf.span(i, from, len, w);
            if (s == null) {
                continue;
            }
            var x = (x0 + s[0] < Gfx.SAFE_L) ? Gfx.SAFE_L : x0 + s[0];
            var nm = Surface.NAMES[surf.cat[i]];
            var end = (x0 + s[1] > Gfx.SAFE_R) ? Gfx.SAFE_R : x0 + s[1];
            if (Gfx.textW(dc, nm, _fSub) <= end - x - 10) {
                Gfx.text(dc, x, base, _fSub, nm, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
            }
        }
    }

    // ---- 4. SURFACE: the surface of the next 20 km from the rider (a 30 px strip on a fixed 20 km scale), the category
    // name under the pieces where it fits, and the km inside pieces where they fit. The road goes on: the last 56 px fade
    // to black; the route ends inside the window: the strip ends there and a cyan finish flag follows. top = first ink row.
    private function drawNext(dc as Dc, surf as Surface, top as Number) as Void {
        var pos = _m.routePos;
        Gfx.text(dc, 24, top + 16, _fLbl, "SURFACE", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        // what most of the route is; the triangle says that a tap shows more
        var m = surf.lengths();
        var k = Surface.most(m);
        Gfx.text(dc, 438, top + 16, _fSub, Surface.percents(m)[k].format("%d") + "% " + Surface.NAMES[k], Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        dc.setColor(Gfx.LABEL, Gfx.BG);
        dc.fillPolygon([[446, top + 1], [446, top + 15], [456, top + 8]] as Array<Graphics.Point2D>);
        surfaceStrip(dc, surf, pos, Surface.WINDOW, Surface.WINDOW, surf.total() > pos + Surface.WINDOW, top + 32, 0);
    }

    // The pieces of the surface from pos on a 30 px strip at y0 with a scale of `scale` m on 432 px, cut after win m (SURFACE:
    // the next 20 km; a climb: the 2 km of its grades). goesOn = fade at the right end; where the
    // strip ends before that, a flag: cyan = the route ends, white = the top of a
    // climb. climb = metres from pos to that top, 0 = not a climb; there the km count only to the top.
    private function surfaceStrip(dc as Dc, surf as Surface, pos as Number, scale as Number, win as Number, goesOn as Boolean,
                                  y0 as Number, climb as Number) as Void {
        var cur = surf.runAt(pos);
        for (var i = cur; i < surf.n; i++) {
            var w = surf.clipped(i, pos, win);
            if (w == null) {
                break;
            }
            var xa = 24 + 432 * w[0] / scale;
            var xb = 24 + 432 * w[1] / scale;
            var last = (i + 1 >= surf.n) || w[1] >= win;
            var wd = xb - xa - (last ? 0 : 2);   // 2 px black between pieces; a short piece keeps at least 4 px
            wd = (wd < 4) ? 4 : wd;
            var cat = surf.cat[i];
            var xe = Gfx.stripPiece(dc, cat, xa, wd, y0, goesOn);
            // km inside: the rest of this piece, the full length of the others (also of the last one cut by the window)
            var km = (i == cur) ? surf.leftIn(pos) : surf.lengthOf(i);
            if (climb > 0) {
                var toTop = pos + climb - ((i == cur) ? pos : surf.startM(i));
                km = (km > toTop) ? toTop : km;
            }
            var s = Fmt.km1(km);
            var cx = (xa + xe) / 2 - 1;
            if (xe - xa >= Gfx.textW(dc, s, _fRange) + 10) {
                var dark = (cat == Surface.COBBLES || cat == Surface.GRAVEL);   // black text on the light fills
                Gfx.text(dc, cx, y0 + 25, _fRange, s, dark ? Gfx.BG : Gfx.FG, Graphics.TEXT_JUSTIFY_CENTER);
            }
            var nm = Surface.NAMES[cat];   // the name at the left of its piece, only if it fits in the piece with >= 10 px to spare (names never touch)
            if (Gfx.textW(dc, nm, _fSub) <= xb - xa - 10) {
                Gfx.text(dc, xa, y0 + 58, _fSub, nm, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
            }
            if (!goesOn && last && (climb > 0 || w[1] < scale)) {
                var fx = xb + 6;
                Gfx.icon(dc, Gfx.ICON_FLAG, (fx > 428) ? 428 : fx, y0 + 1, (climb > 0) ? Gfx.FG : Gfx.DIST);
            }
        }
    }

    // Grey line under the profile: "49% done" left, "~1h 26m left" right, and with rain ahead on the route the way to it
    // between them (centred between the widest left and right texts; dropped when closer than 12 px to a neighbour).
    private function drawDone(dc as Dc, txt as String, base as Number) as Void {
        var left = _m.timeLeftText();
        var rs = 456;
        if (left != null) {
            Gfx.text(dc, 456, base, _fSub, left, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
            rs -= Gfx.textW(dc, left, _fSub);
        }
        Gfx.text(dc, 24, base, _fSub, txt, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        var rain = Rain.aheadText(_m.rain, _spans, _m.nowHours);
        if (rain != null) {
            var x = MinMax.place(24 + Gfx.textW(dc, txt, _fSub), rs, 24 + Gfx.textW(dc, "100% done", _fSub),
                                 456 - Gfx.textW(dc, "~00h 00m left", _fSub), Gfx.textW(dc, rain, _fSub));
            if (x >= 0) {
                Gfx.text(dc, x, base, _fSub, rain, Gfx.DIST, Graphics.TEXT_JUSTIFY_LEFT);
            }
        }
    }

    // Highest and lowest point of the route as one centred block on the climbs list: drawn triangles, number, number + " m";
    // left out when wider than maxW.
    private function drawMinMax(dc as Dc, hi as Number, lo as Number, base as Number, maxW as Number) as Void {
        var sHi = hi.format("%d");
        var sLo = lo.format("%d") + " m";
        var wHi = Gfx.textW(dc, sHi, _fSub);
        var w = MinMax.blockW(wHi, Gfx.textW(dc, sLo, _fSub));
        if (w > maxW) {
            return;
        }
        var x = 240 - w / 2;
        var t = MinMax.TRI;
        dc.setColor(Gfx.SUBTLE, Gfx.BG);
        dc.fillPolygon([[x + t / 2, base - 14], [x + t, base - 2], [x, base - 2]] as Array<Graphics.Point2D>);
        x += t + MinMax.GAP_TRI;
        Gfx.text(dc, x, base, _fSub, sHi, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        x += wHi + MinMax.GAP_MID;
        dc.setColor(Gfx.SUBTLE, Gfx.BG);
        dc.fillPolygon([[x + t / 2, base - 1], [x + t, base - 13], [x, base - 13]] as Array<Graphics.Point2D>);
        Gfx.text(dc, x + t + MinMax.GAP_TRI, base, _fSub, sLo, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
    }
}
