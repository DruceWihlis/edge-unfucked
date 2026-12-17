import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// On-device settings of the Route field (AppBase.getSettingsView, same pattern as the Daylight field): a native Menu2 with two
// plain actions for a rider whose Edge holds a stale route list and cannot reach the pairing QR any more.
// The menu may run apart from the live field, so the actions go through Storage: the key `cmd` ("qr" / "reset") is picked up
// by RouteView (once per second) and consumed. The reset deletes the Storage keys at once, too.
class RouteSettingsMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => "Settings"});
        addItem(new WatchUi.MenuItem(Application.loadResource(Rez.Strings.ShowQrTitle) as String, null, "qr", null));
        addItem(new WatchUi.MenuItem(Application.loadResource(Rez.Strings.ResetTitle) as String, null, "reset", null));
    }
}

class RouteSettingsDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (!(id instanceof String)) {
            return;
        }
        if (id.equals("reset")) {
            // the device token `dev` stays (SetupLogic.RESET_KEYS)
            for (var i = 0; i < SetupLogic.RESET_KEYS.size(); i++) {
                Application.Storage.deleteValue(SetupLogic.RESET_KEYS[i]);
            }
        }
        Application.Storage.setValue("cmd", id);
        (Application.getApp() as RouteApp).onSettingsChanged();
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }
}
