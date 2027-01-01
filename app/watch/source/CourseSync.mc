import Toybox.Application;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.PersistedContent;
import Toybox.System;
import Toybox.WatchUi;

// One round with the phone app (127.0.0.1 is the phone, reached through Garmin Connect; android/ WatchCourses, BatteryServer):
//   1. GET /v1/courses -> the courses the watch should have, 5 at most
//   2. every other course that THIS app has loaded is removed; Garmin lets an app touch only its own ones
//   3. the missing ones are loaded as FIT; the system puts them among the courses of the watch by itself
//   4. GET /v1/courses?have=... tells the phone what is here now
// Without a proper answer in step 1 nothing is removed.
class CourseSync {
    static const URL = "http://127.0.0.1:27615/v1/course";   // the port is the one in android/ (BatteryServer.PORT)
    static const LIMIT = 5;

    enum State { ASKING, LOADING, DONE, NOT_USED, FAILED }

    var state as State = ASKING;
    var code as Number = 0;                                   // of the request that failed
    var names as Array<String> = [] as Array<String>;         // on the watch now
    var total as Number = 0;                                  // to have in the end
    private var _busy as Boolean = false;
    private var _wanted as Array<Dictionary> = [] as Array<Dictionary>;
    private var _ids as Dictionary<String, Number> = {} as Dictionary<String, Number>;   // key of the phone -> id on the watch
    private var _at as Number = 0;                            // the one being loaded

    function initialize() {
    }

    function start() as Void {
        if (_busy) {
            return;
        }
        _busy = true;
        System.println("start, phone connected " + System.getDeviceSettings().phoneConnected);
        state = ASKING;
        names = [] as Array<String>;
        _wanted = [] as Array<Dictionary>;
        total = 0;
        ask(URL + "s", method(:onList));
        WatchUi.requestUpdate();
    }

    private function ask(url as String, cb as Method) as Void {
        Communications.makeWebRequest(url, null,
            {:method => Communications.HTTP_REQUEST_METHOD_GET,
             :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON},
            cb as Method(code as Number, data as Dictionary or String or PersistedContent.Iterator or Null) as Void);
    }

    function onList(c as Number, data as Dictionary or String or PersistedContent.Iterator or Null) as Void {
        System.println("list " + c);
        if (c != 200 || !(data instanceof Dictionary) || !(data["courses"] instanceof Array)) {
            end(FAILED, c);
            return;
        }
        if (!(data["app"] instanceof Number) || data["app"] != 1) {   // the phone app has never had a route: nothing to compare with
            end(NOT_USED, c);
            return;
        }
        _wanted = [] as Array<Dictionary>;
        var all = data["courses"] as Array;
        for (var i = 0; i < all.size() && i < LIMIT; i++) {
            var one = all[i];
            if (!(one instanceof Dictionary) || !(one["id"] instanceof String)) {
                end(FAILED, c);
                return;
            }
            _wanted.add(one);
        }
        total = _wanted.size();
        sweep();
        _at = 0;
        next();
    }

    // Removes the courses of this app that are not wanted any more, and forgets those that are gone from the watch.
    private function sweep() as Void {
        var stored = Application.Storage.getValue("ids");
        var old = stored instanceof Dictionary ? stored as Dictionary : {};
        var here = mine();
        _ids = {} as Dictionary<String, Number>;
        for (var i = 0; i < _wanted.size(); i++) {
            var key = _wanted[i]["id"] as String;
            var id = old[key];
            if (id instanceof Number && find(here, id) != null) {
                _ids[key] = id;
            }
        }
        var keep = _ids.values();
        for (var i = 0; i < here.size(); i++) {
            if (keep.indexOf(here[i].getId()) < 0) {
                here[i].remove();
            }
        }
        save();
    }

    // All courses this app has loaded. Collected first: the list must not change while it is being read.
    private function mine() as Array<PersistedContent.Content> {
        var out = [] as Array<PersistedContent.Content>;
        var it = PersistedContent.getAppCourses();
        var c = it.next() as PersistedContent.Content or Null;
        while (c != null) {
            out.add(c);
            c = it.next() as PersistedContent.Content or Null;
        }
        return out;
    }

    private function find(all as Array<PersistedContent.Content>, id as Number) as PersistedContent.Content or Null {
        for (var i = 0; i < all.size(); i++) {
            if (all[i].getId() == id) {
                return all[i];
            }
        }
        return null;
    }

    private function save() as Void {
        Application.Storage.setValue("ids", _ids as Dictionary<Application.PropertyKeyType, Application.PropertyValueType>);
        names = [] as Array<String>;
        for (var i = 0; i < _wanted.size(); i++) {
            if (_ids.hasKey(_wanted[i]["id"] as String)) {
                var n = _wanted[i]["n"];
                names.add(n instanceof String ? n : "Route");
            }
        }
    }

    private function next() as Void {
        while (_at < _wanted.size() && _ids.hasKey(_wanted[_at]["id"] as String)) {
            _at++;
        }
        if (_at >= _wanted.size()) {
            end(DONE, 200);
            return;
        }
        state = LOADING;
        Communications.makeWebRequest(URL + "/" + (_wanted[_at]["id"] as String) + ".fit", null,
            {:method => Communications.HTTP_REQUEST_METHOD_GET,
             :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_FIT},
            method(:onCourse));
        WatchUi.requestUpdate();
    }

    function onCourse(c as Number, data as Dictionary or String or PersistedContent.Iterator or Null) as Void {
        System.println("course " + c);
        var id = c == 200 ? loaded(data) : null;
        if (id == null) {
            end(FAILED, c);
            return;
        }
        _ids[_wanted[_at]["id"] as String] = id;
        save();
        _at++;
        next();
    }

    // The id of the course that has just come: from the answer, else the one of ours that was not there before.
    private function loaded(data as Dictionary or String or PersistedContent.Iterator or Null) as Number or Null {
        if (data instanceof PersistedContent.Iterator) {
            var c = data.next() as PersistedContent.Content or Null;
            if (c != null) {
                return c.getId();
            }
        }
        var known = _ids.values();
        var here = mine();
        for (var i = 0; i < here.size(); i++) {
            if (known.indexOf(here[i].getId()) < 0) {
                return here[i].getId();
            }
        }
        return null;
    }

    private function end(s as State, c as Number) as Void {
        state = s;
        code = c;
        WatchUi.requestUpdate();
        if (s == NOT_USED || s == FAILED && total == 0) {   // no list: nothing to tell the phone
            _busy = false;
            return;
        }
        var have = "";
        for (var i = 0; i < _wanted.size(); i++) {
            var key = _wanted[i]["id"] as String;
            if (_ids.hasKey(key)) {
                have += (have.length() > 0 ? "," : "") + key;
            }
        }
        ask(URL + "s?have=" + have, method(:onTold));
    }

    function onTold(c as Number, data as Dictionary or String or PersistedContent.Iterator or Null) as Void {
        _busy = false;    // only the text on the phone depends on this answer
    }
}
