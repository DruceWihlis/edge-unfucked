import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class DaylightApp extends Application.AppBase {
    private var _view as DaylightView or Null = null;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var v = new DaylightView();
        _view = v;
        return [v, new RainInputDelegate(v)];
    }

    // On-device settings (data fields allow it since API 3.2.0): shown from the Edge's data field configuration.
    (:typecheck(false))
    function getSettingsView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] or Null {
        return [new DaylightSettingsMenu(), new DaylightSettingsDelegate()];
    }

    function onSettingsChanged() as Void {
        var v = _view;
        if (v != null) {
            v.settingsChanged();
        }
        WatchUi.requestUpdate();
    }
}
