import Toybox.Graphics;
import Toybox.Lang;

// The surface of the whole route, opened with a tap on the SURFACE block of Route (rule 21a): the road from start to finish with the
// rider on it, a row per category (smooth to rough, always the same order, all five, so the screen is also the legend of the colours) and BACK. Pure
// drawing; layout numbers are in RouteLayout.
module SurfaceScreen {
    const TRACK = 0x1c1c1c;   // the empty part of a share bar

    // lbl = l23, sub = s22, num = n36
    function draw(dc as Dc, surf as Surface, pos as Number, lbl as Graphics.FontType, sub as Graphics.FontType, num as Graphics.FontType,
                  off as Boolean) as Void {
        var m = surf.lengths();
        var pct = Surface.percents(m);
        var total = surf.total();
        var km = Fmt.km1(total) + " km";
        if (off) {   // both stand on the stripes
            var kw = Gfx.textW(dc, km, sub);
            Gfx.labelPlate(dc, Gfx.SAFE_L, 43, Gfx.textW(dc, "SURFACE", lbl));
            Gfx.labelPlate(dc, Gfx.SAFE_R - kw, 43, kw);
        }
        Gfx.text(dc, Gfx.SAFE_L, 43, lbl, "SURFACE", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, Gfx.SAFE_R, 43, sub, km, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        var pc = surf.pieces(0, total, 432);
        for (var i = 0; i < pc.size(); i++) {
            Gfx.surfaceRect(dc, pc[i][0], 24 + pc[i][1], 65, pc[i][2] - pc[i][1], 30, 256);
        }
        if (pos > 0 && total > 0) {   // the rider, dashed like on Route
            var px = 24 + 432 * ((pos < total) ? pos : total) / total;
            Gfx.dashes(dc, px, 55, 105, Gfx.FG);   // 10 px past the 30 px strip, above and below alike
        }
        Gfx.text(dc, Gfx.SAFE_L, 138, sub, "SMOOTH TO ROUGH", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 352, 138, sub, "LENGTH", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        Gfx.text(dc, Gfx.SAFE_R, 138, sub, "SHARE", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        for (var i = 0; i < 5; i++) {
            row(dc, i, RouteLayout.surfRow(i), m[i], pct[i], total, lbl, sub, num);
        }
        BackButton.draw(dc, lbl);
    }

    // One category: its colour, name, km, share, and the share as a bar. Not on this route: grey text, the colour stays.
    function row(dc as Dc, i as Number, y as Number, m as Number, pct as Number, total as Number, lbl as Graphics.FontType, sub as Graphics.FontType,
                 num as Graphics.FontType) as Void {
        var base = y + 24;
        var col = (m > 0) ? Gfx.FG : Gfx.SUBTLE;
        Gfx.surfaceRect(dc, i, 24, y, 42, 42, 256);
        dc.setColor(Gfx.BG, Gfx.BG);   // round corners, the hatched one too
        dc.setPenWidth(4);
        dc.drawRoundedRectangle(22, y - 2, 46, 46, 8);
        dc.setPenWidth(1);
        Gfx.text(dc, 82, base, lbl, Surface.NAMES[i].toUpper(), col, Graphics.TEXT_JUSTIFY_LEFT);
        if (m > 0) {
            Gfx.text(dc, 352, base, sub, "km", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
            Gfx.text(dc, 348 - Gfx.textW(dc, "km", sub), base, num, Fmt.km1(m), col, Graphics.TEXT_JUSTIFY_RIGHT);
        }
        Gfx.text(dc, Gfx.SAFE_R, base, sub, "%", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        var x = Gfx.SAFE_R - 4 - Gfx.textW(dc, "%", sub);
        var low = m > 0 && pct == 0;   // there is some, but under 1 %
        var s = low ? "1" : pct.format("%d");
        Gfx.text(dc, x, base, num, s, col, Graphics.TEXT_JUSTIFY_RIGHT);
        if (low) {   // n36 has no "<"
            x -= Gfx.textW(dc, s, num) + 5;
            dc.setPenWidth(3);
            dc.drawLine(x, base - 20, x - 10, base - 13);
            dc.drawLine(x - 10, base - 13, x, base - 6);
            dc.setPenWidth(1);
        }
        dc.setColor(TRACK, Gfx.BG);
        dc.fillRectangle(82, y + 34, 374, 8);
        if (m > 0) {
            var w = (374.0 * m / total + 0.5).toNumber();
            Gfx.surfaceRect(dc, i, 82, y + 34, (w < 4) ? 4 : ((w > 374) ? 374 : w), 8, 256);
        }
    }
}
