import Toybox.Lang;
import Toybox.WatchUi;

// Touch input of the Route field: only taps. A data field cannot see anything else. Taps outside our own buttons are
// not handled (false), so Garmin's page controls keep working.
class RouteInputDelegate extends WatchUi.InputDelegate {
    private var _view as RouteView;

    function initialize(view as RouteView) {
        InputDelegate.initialize();
        _view = view;
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        var xy = clickEvent.getCoordinates();
        return _view.onTapAt(xy[0], xy[1]);
    }
}
