import Toybox.AntPlus;
import Toybox.Lang;

// What the screen shows, filled by VariaLink (or by the fake one of the demo build).
class VariaState {
    var network as Number = -1;                            // LIGHT_NETWORK_STATE_*, -1 = no access
    var lights as Number = 0;                              // lights in the network
    var type as Number = -1;                               // LIGHT_TYPE_*, -1 = no light
    var mode as Number = -1;                               // LIGHT_MODE_*, -1 = unknown
    var modes as Array<Number> = [] as Array<Number>;      // what the light says it can do
    var battery as Number = -1;                            // BATT_STATUS_*, -1 = nothing received
    var volts as Float = -1.0;
    var hours as Float = -1.0;                             // operating time
    var product as String = "";                            // "maker 1 · product 1234"
    var radar as Number = -1;                              // DEVICE_STATE_*, -1 = no access
    var cars as Array<String> = [] as Array<String>;       // one line per vehicle
    var error as String = "";                              // the last exception
}

(:nodemo)
class VariaLink {
    var s as VariaState = new VariaState();
    private var _net as AntPlus.LightNetwork or Null = null;
    private var _radar as AntPlus.BikeRadar or Null = null;
    private var _light as AntPlus.BikeLight or Null = null;

    function initialize() {
        try {
            _net = new AntPlus.LightNetwork(null);
        } catch (e) {
            s.error = "light: " + e.getErrorMessage();
        }
        try {
            _radar = new AntPlus.BikeRadar(null);
        } catch (e) {
            s.error = "radar: " + e.getErrorMessage();
        }
    }

    // Once per second.
    function poll() as Void {
        try {
            pollLight();
        } catch (e) {
            s.error = "light: " + e.getErrorMessage();
        }
        try {
            pollRadar();
        } catch (e) {
            s.error = "radar: " + e.getErrorMessage();
        }
    }

    private function pollLight() as Void {
        var net = _net;
        if (net == null) {
            return;
        }
        s.network = net.getNetworkState() as Number;
        var list = net.getBikeLights() as Array?;
        var l = null;
        s.lights = (list != null) ? list.size() : 0;
        if (list != null) {
            for (var i = 0; i < list.size(); i++) {   // the tail light, else the first one
                var x = list[i] as AntPlus.BikeLight;
                if (l == null || x.type == AntPlus.LIGHT_TYPE_TAILLIGHT) {
                    l = x;
                }
            }
        }
        _light = l;
        if (l == null) {
            s.type = -1;
            s.mode = -1;
            s.modes = [] as Array<Number>;
            s.battery = -1;
            s.product = "";
            return;
        }
        s.type = l.type as Number;
        s.mode = l.mode as Number;
        var m = l.getCapableModes();
        s.modes = (m != null) ? m as Array<Number> : [] as Array<Number>;
        var id = l.identifier;
        if (id == null) {
            return;
        }
        var b = net.getBatteryStatus(id);
        if (b != null) {
            var st = b.batteryStatus;
            var v = b.batteryVoltage;
            var t = b.operatingTime;
            s.battery = (st != null) ? st as Number : -1;
            s.volts = (v != null) ? v : -1.0;
            s.hours = (t != null) ? t / 3600.0 : -1.0;
        }
        var mi = net.getManufacturerInfo(id);
        if (mi != null) {
            s.product = "maker " + mi.manufacturerId + " · model " + mi.modelNumber;
        }
    }

    private function pollRadar() as Void {
        var r = _radar;
        if (r == null) {
            return;
        }
        var d = r.getDeviceState();
        var st = (d != null) ? d.state : null;
        s.radar = (st != null) ? st as Number : -1;
        var c = [] as Array<String>;
        var t = r.getRadarInfo() as Array<AntPlus.RadarTarget>?;
        if (t != null) {
            for (var i = 0; i < t.size(); i++) {
                if (t[i].threat != AntPlus.THREAT_LEVEL_NO_THREAT) {
                    c.add(VariaText.car(t[i].range, t[i].speed, t[i].threat as Number, t[i].threatSide as Number));
                }
            }
        }
        s.cars = c;
    }

    // "" = sent, else what went wrong.
    function setMode(m as Number) as String {
        var l = _light;
        if (l == null) {
            return "no light";
        }
        try {
            l.setMode(m as AntPlus.LightMode);
        } catch (e) {
            return "" + e.getErrorMessage();
        }
        return "";
    }

    // The Edge decides again (its own light settings).
    function giveBack() as String {
        var net = _net;
        if (net == null) {
            return "no light";
        }
        try {
            net.restoreTaillightsNetworkModeControl();
        } catch (e) {
            return "" + e.getErrorMessage();
        }
        return "";
    }
}

// Demo build: a made-up light, only to see the screen. NOT what a real Varia answers.
(:demo)
class VariaLink {
    var s as VariaState = new VariaState();

    function initialize() {
        s.network = 2;
        s.lights = 1;
        s.type = 2;
        s.mode = 7;
        s.modes = [0, 4, 5, 6, 7, 63] as Array<Number>;
        s.battery = 2;
        s.volts = 3.9;
        s.hours = 5.2;
        s.product = "maker 1 · model 1234";
        s.radar = 3;
        s.cars = [VariaText.car(83.0, 9.0, 1, 0), VariaText.car(120.0, 0.0, 2, 2)] as Array<String>;
    }

    function poll() as Void {}

    function setMode(m as Number) as String {
        s.mode = m;
        return "";
    }

    function giveBack() as String {
        return "";
    }
}
