import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// Opening it is all there is to do: it makes the courses it has brought to the watch the same as in the phone app.
class CoursesApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var sync = new CourseSync();
        return [new CoursesView(sync), new CoursesDelegate(sync)];
    }
}
