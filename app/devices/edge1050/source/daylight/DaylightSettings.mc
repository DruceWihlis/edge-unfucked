import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// On-device settings of the Daylight field: a native Menu2 with the four on/off settings, in screen order.
class DaylightSettingsMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => "Settings"});
        toggle(Rez.Strings.ShowSpeedTitle, "showSpeed");
        toggle(Rez.Strings.ShowRidingTimeTitle, "showRidingTime");
        toggle(Rez.Strings.ShowBatteryTitle, "showBattery");
        toggle(Rez.Strings.ShowPhoneTitle, "showPhone");
    }

    private function toggle(title as ResourceId, key as String) as Void {
        addItem(new WatchUi.ToggleMenuItem(Application.loadResource(title) as String, null, key, DaylightSettingsMenu.flag(key), null));
    }

    // Anything that is not a Boolean counts as on.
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

class DaylightSettingsDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    // Store the new value and apply it at once, the same path as a change from the phone.
    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (item instanceof WatchUi.ToggleMenuItem && id instanceof String) {
            Application.Properties.setValue(id, item.isEnabled());
            (Application.getApp() as DaylightApp).onSettingsChanged();
        }
    }
}
