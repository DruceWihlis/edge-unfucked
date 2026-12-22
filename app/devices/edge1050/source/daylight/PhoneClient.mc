import Toybox.Communications;
import Toybox.Lang;

// Asks the companion app on the phone for the battery level. The request goes over Bluetooth to Garmin Connect, which sends it to the
// phone itself: 127.0.0.1 is the phone, no internet and no server of ours. Garmin Connect allows plain http only for this address.
class PhoneClient {
    static const URL = "http://127.0.0.1:27615/battery";   // the port is the one in android/ (BatteryServer.PORT)
    private var _cb as Method;

    // cb(code as Number, data as Object or Null) as Void
    function initialize(cb as Method) {
        _cb = cb;
    }

    // false = the request could not even be sent.
    function ask() as Boolean {
        try {
            Communications.makeWebRequest(URL, null,
                {:method => Communications.HTTP_REQUEST_METHOD_GET,
                 :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON},
                method(:onReply));
        } catch (e) {
            return false;
        }
        return true;
    }

    function onReply(code as Number, data as Dictionary or String or Null) as Void {
        _cb.invoke(code, data);
    }
}
