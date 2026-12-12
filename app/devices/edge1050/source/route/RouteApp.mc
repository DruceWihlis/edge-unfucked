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

    // Network fetch: first event soon after start, then every 5 min (platform minimum). Off without a
    // server config, after the 1 h window that follows Skip, and in demo builds (they never touch the network).
    (:nodemo)
    function scheduleFetch() as Void {
        var now = Time.now();
        if (!fetchAllowed(now.value())) {
            Background.deleteTemporalEvent();
            return;
        }
        var last = Background.getLastTemporalEventTime();
        if (last == null || now.subtract(last).value() >= SetupLogic.FETCH_S) {
            Background.registerForTemporalEvent(now); // due: runs as soon as allowed
        } else {
            // the first allowed moment; the reply then switches to the periodic event
            Background.registerForTemporalEvent(last.add(new Time.Duration(SetupLogic.FETCH_S)));
        }
    }

    (:demo)
    function scheduleFetch() as Void {}

    private function fetchAllowed(now as Number) as Boolean {
        return SetupLogic.fetchAllowed(ServerConfig.URL.length() > 0, ServerConfig.TOKEN.length() > 0,
                                       SetupLogic.storedPaired(), SetupLogic.storedSkip(), now);
    }

    // Called each minute by the view: once the window after Skip is over, stop contacting the server.
    (:nodemo)
    function syncSchedule() as Void {
        if (!fetchAllowed(Time.now().value())) {
            Background.deleteTemporalEvent();
        }
    }

    (:demo)
    function syncSchedule() as Void {}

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
                              "e" => r["e"], "t" => r["t"], "changed" => r["changed"]});
                }
            }
            Storage.setValue("routes", keep);
            Storage.setValue("net", {"at" => now, "n" => keep.size()});
            Storage.setValue("su", {"c" => data["code"], "s" => data["site"], "q" => data["qr"], "p" => data["paired"]});
            Background.registerForTemporalEvent(new Time.Duration(SetupLogic.FETCH_S));
        } else if ("neterr".equals(data["t"])) {
            Storage.setValue("net", {"at" => now, "c" => data["c"], "ph" => data["ph"]});
            Background.registerForTemporalEvent(new Time.Duration(SetupLogic.FETCH_S));
        } else if ("auth".equals(data["t"])) {
            Storage.deleteValue("dev");
            Storage.deleteValue("su");
            Storage.deleteValue("routes");
            Storage.setValue("net", {"at" => now, "c" => 401});
            // not Time.now(): a Moment less than 5 min after the last event throws
            Background.registerForTemporalEvent(new Time.Duration(SetupLogic.FETCH_S));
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

    private var _tok as String = "";            // token used for the routes request
    private var _stored as Boolean = false;     // it is a stored device token (not the owner token)
    private var _fresh as Boolean = false;      // it was registered in this very run

    // Owner build: GET /v1/routes with the owner token. Public build: with the stored device token; without one first
    // POST /v1/devices, then (same run) GET /v1/routes with the new token. The parsed reply goes to the foreground
    // unchanged (not copied here: background memory is 32 KB).
    function onTemporalEvent() as Void {
        if (!SetupLogic.fetchAllowed(ServerConfig.URL.length() > 0, ServerConfig.TOKEN.length() > 0,
                                     SetupLogic.storedPaired(), SetupLogic.storedSkip(), Time.now().value())) {
            Background.exit({"t" => "idle"});
            return;
        }
        _tok = ServerConfig.TOKEN;
        if (_tok.length() == 0) {
            var d = Application.Storage.getValue("dev");
            if (d instanceof String && d.length() > 0) {
                _tok = d;
                _stored = true;
            } else {
                register();
                return;
            }
        }
        fetchRoutes();
    }

    private function register() as Void {
        Communications.makeWebRequest(ServerConfig.URL + "/v1/devices", {},
            {:method => Communications.HTTP_REQUEST_METHOD_POST,
             :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON},
            method(:onRegistered));
    }

    function onRegistered(code as Number, data as Dictionary or String or Null) as Void {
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
        var d = {"t" => "neterr", "c" => code, "ph" => System.getDeviceSettings().phoneConnected ? 1 : 0};
        if (_fresh) {
            d["dev"] = _tok;   // registered, only the fetch failed: keep the token
        }
        Background.exit(d);
    }
}
