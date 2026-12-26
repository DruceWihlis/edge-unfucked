import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// One raw page: everything the light and the radar report, then a button per mode the light says it can do.
class VariaView extends WatchUi.DataField {
    private const GRID_Y = 404;
    private const CELL_W = 210;
    private const CELL_H = 60;
    private const STEP = 72;          // five rows of two end at y 752
    private const MAX = 9;            // modes with a button; the tenth is EDGE DECIDES

    private var _l as VariaLink;
    private var _lbl as Graphics.FontType = Graphics.FONT_XTINY;
    private var _sub as Graphics.FontType = Graphics.FONT_XTINY;
    private var _asked as String = "";
    private var _log as String = "";

    function initialize() {
        DataField.initialize();
        _l = new VariaLink();
    }

    function onLayout(dc as Dc) as Void {
        _lbl = WatchUi.loadResource(Rez.Fonts.l23) as Graphics.FontType;
        _sub = WatchUi.loadResource(Rez.Fonts.s22) as Graphics.FontType;
    }

    function compute(info as Activity.Info) as Void {
        _l.poll();
        var s = _l.s;
        var line = "net=" + s.network + " lights=" + s.lights + " type=" + s.type + " mode=" + s.mode + " modes=" + s.modes + " batt=" + s.battery
                   + " radar=" + s.radar + " cars=" + s.cars.size() + " " + s.product + " " + s.error;
        if (!line.equals(_log)) {   // one line per change: LOGS/<name of the prg>.TXT on the Edge, when that file exists
            _log = line;
            System.println("VARIA " + line + " volts=" + s.volts + " hours=" + s.hours);
        }
    }

    private function shown() as Number {
        var n = _l.s.modes.size();
        return (n > MAX) ? MAX : n;
    }

    function onTapAt(x as Number, y as Number) as Boolean {
        var s = _l.s;
        if (s.type < 0) {
            return false;
        }
        for (var i = 0; i <= shown(); i++) {
            var bx = 24 + (i % 2) * (CELL_W + 12);
            var by = GRID_Y + (i / 2) * STEP;
            if (x >= bx - 6 && x < bx + CELL_W + 6 && y >= by - 6 && y < by + CELL_H + 6) {
                var last = i == shown();
                var err = last ? _l.giveBack() : _l.setMode(s.modes[i]);
                _asked = (last ? "asked: Edge decides" : "asked: " + s.modes[i] + " " + VariaText.mode(s.modes[i]))
                         + ((err.length() > 0) ? " · " + err : "");
                System.println("VARIA " + _asked);
                WatchUi.requestUpdate();
                return true;
            }
        }
        return false;
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Gfx.BG, Gfx.BG);
        dc.clear();
        dc.setAntiAlias(true);
        var s = _l.s;
        row(dc, 62, "NETWORK", VariaText.network(s.network) + " · " + s.lights + ((s.lights == 1) ? " light" : " lights"));
        row(dc, 98, "LIGHT", VariaText.light(s.type));
        row(dc, 134, "MODE", (s.mode >= 0) ? s.mode + " " + VariaText.mode(s.mode) : "--");
        row(dc, 170, "BATTERY", VariaText.battery(s.battery) + ((s.volts > 0) ? " · " + s.volts.format("%.2f") + " V" : "")
                                + ((s.hours >= 0) ? " · " + s.hours.format("%.1f") + " h on" : ""));
        row(dc, 206, "DEVICE", (s.product.length() > 0) ? s.product : "--");
        row(dc, 242, "RADAR", VariaText.device(s.radar) + " · " + s.cars.size() + ((s.cars.size() == 1) ? " car" : " cars"));
        for (var i = 0; i < s.cars.size() && i < 2; i++) {
            Gfx.text(dc, Gfx.SAFE_R, 274 + i * 28, _sub, s.cars[i], Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        }
        if (s.error.length() > 0) {
            Gfx.text(dc, Gfx.SAFE_L, 342, _sub, s.error, Gfx.HEADWIND, Graphics.TEXT_JUSTIFY_LEFT);
        }
        Gfx.text(dc, Gfx.SAFE_L, 380, _sub, (_asked.length() > 0) ? _asked : "tap a mode", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        if (s.type < 0) {
            Gfx.text(dc, 240, 560, _lbl, "no light yet", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        for (var i = 0; i < shown(); i++) {
            button(dc, i, s.modes[i] + " " + VariaText.mode(s.modes[i]), s.modes[i] == s.mode);
        }
        button(dc, shown(), "EDGE DECIDES", false);
    }

    private function row(dc as Dc, y as Number, name as String, value as String) as Void {
        Gfx.text(dc, Gfx.SAFE_L, y, _lbl, name, Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, Gfx.SAFE_R, y, _lbl, value, Gfx.FG, Graphics.TEXT_JUSTIFY_RIGHT);
    }

    private function button(dc as Dc, i as Number, s as String, on as Boolean) as Void {
        var x = 24 + (i % 2) * (CELL_W + 12);
        var y = GRID_Y + (i / 2) * STEP;
        dc.setPenWidth(2);
        dc.setColor(on ? Gfx.LABEL : Gfx.SUBTLE, Gfx.BG);
        if (on) {
            dc.fillRoundedRectangle(x, y, CELL_W, CELL_H, 8);
        } else {
            dc.drawRoundedRectangle(x, y, CELL_W, CELL_H, 8);
        }
        dc.setPenWidth(1);
        Gfx.text(dc, x + CELL_W / 2, y + CELL_H / 2 + 8, _lbl, s, on ? Gfx.BG : Gfx.LABEL, Graphics.TEXT_JUSTIFY_CENTER);
    }
}
