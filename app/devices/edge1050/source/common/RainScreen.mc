import Toybox.Graphics;
import Toybox.Lang;

// The RAIN screen, opened with a tap on the status row or on the RAIN block of Daylight. Pure drawing; the data is Rain,
// the positions RainLayout.
module RainScreen {
    const DRY = 0x4a4a4a;
    const TICK = 0x5a5a5a;
    const HATCH = 0x292929;        // screen: stripes of the N/A area; both stay neutral grey in 16 bit
    const HATCH_BG = 0x101010;

    // lbl = l23, sub = s22, num = n28; now = hours from local midnight. Per day: label, temperature range, the one fact at
    // the right, the chart.
    function draw(dc as Dc, d as RainData or Null, now as Float, lbl as Graphics.FontType, sub as Graphics.FontType,
                  num as Graphics.FontType, off as Boolean, today as Array<Number or Null>) as Void {
        var data = (d != null) ? d : new RainData(0, 0, false);   // no data: both days unknown
        for (var day = 0; day < 2; day++) {
            var y = (day == 0) ? RainLayout.TODAY_LABEL : RainLayout.TOMORROW_LABEL;
            var base = (day == 0) ? RainLayout.TODAY_BASE : RainLayout.TOMORROW_BASE;
            var name = (day == 0) ? "TODAY" : "TOMORROW";
            var lo = today[0];
            var hi = today[1];
            var temp = (day == 1) ? Rain.tempRange(d, 24) : ((lo != null && hi != null) ? Rain.rangeText(lo, hi) : "");
            var tempX = Gfx.SAFE_L + Gfx.textW(dc, name, lbl) + RainLayout.TEMP_GAP;
            var fact = (day == 0) ? Rain.todayFact(d, now) : Rain.tomorrowFact(d);
            if (off && day == 0) {   // only today's row lies on the stripes
                Gfx.plate(dc, Gfx.SAFE_L - 10, y - 23, tempX + Gfx.textW(dc, temp, num) - Gfx.SAFE_L + 20, 33);
                var w = Gfx.textW(dc, fact[0], sub);
                Gfx.plate(dc, Gfx.SAFE_R - w - 8, y - 20, w + 16, 29);
            }
            Gfx.text(dc, Gfx.SAFE_L, y, lbl, name, Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
            Gfx.text(dc, tempX, y + 1, num, temp, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
            Gfx.text(dc, Gfx.SAFE_R, y, sub, fact[0], fact[1] ? Gfx.DIST : Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
            bars(dc, data, day * 24, base, sub);
            axis(dc, base, num);
            if (day == 0 && now >= 0.0 && now < 24.0) {   // before the numbers: their backing cuts the line
                Gfx.dashes(dc, RainLayout.X0 + (now * RainLayout.STEP).toNumber(), base - RainLayout.CHART_H - 9, base + 9, Gfx.FG);
            }
            if (data.exact) {
                numbers(dc, data, day * 24, base, num, sub, off && day == 0);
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
                h = Rain.barH(v, RainLayout.CHART_H, RainLayout.BAR_MIN);
                c = Gfx.RAIN[Rain.level(v)];
            }
            dc.setColor(c, Gfx.BG);
            dc.fillRectangle(x, base - h, RainLayout.BAR_W, h);
            i++;
        }
    }

    // sub = null: no "N/A" (the low bar of Daylight)
    function hatch(dc as Dc, x as Number, y as Number, w as Number, h as Number, sub as Graphics.FontType or Null) as Void {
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
        if (sub == null) {
            return;
        }
        var tw = Gfx.textW(dc, "N/A", sub) / 2 + 9;
        if (w >= 2 * tw) {
            var c = x + w / 2;
            var m = y + h / 2;
            dc.setColor(HATCH_BG, Gfx.BG);
            dc.fillRectangle(c - tw, m - 15, 2 * tw, 30);
            Gfx.text(dc, c, m + 8, sub, "N/A", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    // Small ticks at 6, 12 and 18 h under the base and three hour labels.
    function axis(dc as Dc, base as Number, num as Graphics.FontType) as Void {
        dc.setColor(TICK, Gfx.BG);
        for (var h = 6; h < 24; h += 6) {
            dc.fillRectangle(RainLayout.X0 + h * RainLayout.STEP - 2, base + 3, 2, 7);
        }
        var y = base + RainLayout.HOUR_DY;
        Gfx.text(dc, Gfx.SAFE_L, y, num, "00:00", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, 240, y, num, "12:00", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
        Gfx.text(dc, Gfx.SAFE_R, y, num, "24:00", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
    }

    // The peaks of the wet runs above their bars, on black (RainLayout.peakXs picks which); the highest of the day says the unit.
    function numbers(dc as Dc, d as RainData, off as Number, base as Number, num as Graphics.FontType, sub as Graphics.FontType,
                     striped as Boolean) as Void {
        var pk = Rain.peaks(d.mm, off, off + 24);
        var top = 0;
        for (var i = 1; i < pk.size(); i++) {
            top = (d.mm[pk[i]] > d.mm[pk[top]]) ? i : top;
        }
        var hours = new [pk.size()] as Array<Number>;
        var mm = new [pk.size()] as Array<Number>;
        var wide = new [pk.size()] as Array<Number>;
        for (var i = 0; i < pk.size(); i++) {
            hours[i] = pk[i] - off;
            mm[i] = d.mm[pk[i]];
            wide[i] = Gfx.textW(dc, Rain.mmText(mm[i]), num) + ((i == top) ? 4 + Gfx.textW(dc, "mm", sub) : 0);
        }
        var xs = RainLayout.peakXs(hours, mm, wide);
        for (var i = 0; i < pk.size(); i++) {
            var cx = xs[i];
            if (cx < 0) {
                continue;
            }
            var v = mm[i];
            var h = Rain.barH(v, RainLayout.CHART_H, RainLayout.BAR_MIN);
            var s = Rain.mmText(v);
            var w = wide[i];
            var nw = Gfx.textW(dc, s, num);
            if (striped) {   // a roomier plate on the off route stripes
                Gfx.plate(dc, cx - w / 2 - 6, base - h - RainLayout.PEAK_BOX - 2, w + 12, RainLayout.PEAK_BOX);
            } else {
                dc.setColor(Gfx.BG, Gfx.BG);
                dc.fillRectangle(cx - w / 2 - 3, base - h - RainLayout.PEAK_BOX, w + 6, RainLayout.PEAK_BOX - 3);
            }
            var l = Rain.level(v);
            var x = cx - w / 2;
            Gfx.text(dc, x, base - h - RainLayout.PEAK_DY, num, s, (l == Rain.LIGHT) ? Gfx.FG : Gfx.RAIN[l],
                     Graphics.TEXT_JUSTIFY_LEFT);
            if (i == top) {
                Gfx.text(dc, x + nw + 4, base - h - RainLayout.PEAK_DY, sub, "mm", (l == Rain.LIGHT) ? Gfx.FG : Gfx.RAIN[l], Graphics.TEXT_JUSTIFY_LEFT);
            }
        }
    }
}
