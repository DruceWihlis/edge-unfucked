import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// Test field: what does a Varia really tell a Connect IQ field, and does it obey? Not part of a release (docs/varia-test.md).
class VariaApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var v = new VariaView();
        return [v, new VariaInput(v)];
    }
}

class VariaInput extends WatchUi.InputDelegate {
    private var _view as VariaView;

    function initialize(view as VariaView) {
        InputDelegate.initialize();
        _view = view;
    }

    function onTap(e as WatchUi.ClickEvent) as Boolean {
        var xy = e.getCoordinates();
        return _view.onTapAt(xy[0], xy[1]);
    }
}
