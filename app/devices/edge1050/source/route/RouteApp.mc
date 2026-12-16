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
                              "hi" => r["hi"], "lo" => r["lo"]});
                }
            }
            Storage.setValue("routes", keep);
            Storage.setValue("net", {"at" => now, "n" => keep.size()});
            Storage.setValue("su", {"c" => data["code"], "s" => data["site"], "q" => data["qr"], "p" => data["paired"], "at" => now});
            Background.registerForTemporalEvent(new Time.Duration(SetupLogic.FETCH_S));   // periodic from now on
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

    // On-device settings (data fields allow it since API 3.2.0): shown from the Edge's data field configuration.
    (:typecheck(false))
    function getSettingsView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] or Null {
        return [new RouteSettingsMenu(), new RouteSettingsDelegate()];
    }

    (:typecheck(false))
    function onSettingsChanged() as Void {
        var v = _view;
        if (v != null) {
            v.settingsChanged();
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

    private var _tok as String = "";            // token used for the routes request
    private var _stored as Boolean = false;     // it is a stored device token (not a new one)
    private var _fresh as Boolean = false;      // it was registered in this very run

    // GET /v1/routes with the stored device token; without one first POST /v1/devices, then (same run) GET /v1/routes with the new token. The parsed reply goes to the foreground
    // unchanged (not copied here: background memory is 32 KB).
    function onTemporalEvent() as Void {
        if (!SetupLogic.fetchAllowed(ServerConfig.URL.length() > 0, SetupLogic.storedPaired(), SetupLogic.storedWindow(), Time.now().value())) {
            Background.exit({"t" => "idle"});
            return;
        }
        var d = Application.Storage.getValue("dev");
        if (d instanceof String && d.length() > 0) {
            _tok = d;
            _stored = true;
            fetchRoutes();
        } else {
            register();
        }
    }

    private function register() as Void {
        Communications.makeWebRequest(ServerConfig.URL + "/v1/devices", {},
            {:method => Communications.HTTP_REQUEST_METHOD_POST,
             :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON},
            method(:onRegistered));
    }

    function onRegistered(code as Number, data as Dictionary or String or Null) as Void {
        System.println(FetchSchedule.line(Time.now().value(), "bg-register", code, System.getDeviceSettings().phoneConnected));
        if ((code == 200 || code == 201) && data instanceof Dictionary && data["token"] instanceof String
                && (data["token"] as String).length() > 0) {
            _tok = data["token"] as String;
            _fresh = true;
            data = null;
            fetchRoutes();
        } else {
            fail(code);
        }
    }

    private function fetchRoutes() as Void {
        Communications.makeWebRequest(ServerConfig.URL + "/v1/routes?limit=8", null,
            {:method => Communications.HTTP_REQUEST_METHOD_GET,
             :headers => {"Authorization" => "Bearer " + _tok},
             :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON},
            method(:onRoutes));
    }

    function onRoutes(code as Number, data as Dictionary or String or Null) as Void {
        System.println(FetchSchedule.line(Time.now().value(), "bg-routes", code, System.getDeviceSettings().phoneConnected));
        if (code == 200 && data instanceof Dictionary) {
            if (_fresh) {
                data["dev"] = _tok;   // the foreground stores the new device token
            }
            Background.exit(data as Application.PersistableType);
        } else if (SetupLogic.reRegister(code, _stored)) {
            Background.exit({"t" => "auth"});
        } else {
            fail(code);
        }
    }

    // ph: did the Edge itself see the phone at that moment (1/0)? Tells "no BLE link" from "link but no proxy".
    private function fail(code as Number) as Void {
        System.println(FetchSchedule.line(Time.now().value(), "bg-fail", code, System.getDeviceSettings().phoneConnected));
        var d = {"t" => "neterr", "c" => code, "ph" => System.getDeviceSettings().phoneConnected ? 1 : 0};
        if (_fresh) {
            d["dev"] = _tok;   // registered, only the fetch failed: keep the token
        }
        Background.exit(d);
    }
}
