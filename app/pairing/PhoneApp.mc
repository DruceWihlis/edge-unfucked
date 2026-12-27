import Toybox.Application;
import Toybox.Lang;

// Routes from the Android app instead of the server (android/README.md). The app answers GET /v1/routes on the phone itself with the
// same reply as the server, plus "app":1 once the rider keeps routes in it. From that reply on the Edge asks only the app: no QR,
// no code, no server. Without the app, or with the app used only for the battery ("app":0), everything stays as it was.
// "Reset Unf*cked route data" forgets the app. Pure functions on plain values (unit tested), except stored().
(:background)
module PhoneApp {
    const URL = "http://127.0.0.1:27615/v1/routes?limit=8";   // the port is the one in android/ (BatteryServer.PORT)

    // Ask the phone first? known = the rider keeps routes in the app. The foreground always does (it costs nothing without
    // one); the background has 30 s for everything and must not spend them on an app most riders do not have.
    function ask(known as Boolean, background as Boolean) as Boolean {
        return known || !background;
    }

    // Is this reply the rider's route list? (Also an empty one: then the server is not asked either.)
    function owns(code as Number, data as Object or Null) as Boolean {
        return code == 200 && data instanceof Dictionary && data["routes"] instanceof Array && SetupLogic.truthy(data["app"]);
    }

    function stored() as Boolean {
        return SetupLogic.storedNum("app") == 1;
    }
}
