import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// On-device settings of the Route field (AppBase.getSettingsView, API 3.2.0): a native Menu2 with the two on/off
// settings. Needed because the Garmin Connect phone app cannot configure sideloaded apps.
class RouteSettingsMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => "Settings"});
        addItem(new WatchUi.ToggleMenuItem(Application.loadResource(Rez.Strings.ShowRidingTitle) as String, null,
                                           "showRiding", RouteSettingsMenu.flag("showRiding"), null));
        addItem(new WatchUi.ToggleMenuItem(Application.loadResource(Rez.Strings.ShowDaylightTitle) as String, null,
                                           "showDaylight", RouteSettingsMenu.flag("showDaylight"), null));
    }

    // Anything that is not a Boolean counts as on (same rule as RouteView).
    static function flag(key as String) as Boolean {
        var v = true;
        try {
            v = Application.Properties.getValue(key);
        } catch (e) {
            v = true;
        }
        return !(v instanceof Boolean) || v;
    }
}

class RouteSettingsDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    // Store the new value and apply it at once, the same path as a change from the phone.
    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (item instanceof WatchUi.ToggleMenuItem && id instanceof String) {
            Application.Properties.setValue(id, item.isEnabled());
            (Application.getApp() as RouteApp).onSettingsChanged();
        }
    }
}
