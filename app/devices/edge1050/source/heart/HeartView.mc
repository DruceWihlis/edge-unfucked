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

    private const H_HEAD = 162;      // heart rate block: icon top .. note descender
    private const H_SPARK = 91;      // sparkline box
    private const H_ZONES = 222;     // TIME IN ZONES label + five bars
    private const H_VERDICT = 106;   // SO FAR THIS IS label, verdict, note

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
        // Four blocks with equal black gaps (rule 11a): heart rate, graph, time in zones, ride type; ink extents of
        // the design (first ink row .. row after the last).
        var t = RouteLayout.spread(RouteLayout.FIELD_TOP - 1, RouteLayout.STATUS_TOP, [H_HEAD, H_SPARK, H_ZONES, H_VERDICT] as Array<Number>);
        drawHeader(dc, hr, cur, t[0]);
        drawSpark(dc, hr, t[1]);
        drawZones(dc, cur, t[2]);
        drawVerdict(dc, t[3]);
    }

    // On the line of HEART RATE, at the right.
    protected function drawOff(dc as Dc) as Void {
        Gfx.offBadge(dc, _fLbl, Gfx.SAFE_R - Gfx.OFF_W, RouteLayout.FIELD_TOP + 17);
    }

    // t = first ink row of the block (the heart icon). Rule 11b: label -> numeral top and numeral baseline -> note top
    // are both 16 px; the zone on the right keeps its place relative to the numeral.
    private function drawHeader(dc as Dc, hr as Number or Null, cur as Number, t as Number) as Void {
        if (_m.offRoute()) {   // only the title: the numbers are big enough to read on the stripes
            Gfx.plate(dc, 14, t - 3, Gfx.ICON_SIZE + Gfx.ICON_GAP + Gfx.textW(dc, "HEART RATE", _fLbl) + 20, 27);
        }
        Gfx.iconLabel(dc, 24, t - 5, _fLbl, Gfx.ICON_HEART, "HEART RATE", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.value(dc, 24, t + 126, _fHr, (hr != null) ? hr.format("%d") : "--", _fUnit, "bpm", Gfx.FG, Gfx.LABEL, false, 0,
                  Graphics.TEXT_JUSTIFY_LEFT);
        if (cur >= 0) {
            var zc = Zones.COLORS[cur];
            Gfx.text(dc, 456, t + 95, _fZone, "Z" + (cur + 1).format("%d"), zc, Graphics.TEXT_JUSTIFY_RIGHT);
            Gfx.text(dc, 456, t + 121, _fLbl, Zones.NAMES[cur], zc, Graphics.TEXT_JUSTIFY_RIGHT);
        }
        Gfx.text(dc, 24, t + 158, _fSub, Zones.hrNote(_m.hrAvg(), _m.hrMax), Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // ---- sparkline 432x90 at (24, top): whole ride, coloured by zone, white dot at the end
    private function drawSpark(dc as Dc, hr as Number or Null, top as Number) as Void {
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
        for (var z = 0; z <= 5; z++) {   // the zone limits, also the lower and upper edge of the box
            var y = sy(b[z], lo, span, top);
            dc.drawLine(24, y, 456, y);
        }
        dc.setAntiAlias(true);
        dc.setPenWidth(4);
        var px = 0;
        var py = 0;
        for (var i = 0; i < total; i++) {
            var v = (i < n) ? _m.spark[i] : (last as Number);
            var x = (total > 1) ? 24 + i * 432 / (total - 1) : 456;
            var y = sy(v, lo, span, top);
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

    private function sy(v as Number, lo as Number, span as Number, top as Number) as Number {
        var d = v - lo;
        d = (d < 0) ? 0 : ((d > span) ? span : d);
        return top + 90 - d * 90 / span;
    }

    // ---- time in zones: Z5 .. Z1 rows
    private function drawZones(dc as Dc, cur as Number, t as Number) as Void {
        Gfx.text(dc, 24, t + 16, _fLbl, "TIME IN ZONES", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        var zt = _m.zoneMs;
        var longest = 1;
        for (var i = 0; i < 5; i++) {
            longest = (zt[i] > longest) ? zt[i] : longest;
        }
        for (var r = 0; r < 5; r++) {
            var z = 4 - r;
            var top = t + 25 + 40 * r;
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
    private function drawVerdict(dc as Dc, t as Number) as Void {
        var k = Zones.verdictKind(_m.zoneMs, _m.surges, _m.timerMs);
        Gfx.text(dc, 24, t + 16, _fLbl, "SO FAR THIS IS", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 24, t + 70, _fVerdict, Zones.verdictName(k), (k == Zones.V_NONE) ? 0x666666 : Gfx.FG,
                 Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 24, t + 102, _fSub, Zones.verdictWhy(k, _m.surges), Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
    }
}
