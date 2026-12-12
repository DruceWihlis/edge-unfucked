import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Screen 2 "Edge Unfucked: Heart": heart rate + zone, whole-ride sparkline,
// time in zones, ride type so far.
class HeartView extends EpField {
    private var _fHr as Graphics.FontType = Graphics.FONT_XTINY;     // Barlow Condensed Bold 128
    private var _fZone as Graphics.FontType = Graphics.FONT_XTINY;   // 52
    private var _fTime as Graphics.FontType = Graphics.FONT_XTINY;   // 36
    private var _fVerdict as Graphics.FontType = Graphics.FONT_XTINY; // 60
    private var _fUnit as Graphics.FontType = Graphics.FONT_XTINY;   // 44

    function initialize() {
        EpField.initialize();
    }

    protected function loadFonts() as Void {
        EpField.loadFonts();
        _fHr = WatchUi.loadResource(Rez.Fonts.n128) as Graphics.FontType;
        _fZone = WatchUi.loadResource(Rez.Fonts.n52) as Graphics.FontType;
        _fTime = WatchUi.loadResource(Rez.Fonts.n36) as Graphics.FontType;
        _fVerdict = WatchUi.loadResource(Rez.Fonts.n60) as Graphics.FontType;
        _fUnit = WatchUi.loadResource(Rez.Fonts.u44) as Graphics.FontType;
    }

    protected function fallbackLabel() as String {
        return "HEART RATE";
    }

    protected function fallbackValue() as String {
        var h = _m.hr;
        return (h != null) ? h.format("%d") : "--";
    }

    protected function drawScreen(dc as Dc) as Void {
        var hr = _m.hr;
        var cur = (hr != null) ? Zones.zoneOf(hr, _m.bounds) : -1;
        drawHeader(dc, hr, cur);
        drawSpark(dc, hr);
        drawZones(dc, cur);
        drawVerdict(dc);
    }

    private function drawHeader(dc as Dc, hr as Number or Null, cur as Number) as Void {
        Gfx.iconLabel(dc, 24, 18, _fLbl, Gfx.ICON_HEART, "HEART RATE", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.value(dc, 24, 46 + 109, _fHr, (hr != null) ? hr.format("%d") : "--", _fUnit, "bpm", Gfx.FG, Gfx.LABEL, false, 0,
                  Graphics.TEXT_JUSTIFY_LEFT);
        if (cur >= 0) {
            var zc = Zones.COLORS[cur];
            Gfx.text(dc, 456, 80 + 44, _fZone, "Z" + (cur + 1).format("%d"), zc, Graphics.TEXT_JUSTIFY_RIGHT);
            Gfx.text(dc, 456, 127 + 23, _fLbl, Zones.NAMES[cur], zc, Graphics.TEXT_JUSTIFY_RIGHT);
        }
        // "avg 129 · max 184" with the numbers in white
        var base = 167 + 22;
        var avg = _m.hrAvg();
        var x = 24;
        var parts = ["avg ", (avg > 0) ? avg.format("%d") : "--", " · max ", (_m.hrMax > 0) ? _m.hrMax.format("%d") : "--"]
            as Array<String>;
        for (var i = 0; i < 4; i++) {
            Gfx.text(dc, x, base, _fSub, parts[i], (i % 2 == 0) ? Gfx.SUBTLE : Gfx.FG, Graphics.TEXT_JUSTIFY_LEFT);
            x += Gfx.textW(dc, parts[i], _fSub);
        }
    }

    // ---- sparkline 432x90 at (24, 232): whole ride, coloured by zone, white dot at the end
    private function drawSpark(dc as Dc, hr as Number or Null) as Void {
        var n = _m.sparkN;
        var last = hr;
        if (last == null && n > 0) {
            last = _m.spark[n - 1];
        }
        var total = n + ((last != null) ? 1 : 0);
        var b = _m.bounds;
        var lo = b[0];
        var span = b[5] - b[0];
        if (total < 1 || span <= 0) {
            return;
        }
        dc.setPenWidth(2);
        dc.setColor(0x222222, Gfx.BG);
        for (var z = 1; z <= 4; z++) {
            var y = sy(b[z], lo, span);
            dc.drawLine(24, y, 456, y);
        }
        dc.setAntiAlias(true);
        dc.setPenWidth(4);
        var px = 0;
        var py = 0;
        for (var i = 0; i < total; i++) {
            var v = (i < n) ? _m.spark[i] : (last as Number);
            var x = (total > 1) ? 24 + i * 432 / (total - 1) : 456;
            var y = sy(v, lo, span);
            if (i > 0) {
                dc.setColor(Zones.COLORS[Zones.zoneOf(_m.spark[i - 1], b)], Gfx.BG);
                dc.drawLine(px, py, x, y);
            }
            px = x;
            py = y;
        }
        dc.setPenWidth(1);
        dc.setColor(Gfx.FG, Gfx.BG);
        dc.fillCircle(px, py, 7);
    }

    private function sy(v as Number, lo as Number, span as Number) as Number {
        var d = v - lo;
        d = (d < 0) ? 0 : ((d > span) ? span : d);
        return 232 + 90 - d * 90 / span;
    }

    // ---- time in zones: Z5 .. Z1 rows
    private function drawZones(dc as Dc, cur as Number) as Void {
        Gfx.text(dc, 24, 362 + 23, _fLbl, "TIME IN ZONES", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        var zt = _m.zoneMs;
        var longest = 1;
        for (var i = 0; i < 5; i++) {
            longest = (zt[i] > longest) ? zt[i] : longest;
        }
        for (var r = 0; r < 5; r++) {
            var z = 4 - r;
            var top = 394 + 40 * r;
            var zc = Zones.COLORS[z];
            Gfx.text(dc, 24, top + 8 + 23, _fLbl, "Z" + (z + 1).format("%d"), zc, Graphics.TEXT_JUSTIFY_LEFT);
            dc.setColor(0x161616, Gfx.BG);
            dc.fillRoundedRectangle(88, top + 9, 264, 26, 5);
            var bw = (zt[z] * 264.0 / longest + 0.5).toNumber();
            bw = (bw < 4) ? 4 : bw;
            if (z == cur) {
                dc.setColor(Gfx.FG, Gfx.BG);
                dc.fillRoundedRectangle(88 - 3, top + 9 - 3, bw + 6, 32, 8);
            }
            dc.setColor(zc, Gfx.BG);
            dc.fillRoundedRectangle(88, top + 9, bw, 26, 5);
            var min = (zt[z] + 30000) / 60000;
            Gfx.text(dc, 456, top + 6 + 31, _fTime, (min > 0) ? Fmt.durTxtMin(min) : "—", Gfx.FG,
                     Graphics.TEXT_JUSTIFY_RIGHT);
        }
    }

    // ---- ride type so far
    private function drawVerdict(dc as Dc) as Void {
        var k = Zones.verdictKind(_m.zoneMs, _m.surges, _m.timerMs);
        Gfx.text(dc, 24, 608 + 22, _fSub, "So far this is", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 24, 638 + 51, _fVerdict, Zones.verdictName(k), (k == Zones.V_NONE) ? 0x666666 : Gfx.FG,
                 Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 24, 690 + 22, _fSub, Zones.verdictWhy(k, _m.surges), Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
    }
}
