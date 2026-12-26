import Toybox.Graphics;
import Toybox.Lang;

// BACK of the overlay screens (SURFACE, RAIN): one place, one look (RouteLayout.surfBack).
module BackButton {
    // It takes all the room that is left: easy to hit on the move. lbl = l23
    function draw(dc as Dc, lbl as Graphics.FontType) as Void {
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
