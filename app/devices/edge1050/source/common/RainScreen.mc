import Toybox.Graphics;
import Toybox.Lang;

// The RAIN screen, opened with a tap on the status row, and its miniature in the corner of that row. Pure drawing; the
// data is Rain, the positions RainLayout.
module RainScreen {
    const DRY = 0x4a4a4a;
    const CORNER_DRY = 0x5a5a5a;
    const UNKNOWN = 0x262626;      // corner: an hour without data
    const HATCH = 0x292929;        // screen: stripes of the N/A area; both stay neutral grey in 16 bit
    const HATCH_BG = 0x101010;

    // lbl = l23, sub = s22, num = n28, big = b40r; now = hours from local midnight
    function draw(dc as Dc, d as RainData or Null, now as Float, lbl as Graphics.FontType, sub as Graphics.FontType,
                  num as Graphics.FontType, big as Graphics.FontType) as Void {
        Gfx.text(dc, Gfx.SAFE_L, 62, lbl, "RAIN", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        if (d != null) {
            var s = (d.at - d.day) % 86400;
            s = (s < 0) ? s + 86400 : s;
            Gfx.text(dc, Gfx.SAFE_R, 62, sub, Fmt.hm(s / 3600.0) + " update", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        }
        var h = Rain.headline(d, now);
        Gfx.text(dc, Gfx.SAFE_L, 122, big, h[0], Gfx.FG, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, Gfx.SAFE_L, 154, sub, h[1], Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        var data = (d != null) ? d : new RainData(0, 0, false);   // no data: both days unknown
        for (var day = 0; day < 2; day++) {
            var y = (day == 0) ? RainLayout.TODAY_LABEL : RainLayout.TOMORROW_LABEL;
            var base = (day == 0) ? RainLayout.TODAY_BASE : RainLayout.TOMORROW_BASE;
            Gfx.text(dc, Gfx.SAFE_L, y, lbl, (day == 0) ? "TODAY" : "TOMORROW", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
            var r = Rain.rainIn(data, day * 24, day * 24 + 24);
            var t = data.exact ? ((r == 0) ? "dry" : ((r == 1) ? "mm per hour" : "")) : "";   // Garmin knows only some hours of a day
            Gfx.text(dc, Gfx.SAFE_R, y, sub, t, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
            bars(dc, data, day * 24, base, sub);
            hours(dc, data, day * 24, base, num);
            if (day == 0 && now >= 0.0 && now < 24.0) {   // before the numbers: their backing cuts the line
                nowLine(dc, RainLayout.X0 + (now * RainLayout.STEP).toNumber(), base - RainLayout.CHART_H - 4, base + 4);
            }
            if (data.exact) {
                numbers(dc, data, day * 24, base, num);
            }
        }
        BackButton.draw(dc, lbl);
    }

    // The bars of one day (hours off .. off + 23): one hatched "N/A" area per run of unknown hours.
    function bars(dc as Dc, d as RainData, off as Number, base as Number, sub as Graphics.FontType) as Void {
        var i = 0;
        while (i < 24) {
            var v = d.mm[off + i];
            var x = RainLayout.X0 + i * RainLayout.STEP;
            if (v == Rain.NONE) {
                var j = i;
                while (j < 24 && d.mm[off + j] == Rain.NONE) {
                    j++;
                }
                var x1 = RainLayout.X0 + j * RainLayout.STEP - ((j < 24) ? RainLayout.STEP - RainLayout.BAR_W : 0);
                hatch(dc, x, base - RainLayout.CHART_H, x1 - x, RainLayout.CHART_H, sub);
                i = j;
                continue;
            }
            var h = RainLayout.DRY_H;
            var c = DRY;
            if (Rain.wet(v)) {
                h = Rain.barH(v, RainLayout.CHART_H, 5);
                c = Gfx.RAIN[Rain.level(v)];
            }
            dc.setColor(c, Gfx.BG);
            dc.fillRectangle(x, base - h, RainLayout.BAR_W, h);
            i++;
        }
    }

    function hatch(dc as Dc, x as Number, y as Number, w as Number, h as Number, sub as Graphics.FontType) as Void {
        dc.setClip(x, y, w, h);
        dc.setColor(HATCH_BG, Gfx.BG);
        dc.fillRectangle(x, y, w, h);
        dc.setColor(HATCH, Gfx.BG);
        dc.setPenWidth(2);
        for (var s = x - h; s < x + w; s += 10) {
            dc.drawLine(s, y + h, s + h, y);
        }
        dc.setPenWidth(1);
        dc.clearClip();
        var tw = Gfx.textW(dc, "N/A", sub) / 2 + 9;
        if (w >= 2 * tw) {
            var c = x + w / 2;
            var m = y + h / 2;
            dc.setColor(HATCH_BG, Gfx.BG);
            dc.fillRectangle(c - tw, m - 15, 2 * tw, 30);
            Gfx.text(dc, c, m + 8, sub, "N/A", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    // Hour numbers every 3 h and the temperature of that hour under them.
    function hours(dc as Dc, d as RainData, off as Number, base as Number, num as Graphics.FontType) as Void {
        for (var h = 0; h <= 24; h += 3) {
            var x = RainLayout.X0 + h * RainLayout.STEP;
            var just = (h == 0) ? Graphics.TEXT_JUSTIFY_LEFT : ((h == 24) ? Graphics.TEXT_JUSTIFY_RIGHT : Graphics.TEXT_JUSTIFY_CENTER);
            Gfx.text(dc, x, base + RainLayout.HOUR_DY, num, h.format("%d"), Gfx.SUBTLE, just);
            if (h < 24 && d.temp[off + h] != Rain.NO_TEMP) {   // +5: the digits under the number, the ° hangs
                Gfx.text(dc, (h == 0) ? x : x + 5, base + RainLayout.TEMP_DY, num, d.temp[off + h].format("%d") + "°", Gfx.FG, just);
            }
        }
    }

    // The peak of each wet run above its bar, on black.
    function numbers(dc as Dc, d as RainData, off as Number, base as Number, num as Graphics.FontType) as Void {
        var pk = Rain.peaks(d.mm, off, off + 24);
        var right = RainLayout.X0;   // end of the number before
        var lastH = 0;
        for (var i = 0; i < pk.size(); i++) {
            var v = d.mm[pk[i]];
            var h = Rain.barH(v, RainLayout.CHART_H, 5);
            var s = Rain.mmText(v);
            var w = Gfx.textW(dc, s, num);
            var cx = RainLayout.peakX(pk[i] - off, w, RainLayout.sameRows(h, lastH) ? right : RainLayout.X0);
            if (cx < 0) {
                continue;
            }
            right = cx + (w + 1) / 2 + 3;
            lastH = h;
            dc.setColor(Gfx.BG, Gfx.BG);
            dc.fillRectangle(cx - w / 2 - 3, base - h - RainLayout.PEAK_BOX, w + 6, RainLayout.PEAK_BOX - 3);
            var l = Rain.level(v);
            Gfx.text(dc, cx, base - h - RainLayout.PEAK_DY, num, s, (l == Rain.LIGHT) ? Gfx.FG : Gfx.RAIN[l],
                     Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    // "Now": dashed like the rider line of Route (3 px, 8 on / 6 off), counted from the bottom.
    function nowLine(dc as Dc, x as Number, top as Number, end as Number) as Void {
        dc.setColor(Gfx.FG, Gfx.BG);
        for (var y = end - 8; y > top - 8; y -= 14) {
            var t = (y < top) ? top : y;
            if (y + 8 - t >= 3) {
                dc.fillRectangle(x - 1, t, 3, y + 8 - t);
            }
        }
    }

    // The corner of the status row: today's 24 hours, 3 px each.
    function corner(dc as Dc, d as RainData, now as Float) as Void {
        for (var i = 0; i < 24; i++) {
            var v = d.mm[i];
            var h = 3;
            var c = (v == Rain.NONE) ? UNKNOWN : CORNER_DRY;
            if (Rain.wet(v)) {
                h = Rain.barH(v, RainLayout.CORNER_H, 6);
                c = Gfx.RAIN[Rain.level(v)];
            }
            dc.setColor(c, Gfx.BG);
            dc.fillRectangle(RainLayout.CORNER_X + i * RainLayout.CORNER_STEP, Gfx.CLOCK_BASE - h, RainLayout.CORNER_STEP, h);
        }
        if (now >= 0.0 && now < 24.0) {
            nowLine(dc, RainLayout.CORNER_X + (now * RainLayout.CORNER_STEP).toNumber(), RainLayout.CORNER_TOP, RainLayout.CORNER_BOTTOM);
        }
    }
}
