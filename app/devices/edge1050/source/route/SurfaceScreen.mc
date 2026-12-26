import Toybox.Graphics;
import Toybox.Lang;

// The surface of the whole route, opened with a tap on the SURFACE block of Route (rule 21a): one strip with the shares, a row per
// category and BACK. All five categories always stand in the same order (Surface: asphalt .. trail, unknown last), so each
// one keeps its place and the screen is also the legend of the colours. Pure drawing; layout numbers are in RouteLayout.
module SurfaceScreen {
    const TRACK = 0x1c1c1c;   // the empty part of a share bar

    // lbl = l23, sub = s22, num = n36
    function draw(dc as Dc, surf as Surface, lbl as Graphics.FontType, sub as Graphics.FontType, num as Graphics.FontType) as Void {
        var m = surf.lengths();
        var pct = Surface.percents(m);
        var total = surf.total();
        Gfx.text(dc, Gfx.SAFE_L, 62, lbl, "SURFACE", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, Gfx.SAFE_R, 62, sub, Fmt.km1(total) + " km", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        var x = Surface.shareWidths(m, 432);
        for (var i = 0; i < 5; i++) {
            Gfx.surfaceRect(dc, i, 24 + x[2 * i], 84, x[2 * i + 1], 30, 256);
        }
        Gfx.text(dc, Gfx.SAFE_L, 157, sub, "SMOOTH TO ROUGH", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 352, 157, sub, "LENGTH", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        Gfx.text(dc, Gfx.SAFE_R, 157, sub, "SHARE", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        for (var i = 0; i < 5; i++) {
            row(dc, i, m[i], pct[i], total, lbl, sub, num);
        }
        back(dc, lbl);
    }

    // One category: its colour, name, km, share, and the share as a bar. Not on this route: grey text, the colour stays.
    function row(dc as Dc, i as Number, m as Number, pct as Number, total as Number, lbl as Graphics.FontType, sub as Graphics.FontType,
                 num as Graphics.FontType) as Void {
        var y = RouteLayout.surfRow(i);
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

    // BACK takes all the room that is left: easy to hit on the move.
    function back(dc as Dc, lbl as Graphics.FontType) as Void {
        var r = RouteLayout.surfBack();
        dc.setColor(Gfx.SUBTLE, Gfx.BG);
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(r[0], r[1], r[2], r[3], RouteLayout.PILL_R);
        dc.setPenWidth(1);
        var x = 240 - (26 + Gfx.textW(dc, "BACK", lbl)) / 2;
        var c = r[1] + r[3] / 2;
        dc.setColor(Gfx.LABEL, Gfx.BG);
        dc.fillPolygon([[x, c], [x + 14, c - 9], [x + 14, c + 9]] as Array<Graphics.Point2D>);
        Gfx.text(dc, x + 26, c + 8, lbl, "BACK", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
    }
}
