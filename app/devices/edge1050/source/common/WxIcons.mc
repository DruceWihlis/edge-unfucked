import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Weather icons for the bottom status row (pixels: device-specific, the weather logic lives in Wx).
module WxIcons {
    const CLOUD_C = 0xc8d0da;
    const RAIN_C = 0x33ccff;

    function cloud(dc as Dc, x as Number, y as Number) as Void {
        dc.setColor(CLOUD_C, Gfx.BG);
        dc.fillCircle(x + 9, y + 14, 6);
        dc.fillCircle(x + 16, y + 11, 8);
        dc.fillCircle(x + 21, y + 16, 5);
        dc.fillRoundedRectangle(x + 3, y + 15, 23, 7, 3);
    }

    // Condition icon in a 28x28 box at (x, y).
    function icon(dc as Dc, kind as Number, x as Number, y as Number) as Void {
        dc.setPenWidth(3);
        if (kind == Wx.SUN) {
            dc.setColor(Gfx.SUNNY, Gfx.BG);
            dc.fillCircle(x + 14, y + 14, 6);
            var r = [[14, 2, 14, 5], [14, 23, 14, 26], [2, 14, 5, 14], [23, 14, 26, 14],
                     [5, 5, 7, 7], [21, 21, 23, 23], [5, 23, 7, 21], [21, 7, 23, 5]] as Array<Array<Number>>;
            for (var i = 0; i < r.size(); i++) {
                dc.drawLine(x + r[i][0], y + r[i][1], x + r[i][2], y + r[i][3]);
            }
        } else if (kind == Wx.PARTLY) {
            dc.setColor(Gfx.SUNNY, Gfx.BG);
            dc.fillCircle(x + 9, y + 9, 6);
            cloud(dc, x + 1, y + 4);
        } else if (kind == Wx.RAIN || kind == Wx.SNOW) {
            cloud(dc, x, y - 4);
            if (kind == Wx.RAIN) {
                dc.setColor(RAIN_C, Gfx.BG);
                dc.drawLine(x + 8, y + 21, x + 6, y + 26);
                dc.drawLine(x + 14, y + 21, x + 12, y + 26);
                dc.drawLine(x + 20, y + 21, x + 18, y + 26);
            } else {
                dc.setColor(Gfx.FG, Gfx.BG);
                dc.fillCircle(x + 8, y + 23, 2);
                dc.fillCircle(x + 14, y + 25, 2);
                dc.fillCircle(x + 20, y + 23, 2);
            }
        } else {
            cloud(dc, x, y + 1);
        }
        dc.setPenWidth(1);
    }

    // Rain drop in a 24x24 box at (x, y).
    function drop(dc as Dc, x as Number, y as Number) as Void {
        dc.setColor(RAIN_C, Gfx.BG);
        dc.fillCircle(x + 12, y + 16, 6);
        dc.fillPolygon([[x + 12, y + 3], [x + 6, y + 15], [x + 18, y + 15]] as Array<Graphics.Point2D>);
    }

    // Wind arrow centred on (cx, cy): filled notched arrow pointing `deg` clockwise from up (about 24 x 27 px), or
    // a small ring when the direction is not known (deg < 0).
    function wind(dc as Dc, cx as Number, cy as Number, deg as Number, color as Number) as Void {
        dc.setColor(color, Gfx.BG);
        if (deg < 0) {
            dc.setPenWidth(3);
            dc.drawCircle(cx, cy, 7);
            dc.setPenWidth(1);
            return;
        }
        var a = deg * Math.PI / 180.0;
        var s = Math.sin(a);
        var c = Math.cos(a);
        var q = [[0, -15], [11, 12], [0, 6], [-11, 12]] as Array<Array<Number>>;
        var pt = [] as Array<Graphics.Point2D>;
        for (var i = 0; i < q.size(); i++) {
            pt.add([cx + Math.round(q[i][0] * c - q[i][1] * s).toNumber(),
                    cy + Math.round(q[i][0] * s + q[i][1] * c).toNumber()] as Graphics.Point2D);
        }
        // concave: two convex halves split along the axis
        dc.fillPolygon([pt[0], pt[1], pt[2]] as Array<Graphics.Point2D>);
        dc.fillPolygon([pt[0], pt[2], pt[3]] as Array<Graphics.Point2D>);
    }
}
