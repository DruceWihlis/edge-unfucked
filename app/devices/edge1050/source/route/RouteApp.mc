import Toybox.Application;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Route field app: a background temporal event fetches the user's routes from the route server and hands the reply
// to the foreground (Background.exit), which stores it and reloads the route profile.
(:background)
class RouteApp extends Application.AppBase {
    var _view as RouteView or Null = null;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary or Null) as Void {
        scheduleFetch();
    }

    // Network fetch scheduling. Off without a server config, after the 1 h window that follows Skip, and in demo builds
    // (they never touch the network). An event is registered only once the phone has been connected for
    // FetchSchedule.PHONE_STABLE_S (a request without a Bluetooth link fails with -104 and the next event is 5 min
    // away); if phoneConnected never turns true, after GIVE_UP_S it is tried anyway. A pending event is deleted when the
    // phone is gone. Called by the view once per second; FetchSchedule holds the (tested) rules.
    (:nodemo) private var _phoneMs as Number or Null = null;   // since when phoneConnected has been true
    (:nodemo) private var _waitMs as Number or Null = null;    // since when a fetch is wanted without an event pending
    (:nodemo) private var _byPhone as Boolean = true;          // the pending event was registered because the phone was ready
    (:nodemo) private var _lastPhone as Boolean or Null = null;

    (:nodemo)
    function scheduleFetch() as Void {
        syncSchedule();
    }

    (:demo)
    function scheduleFetch() as Void {}

    private function fetchAllowed(now as Number) as Boolean {
        return SetupLogic.fetchAllowed(ServerConfig.URL.length() > 0, SetupLogic.storedPaired(), SetupLogic.storedWindow(), now);
    }

    // The next moment (epoch s) a fetch can happen: never earlier than the last event + 5 min.
    (:nodemo)
    function nextTryAt() as Number {
        var reg = Background.getTemporalEventRegisteredTime();
        if (reg instanceof Time.Moment) {
            return reg.value();
        }
        var last = Background.getLastTemporalEventTime();
        return FetchSchedule.nextAllowed((last == null) ? null : last.value(), Time.now().value());
    }

    // Is a fetch really scheduled (an event is registered)?
    (:nodemo)
    function scheduled() as Boolean {
        return Background.getTemporalEventRegisteredTime() != null;
    }

    (:demo)
    function scheduled() as Boolean {
        return false;
    }

    (:demo)
    function nextTryAt() as Number {
        return 0;
    }

    (:nodemo)
    function syncSchedule() as Void {
        var ms = System.getTimer();
        var now = Time.now().value();
        var ph = System.getDeviceSettings().phoneConnected;
        if (ph) {
            if (_phoneMs == null) {
                _phoneMs = ms;
            }
        } else {
            _phoneMs = null;
        }
        if (_lastPhone == null || _lastPhone != ph) {
            _lastPhone = ph;
            System.println(FetchSchedule.line(now, "phone", null, ph));
        }
        var pending = Background.getTemporalEventRegisteredTime() != null;
        var wanted = fetchAllowed(now);
        if (wanted && !pending) {
            if (_waitMs == null) {
                _waitMs = ms;
            }
        } else {
            _waitMs = null;
        }
        var pm = _phoneMs;
        var wm = _waitMs;
        var conS = (pm == null) ? 0 : (ms - pm) / 1000;
        var act = FetchSchedule.action(wanted, pending, FetchSchedule.ready(conS, (wm == null) ? 0 : (ms - wm) / 1000),
                                       _byPhone, ph);
        if (act == FetchSchedule.ACT_REGISTER) {
            var last = Background.getLastTemporalEventTime();
            var at = FetchSchedule.nextAllowed((last == null) ? null : last.value(), now);
            Background.registerForTemporalEvent(new Time.Moment(at));
            _byPhone = conS >= FetchSchedule.PHONE_STABLE_S;
            System.println(FetchSchedule.line(now, _byPhone ? "register" : "register-anyway", at - now, ph));
        } else if (act == FetchSchedule.ACT_DELETE) {
            Background.deleteTemporalEvent();
            System.println(FetchSchedule.line(now, "delete", null, ph));
        }
    }

    (:demo)
    function syncSchedule() as Void {}

    // A reply arrived: the next (periodic) event counts as registered with a working phone.
    (:nodemo)
    function byPhone() as Void {
        _byPhone = true;
    }

    (:demo)
    function byPhone() as Void {}

    // Foreground poll: while the field waits for the server (pairing, route) the same request the background makes is sent
    // from here every FgPoll.OK_S seconds (FgPoll.ERR_S after a failure), one in flight at most. The reply is handled by
    // onBackgroundData() like a background one. The temporal event stays the slow fallback. Called once per second by the view.
    (:nodemo) private var _flightAt as Number or Null = null;   // ms the request in flight started
    (:nodemo) private var _lastAt as Number or Null = null;     // ms the last request started
    (:nodemo) private var _fails as Number = 0;
    (:nodemo) private var _polling as Boolean = false;
    (:nodemo) private var _rv as Number or Null = null;         // version of the app's list being fetched

    (:nodemo)
    function pollTick(wanted as Boolean, appOnly as Boolean) as Void {   // appOnly: FgPoll.appOnly
        _polling = wanted;
        var ms = System.getTimer();
        if (!FgPoll.due(wanted || appOnly, _flightAt, _lastAt, _fails, ms)) {
            return;
        }
        _lastAt = ms;
        _flightAt = ms;
        new RouteFetcher(method(:onFgResult), "fg").start(true, wanted);   // the pending callback keeps the fetcher alive
    }

    // The app says its route list is not the one we have: get it (the app only).
    (:nodemo)
    function fetchApp(rv as Number) as Void {
        var ms = System.getTimer();
        var f = _flightAt;
        if (f != null && ms - f < FgPoll.STUCK_S * 1000) {
            return;   // the next reply asks again
        }
        _rv = rv;
        _flightAt = ms;
        new RouteFetcher(method(:onFgResult), "fg").start(true, false);
    }

    (:nodemo)
    function onFgResult(data as Dictionary) as Void {
        _flightAt = null;
        _fails = FgPoll.failsAfter(_fails, data["t"] as Object or Null);
        var rv = _rv;
        if (rv != null && data["routes"] instanceof Array && SetupLogic.truthy(data["app"])) {
            Application.Storage.setValue("rv", rv);
        }
        _rv = null;
        onBackgroundData(data as Application.PersistableType);
    }

    // FgPoll.POLL_*
    (:nodemo)
    function pollState() as Number {
        return FgPoll.pollState(_polling, _flightAt != null);
    }

    // Seconds until the next foreground try.
    (:nodemo)
    function pollNextIn() as Number {
        return FgPoll.nextIn(_lastAt, _fails, System.getTimer());
    }

    // Ask the server at once (Settings: Reset): the next pollTick(true) sends a request without waiting.
    (:nodemo)
    function kickFetch() as Void {
        _lastAt = null;
        _fails = 0;
        _flightAt = null;
    }

    (:demo)
    function kickFetch() as Void {}

    // The QR screen was opened by a tap: the next pollTick(true) asks at once (a request in flight is left alone).
    (:nodemo)
    function pollNow() as Void {
        _lastAt = null;
        _fails = 0;
    }

    (:demo)
    function pollNow() as Void {}

    (:demo)
    function fetchApp(rv as Number) as Void {}

    (:demo)
    function pollTick(wanted as Boolean, appOnly as Boolean) as Void {}

    (:demo)
    function pollState() as Number {
        return FgPoll.POLL_NONE;
    }

    (:demo)
    function pollNextIn() as Number {
        return 0;
    }

    (:typecheck(false))
    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var v = new RouteView();
        _view = v;
        return [v, new RouteInputDelegate(v)];
    }

    function getServiceDelegate() as [System.ServiceDelegate] {
        return [new RouteServiceDelegate()];
    }

    // Foreground: data from Background.exit(). Either the server reply {"v":1,"routes":[...],...} (routes, device token
    // `dev` when it was just registered, and the pairing info stored as `su`), {"t":"neterr","c":<code>} (fetch failed;
    // keeps the old routes), {"t":"auth"} (the server does not know the device token: forget it, register again) or
    // {"t":"idle"} (the background had nothing to do). Nothing here is logged: the data holds the token and the code.
    (:typecheck(false))
    function onBackgroundData(data as Application.PersistableType) as Void {
        var now = Time.now().value();
        if (!(data instanceof Dictionary)) {
            return;
        }
        var tok = data["dev"];
        if (tok instanceof String && tok.length() > 0) {
            Storage.setValue("dev", tok);
        }
        if (data["routes"] instanceof Array) {
            var keep = [] as Array<Dictionary>;
            var list = data["routes"] as Array;
            for (var i = 0; i < list.size() && keep.size() < 8; i++) {
                var r = list[i];
                if (r instanceof Dictionary && r["p"] instanceof String && r["len"] instanceof Number) {
                    keep.add({"id" => r["id"], "name" => r["name"], "len" => r["len"], "p" => r["p"],
                              "e" => r["e"], "t" => r["t"], "changed" => r["changed"],
                              "hi" => r["hi"], "lo" => r["lo"], "s" => r["s"], "sp" => r["sp"], "c" => r["c"]});
                }
            }
            Storage.setValue("routes", keep);
            Storage.setValue("net", {"at" => now, "n" => keep.size()});
            Storage.setValue("su", {"c" => data["code"], "s" => data["site"], "q" => data["qr"], "p" => data["paired"], "at" => now,
                                    "app" => SetupLogic.truthy(data["app"]) ? 1 : 0});
            if (SetupLogic.truthy(data["app"])) {
                Storage.setValue("app", 1);   // from now on only the app is asked (PhoneApp)
            }
            if (Background.getTemporalEventRegisteredTime() == null) {   // (the foreground poll must not push a pending event back)
                Background.registerForTemporalEvent(new Time.Duration(SetupLogic.FETCH_S));   // periodic from now on
            }
            byPhone();
            System.println(FetchSchedule.line(now, "fetch-ok", 200, System.getDeviceSettings().phoneConnected));
        } else if ("neterr".equals(data["t"])) {
            // no event is registered here: syncSchedule() does it once the phone is ready, never before last + 5 min
            Storage.setValue("net", {"at" => now, "c" => data["c"], "ph" => data["ph"]});
            var ec = data["c"];
            System.println(FetchSchedule.line(now, "fetch-fail", (ec instanceof Number) ? ec : null,
                                              System.getDeviceSettings().phoneConnected));
        } else if ("auth".equals(data["t"])) {
            Storage.deleteValue("dev");
            Storage.deleteValue("su");
            Storage.deleteValue("routes");
            Storage.setValue("net", {"at" => now, "c" => 401});
            System.println(FetchSchedule.line(now, "fetch-auth", 401, System.getDeviceSettings().phoneConnected));
        } else {
            return;
        }
        var v = _view;
        if (v != null) {
            v.refresh();
        }
        WatchUi.requestUpdate();
        syncSchedule();
    }

    // On-device settings (data fields allow it since API 3.2.0): Connect IQ Data Fields > Unf*cked: Route > Settings.
    (:typecheck(false))
    function getSettingsView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] or Null {
        return [new RouteSettingsMenu(), new RouteSettingsDelegate()];
    }

    (:typecheck(false))
    function onSettingsChanged() as Void {
        var v = _view;
        if (v != null) {
            v.refresh();
        }
        WatchUi.requestUpdate();
    }
}

(:background)
class RouteServiceDelegate extends System.ServiceDelegate {
    function initialize() {
        ServiceDelegate.initialize();
    }

    // The request / parsing code is RouteFetcher (shared with the foreground poll). The parsed reply goes to the foreground
    // unchanged (not copied here: background memory is 32 KB).
    function onTemporalEvent() as Void {
        if (!SetupLogic.fetchAllowed(ServerConfig.URL.length() > 0, SetupLogic.storedPaired(), SetupLogic.storedWindow(), Time.now().value())) {
            Background.exit({"t" => "idle"});
            return;
        }
        new RouteFetcher(method(:onResult), "bg").start(PhoneApp.ask(PhoneApp.stored(), true), true);   // the pending callback keeps the fetcher alive
    }

    function onResult(data as Dictionary) as Void {
        Background.exit(data as Application.PersistableType);
    }
}
