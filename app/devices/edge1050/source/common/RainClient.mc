import Toybox.Activity;
import Toybox.Application;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Weather;

// Keeps the model's rain data fresh: Open-Meteo from the foreground through the phone (at start, then hourly; after a
// failure in 2, 5, 15 min), Garmin's conditions while that is missing or old. Demo builds have no client.
(:nodemo)
class RainClient {
    private const URL = "https://api.open-meteo.com/v1/forecast";
    private var _m as RideModel;
    private var _flightAt as Number or Null = null;   // System.getTimer() of the request in flight
    private var _nextAt as Number or Null = null;     // ... and of the next one, null = at once
    private var _fails as Number = 0;
    private var _ticks as Number = 0;
    private var _wx as Boolean = false;               // Garmin's data is in use (logged once)

    function initialize(m as RideModel) {
        _m = m;
        try {
            _m.rain = Rain.restore(Application.Storage.getValue("rain"), Time.today().value());
        } catch (e) {
        }
    }

    // Once per second.
    function tick(info as Activity.Info) as Void {
        try {
            var day0 = Time.today().value();
            var d = _m.rain;
            if (d != null && d.day != day0) {
                _m.rain = Rain.onDay(d, day0);
                _ticks = 0;
            }
            var ms = System.getTimer();
            var f = _flightAt;
            if (f != null && ms - f >= Rain.GIVE_UP_MS) {
                failed(null);
            }
            if (_ticks % 60 == 0 && Rain.wantsFallback(_m.rain, Time.now().value())) {
                fallback(day0);
            }
            _ticks++;
            var next = _nextAt;
            if (_flightAt == null && (next == null || ms - next >= 0) && System.getDeviceSettings().phoneConnected) {
                ask(info);
            }
        } catch (e) {
        }
    }

    private function ask(info as Activity.Info) as Void {
        var p = position(info);
        if (p == null) {
            return;
        }
        _flightAt = System.getTimer();
        try {
            Communications.makeWebRequest(URL,
                {"latitude" => p[0].format("%.2f"), "longitude" => p[1].format("%.2f"),   // about 1 km
                 "hourly" => "temperature_2m,precipitation", "timezone" => "auto", "timeformat" => "unixtime",
                 "forecast_days" => "3"},
                {:method => Communications.HTTP_REQUEST_METHOD_GET,
                 :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON},
                method(:onReply));
        } catch (e) {
            failed(null);
        }
    }

    // [lat, lon]: the current fix (kept for later), else the stored place.
    private function position(info as Activity.Info) as Array<Float> or Null {
        var loc = info.currentLocation;
        if (loc != null) {
            var deg = loc.toDegrees();
            var lat = deg[0].toFloat();
            var lon = deg[1].toFloat();
            if (!(lat == 0.0 && lon == 0.0) && lat >= -90.0 && lat <= 90.0) {
                Application.Storage.setValue("place", [lat, lon]);
                return [lat, lon] as Array<Float>;
            }
        }
        var sp = Application.Storage.getValue("place");
        if (sp instanceof Array && sp.size() >= 2 && Rain.num(sp[0]) && Rain.num(sp[1])) {
            return [(sp[0] as Numeric).toFloat(), (sp[1] as Numeric).toFloat()] as Array<Float>;
        }
        return null;
    }

    function onReply(code as Number, data as Dictionary or String or Null) as Void {
        try {
            var d = (code == 200) ? Rain.parse(data, Time.today().value(), Time.now().value()) : null;
            if (d == null) {
                if (_flightAt != null) {   // (a request given up was counted already)
                    failed(code);
                }
                return;
            }
            _flightAt = null;
            _fails = 0;
            _nextAt = System.getTimer() + Rain.retryS(0) * 1000;
            _wx = false;
            keep(d);
            log("rain-ok", code);
        } catch (e) {
        }
    }

    private function failed(code as Number or Null) as Void {
        _flightAt = null;
        if (code == Communications.BLE_QUEUE_FULL) {
            _nextAt = System.getTimer() + 15000;
        } else {
            _fails++;
            _nextAt = System.getTimer() + Rain.retryS(_fails) * 1000;
        }
        log("rain-fail", code);
    }

    private function fallback(day0 as Number) as Void {
        var hf = Weather.getHourlyForecast();
        if (hf == null) {
            return;
        }
        var times = [] as Array;
        var conds = [] as Array;
        var temps = [] as Array;
        for (var i = 0; i < hf.size(); i++) {
            var t = hf[i].forecastTime;
            times.add((t != null) ? t.value() : null);
            conds.add(hf[i].condition);
            temps.add(hf[i].temperature);
        }
        var d = Rain.fromHourly(day0, Time.now().value(), times, conds, temps);
        if (d == null) {
            return;
        }
        Rain.keepEarlier(d, _m.rain);
        if (Rain.same(d, _m.rain)) {
            return;
        }
        keep(d);
        if (!_wx) {
            _wx = true;
            log("rain-wx", null);
        }
    }

    private function keep(d as RainData) as Void {
        _m.rain = d;
        try {
            Application.Storage.setValue("rain", Rain.serialize(d) as Application.Storage.ValueType);
        } catch (e) {
        }
    }

    // "EU t=<epoch> rain-ok|rain-fail|rain-wx code=<code|-> phone=<0|1>" (rule 33: never the position).
    private function log(ev as String, code as Number or Null) as Void {
        System.println("EU t=" + Time.now().value() + " " + ev + " code=" + ((code != null) ? code.format("%d") : "-") + " phone="
                       + (System.getDeviceSettings().phoneConnected ? "1" : "0"));
    }
}
