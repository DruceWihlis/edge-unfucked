import Toybox.Lang;
import Toybox.WatchUi;

// Taps of the fields that have no input of their own (Daylight, Heart): the status row and BACK of the RAIN screen.
class RainInputDelegate extends WatchUi.InputDelegate {
    private var _view as EpField;

    function initialize(view as EpField) {
        InputDelegate.initialize();
        _view = view;
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        var xy = clickEvent.getCoordinates();
        return _view.onTapAt(xy[0], xy[1]);
    }
}
