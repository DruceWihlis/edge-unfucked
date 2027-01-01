import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Opening it is all there is to do: it makes the courses it has brought to the watch the same as in the phone app.
// Closed, it looks every 5 minutes (CoursesCheck) and asks to be opened when the list on the phone has changed.
(:background)
class CoursesApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        Background.registerForTemporalEvent(new Time.Duration(5 * 60));
        var sync = new CourseSync();
        return [new CoursesView(sync), new CoursesDelegate(sync)];
    }

    function getServiceDelegate() as [System.ServiceDelegate] {
        return [new CoursesCheck()];
    }
}
