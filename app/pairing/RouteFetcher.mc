import Toybox.Application;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

// One round trip to the route server, shared by the background service and the foreground poll so both handle the reply
// identically: GET /v1/routes with the stored device token; without one first POST /v1/devices, then (same run) GET
// /v1/routes with the new token. The result goes to the callback as a Dictionary: the server reply (+ "dev" when the token
// was just registered), {"t":"neterr","c":code,"ph":0|1}, or {"t":"auth"} (401 on a stored token). Never logs a token.
// The Android app comes first where PhoneApp says so: its reply ("app":1) is used as it is and the server is left alone. A rider
// who keeps routes in the app and cannot reach it gets a "neterr", never the list of the server: it would replace the routes.
// Every result says "miss" 1 (the phone was asked, no app) or 0 (it answered); left out when the phone was not asked.
(:background)
class RouteFetcher {
    private var _cb as Method;
    private var _tag as String;
    private var _tok as String = "";            // token used for the routes request
    private var _stored as Boolean = false;     // it is a stored device token (not a new one)
    private var _fresh as Boolean = false;      // it was registered in this very run
    private var _server as Boolean = true;      // the server may be asked too
    private var _known as Boolean = false;      // the rider keeps routes in the Android app
    private var _miss as Number or Null = null;

    // cb(result as Dictionary) as Void; tag = "bg" / "fg" for the log lines.
    function initialize(cb as Method, tag as String) {
        _cb = cb;
        _tag = tag;
    }

    // askPhone: see PhoneApp.ask. server = false: only the app, no answer from it ends quietly with "idle".
    function start(askPhone as Boolean, server as Boolean) as Void {
        _server = server;
        _known = PhoneApp.stored();
        if (askPhone) {
            Communications.makeWebRequest(PhoneApp.URL, null,
                {:method => Communications.HTTP_REQUEST_METHOD_GET,
                 :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON},
                method(:onPhone));
        } else {
            startServer();
        }
    }

    function onPhone(code as Number, data as Dictionary or String or Null) as Void {
        System.println(FetchSchedule.line(Time.now().value(), _tag + "-phone", code, System.getDeviceSettings().phoneConnected));
        _miss = (code == 200) ? 0 : 1;
        if (PhoneApp.owns(code, data)) {
            send(data as Dictionary);
        } else if (_known && code != 200) {   // (200 without "app":1 = the app was installed again and is empty: the server, as before)
            fail(code);
        } else {
            data = null;
            if (_server) {
                startServer();
            } else {
                send({"t" => "idle"});
            }
        }
    }

    private function send(data as Dictionary) as Void {
        var m = _miss;
        if (m != null) {
            data["miss"] = m;
        }
        _cb.invoke(data);
    }

    private function startServer() as Void {
        _tok = "";
        _stored = false;
        _fresh = false;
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
        System.println(FetchSchedule.line(Time.now().value(), _tag + "-register", code, System.getDeviceSettings().phoneConnected));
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
        System.println(FetchSchedule.line(Time.now().value(), _tag + "-routes", code, System.getDeviceSettings().phoneConnected));
        if (code == 200 && data instanceof Dictionary) {
            if (_fresh) {
                data["dev"] = _tok;   // the foreground stores the new device token
            }
            send(data);
        } else if (SetupLogic.reRegister(code, _stored)) {
            send({"t" => "auth"});
        } else {
            fail(code);
        }
    }

    // ph: did the Edge itself see the phone at that moment (1/0)? Tells "no BLE link" from "link but no proxy".
    private function fail(code as Number) as Void {
        System.println(FetchSchedule.line(Time.now().value(), _tag + "-fail", code, System.getDeviceSettings().phoneConnected));
        var d = {"t" => "neterr", "c" => code, "ph" => System.getDeviceSettings().phoneConnected ? 1 : 0};
        if (_fresh) {
            d["dev"] = _tok;   // registered, only the fetch failed: keep the token
        }
        send(d);
    }
}
