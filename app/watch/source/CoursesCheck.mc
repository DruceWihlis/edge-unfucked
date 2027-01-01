import Toybox.Application;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.PersistedContent;
import Toybox.System;

// Every 5 minutes with the app closed: does the phone want other courses than the ones here? A background process cannot touch courses
// (PersistedContent is not there), so all it can do is ask to open the app. Asked once per change: "No" stays no until the list changes again.
(:background)
class CoursesCheck extends System.ServiceDelegate {
    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        Communications.makeWebRequest("http://127.0.0.1:27615/v1/courses", null,
            {:method => Communications.HTTP_REQUEST_METHOD_GET,
             :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON},
            method(:onList));
    }

    function onList(c as Number, data as Dictionary or String or PersistedContent.Iterator or Null) as Void {
        if (c == 200 && data instanceof Dictionary && data["app"] instanceof Number && data["app"] == 1 && data["courses"] instanceof Array) {
            compare(data["courses"] as Array);
        }
        Background.exit(null);
    }

    private function compare(wanted as Array) as Void {
        var stored = Application.Storage.getValue("ids");
        var here = stored instanceof Dictionary ? stored as Dictionary : {};
        var list = "";
        var same = wanted.size() == here.size();
        for (var i = 0; i < wanted.size(); i++) {
            var one = wanted[i];
            if (!(one instanceof Dictionary) || !(one["id"] instanceof String)) {
                return;
            }
            var key = one["id"] as String;
            list += key + ",";
            same = same && here.hasKey(key);
        }
        if (same) {
            Application.Storage.deleteValue("asked");
            return;
        }
        var asked = Application.Storage.getValue("asked");
        if (!(asked instanceof String) || !(asked as String).equals(list)) {
            Application.Storage.setValue("asked", list);
            Background.requestApplicationWake("Routes changed. Update courses?");
        }
    }
}
