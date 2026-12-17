import Toybox.Graphics;
import Toybox.Lang;

// The top line of all three Route-field screens and the way between them: on ROUTE the outlined pill "N CLIMBS", on the climbs
// screens a tab bar. ALL of the navigation chrome is here, behind draw() and tap(), so it can be replaced without touching the
// screens (docs/spec-climbs.md). Buttons (also the pager pills) share button().
module ClimbHeader {
    // An outlined pill at (x, y), PILL_W x HDR_H, text centred; with arrow: a solid triangle in front of the text (-1 none, 0 up,
    // 1 down). on = false: dim, for a pager pill with nothing more that way.
    function button(dc as Dc, x as Number, y as Number, font as Graphics.FontType, label as String, arrow as Number,
                    on as Boolean) as Void {
        var w = RouteLayout.PILL_W;
        var h = RouteLayout.HDR_H;
        var line = on ? Gfx.SUBTLE : Gfx.OFF_LINE;
        var col = on ? Gfx.LABEL : Gfx.OFF_TEXT;
        dc.setColor(Gfx.BG, Gfx.BG);
        dc.fillRoundedRectangle(x, y, w, h, RouteLayout.PILL_R);   // black inside: the pill may sit on the profile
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

    // The top line. ROUTE: the pill "N CLIMBS". CLIMB / LIST: the tab bar ROUTE | n CLIMBS | #k (the whole road, all climbs, one
    // climb), the screen you are on filled. Segments are as wide as their text (+ 14 each side, at least 72); the widths are kept
    // in RouteLayout.tabWs for taps. Every climbs button (pill, tabs, pagers) uses tabFont = l19, so they all look the same.
    function draw(dc as Dc, font as Graphics.FontType, tabFont as Graphics.FontType, mode as Number, rc as RouteClimbs,
                  nav as ClimbNav) as Void {
        var n = rc.count();
        var all = n.format("%d") + ((n == 1) ? " CLIMB" : " CLIMBS");
        if (mode == ClimbNav.ROUTE) {
            button(dc, RouteLayout.PILL_X, RouteLayout.HDR_TOP, tabFont, all, -1, true);
            return;
        }
        var labels = ["ROUTE", all, "#" + (nav.tabIndex + 1).format("%d")] as Array<String>;
        var ws = RouteLayout.tabWs;
        var w = 0;
        for (var i = 0; i < 3; i++) {
            ws[i] = RouteLayout.tabSegW(Gfx.textW(dc, labels[i], tabFont));
            w += ws[i];
        }
        var x0 = RouteLayout.PILL_X;
        var y = RouteLayout.HDR_TOP;
        var h = RouteLayout.HDR_H;
        dc.setColor(Gfx.BG, Gfx.BG);
        dc.fillRoundedRectangle(x0, y, w, h, RouteLayout.PILL_R);
        dc.setColor(Gfx.SUBTLE, Gfx.BG);
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(x0, y, w, h, RouteLayout.PILL_R);
        dc.setPenWidth(1);
        var cur = RouteLayout.tabPos(mode);
        var sx = x0;
        for (var i = 0; i < 3; i++) {
            if (i == cur) {
                dc.setColor(Gfx.LABEL, Gfx.BG);
                dc.fillRoundedRectangle(sx + RouteLayout.TAB_INSET, y + RouteLayout.TAB_INSET, ws[i] - 2 * RouteLayout.TAB_INSET,
                                        h - 2 * RouteLayout.TAB_INSET - 1, RouteLayout.TAB_R);   // -1: the 2 px outline sits half a pixel high, so the fill keeps 2 px to it on both sides
            }
            Gfx.text(dc, sx + ws[i] / 2, y + RouteLayout.PILL_TEXT_S, tabFont, labels[i], (i == cur) ? Gfx.BG : Gfx.LABEL, Graphics.TEXT_JUSTIFY_CENTER);
            sx += ws[i];
        }
    }

    // A tap at (x, y) on the screen `mode`: the screen to go to (ClimbNav.ROUTE / CLIMB / LIST / OPEN), -1 = not a header tap
    // (also a tap on the tab of the screen already shown).
    function tap(mode as Number, x as Number, y as Number) as Number {
        if (mode == ClimbNav.ROUTE) {
            return RouteLayout.pillHit(x, y) ? ClimbNav.OPEN : -1;
        }
        var t = RouteLayout.tabHit(x, y);
        return (t < 0 || t == RouteLayout.tabPos(mode)) ? -1 : RouteLayout.tabMode(t);
    }
}
