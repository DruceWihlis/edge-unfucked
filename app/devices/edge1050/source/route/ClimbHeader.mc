import Toybox.Graphics;
import Toybox.Lang;

// The top line of all three Route-field screens and the way between them: the tab bar. ALL of the navigation chrome is here,
// behind draw() and tap(), so it can be replaced without touching the screens (docs/spec-climbs.md). The pager pills use button().
module ClimbHeader {
    // An outlined pill (a pager) at (x, y), PILL_W x HDR_H, text centred; with arrow: a solid triangle in front of the text (-1 none, 0 up,
    // 1 down). on = false: dim, for a pager pill with nothing more that way.
    function button(dc as Dc, x as Number, y as Number, font as Graphics.FontType, label as String, arrow as Number,
                    on as Boolean) as Void {
        var w = RouteLayout.PILL_W;
        var h = RouteLayout.HDR_H;
        var line = on ? Gfx.SUBTLE : Gfx.OFF_LINE;
        var col = on ? Gfx.LABEL : Gfx.OFF_TEXT;
        dc.setColor(Gfx.BG, Gfx.BG);
        dc.fillRoundedRectangle(x, y, w, h, RouteLayout.PILL_R);   // background inside: the pill may sit on the profile
        dc.setColor(line, Gfx.BG);
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(x, y, w, h, RouteLayout.PILL_R);
        dc.setPenWidth(1);
        var tw = Gfx.textW(dc, label, font);
        var tri = (arrow >= 0) ? 12 + 8 : 0;
        var x0 = x + (w - tw - tri) / 2;
        if (arrow >= 0) {
            var cy = y + RouteLayout.HDR_H / 2;
            dc.setColor(col, Gfx.BG);
            if (arrow == 0) {
                dc.fillPolygon([[x0 + 6, cy - 5], [x0 + 12, cy + 5], [x0, cy + 5]] as Array<Graphics.Point2D>);
            } else {
                dc.fillPolygon([[x0, cy - 5], [x0 + 12, cy - 5], [x0 + 6, cy + 5]] as Array<Graphics.Point2D>);
            }
        }
        Gfx.text(dc, x0 + tri, y + RouteLayout.PILL_TEXT_S, font, label, col, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // The tab bar ROUTE | n CLIMBS | #k (the whole road, all climbs, one climb) on all three Route screens: always the same
    // three equal segments, the screen you are on filled (docs/spec-offroute-bar.md). Tabs are l23. off = off route: the first tab
    // says OFF ROUTE, filled yellow, or in yellow letters while another tab is open.
    function draw(dc as Dc, font as Graphics.FontType, mode as Number, rc as RouteClimbs, nav as ClimbNav,
                  off as Boolean) as Void {
        var n = rc.count();
        var labels = [off ? "OFF ROUTE" : "ROUTE", n.format("%d") + ((n == 1) ? " CLIMB" : " CLIMBS"), "#" + (nav.tabIndex + 1).format("%d")] as Array<String>;
        var x0 = RouteLayout.PILL_X;
        var y = RouteLayout.HDR_TOP;
        var h = RouteLayout.HDR_H;
        dc.setColor(Gfx.BG, Gfx.BG);
        dc.fillRoundedRectangle(x0, y, RouteLayout.TAB_W, h, RouteLayout.PILL_R);
        dc.setColor(Gfx.SUBTLE, Gfx.BG);
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(x0, y, RouteLayout.TAB_W, h, RouteLayout.PILL_R);
        dc.setPenWidth(1);
        var cur = RouteLayout.tabPos(mode);
        for (var i = 0; i < 3; i++) {
            var sx = x0 + i * RouteLayout.TAB_SEG;
            var c = (off && i == 0) ? Gfx.OFF : Gfx.LABEL;
            if (i == cur) {
                dc.setColor(c, Gfx.BG);
                dc.fillRoundedRectangle(sx + RouteLayout.TAB_INSET, y + RouteLayout.TAB_INSET, RouteLayout.TAB_SEG - 2 * RouteLayout.TAB_INSET,
                                        h - 2 * RouteLayout.TAB_INSET - 1, RouteLayout.TAB_R);   // -1: the 2 px outline sits half a pixel high, so the fill keeps 2 px to it on both sides
            }
            Gfx.text(dc, sx + RouteLayout.TAB_SEG / 2, y + RouteLayout.PILL_TEXT, font, labels[i], (i == cur) ? Gfx.BG : c, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    // A tap at (x, y) on the screen `mode`: the screen to go to (ClimbNav.ROUTE / CLIMB / LIST), -1 = not a header tap
    // (also a tap on the tab of the screen already shown).
    function tap(mode as Number, x as Number, y as Number) as Number {
        var t = RouteLayout.tabHit(x, y);
        return (t < 0 || t == RouteLayout.tabPos(mode)) ? -1 : RouteLayout.tabMode(t);
    }
}
