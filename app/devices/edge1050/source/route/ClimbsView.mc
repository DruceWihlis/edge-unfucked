import Toybox.Graphics;
import Toybox.Lang;

// The bodies of the two climbs screens (the header is ClimbHeader): one climb (profile of its grades, TO TOP / GAIN LEFT) and
// the list of all climbs (whole-route strip, table, pager). Pure drawing from RouteClimbs + the position; layout numbers
// are in RouteLayout. Colour = grade, same thresholds as the route profile (ClimbNav.gradeIdx), a whole climb
// by ClimbNav.climbIdx; done = Gfx.PAST / grey.
class ClimbsView {
    var tab as Graphics.FontType = Graphics.FONT_XTINY;   // l19, the font of the pagers (set by RouteView)
    private var _lbl as Graphics.FontType;   // l23
    private var _sub as Graphics.FontType;   // s22
    private var _num as Graphics.FontType;   // n36: the digits of the list rows
    private var _big as Graphics.FontType;   // n108 / n84 / n72
    private var _mid as Graphics.FontType;
    private var _time as Graphics.FontType;
    private var _unit as Graphics.FontType;  // u44
    private var _range as Graphics.FontType; // n28: the grades inside the GRADE strip
    private var _live as Boolean = true;   // the climb drawn last is the one being ridden (set by drawClimb)
    private var _tops as Array<Number> = [] as Array<Number>;   // block tops of the screen drawn last
    private var _band as Boolean = false;                      // the list drawn last has the surface band
    private const CAPS = [76, 59, 51] as Array<Number>;   // numeral cap heights of n108 / n84 / n72
    private const COL = [128, 184, 284, 376, 456] as Array<Number>;   // list columns: number left edge, right edges of the others

    function initialize(lbl as Graphics.FontType, sub as Graphics.FontType, num as Graphics.FontType, big as Graphics.FontType,
                        mid as Graphics.FontType, time as Graphics.FontType, unit as Graphics.FontType, range as Graphics.FontType) {
        _range = range;
        _lbl = lbl;
        _sub = sub;
        _num = num;
        _big = big;
        _mid = mid;
        _time = time;
        _unit = unit;
    }

    // ---- one climb: i = index, pos = metres on the route, kMin = numeral size of the Route screen now (0 = big): never bigger
    // here, so the numbers do not jump when the tabs switch; band = RouteView has drawn the surface band under the profile
    function drawClimb(dc as Dc, rc as RouteClimbs, i as Number, pos as Numeric, kMin as Number,
                       band as Boolean, live as Boolean, done as Boolean) as Void {
        var left = rc.gainLeft(i, pos);
        // live = the rider is on it or in its approach: TO TOP / GAIN LEFT; otherwise (a climb picked from the list, ahead or
        // done alike) the climb as such: LENGTH / GAIN, all in colour, no rider line
        var t = (live ? [Fmt.km1(rc.toTop(i, pos)), left.format("%d")]
                      : [Fmt.km1(rc.len(i)), rc.gain(i).format("%d")]) as Array<String>;
        var fonts = [_big, _mid, _time] as Array<Graphics.FontType>;
        var k1 = Gfx.fitK(dc, Gfx.SAFE_L, 232, fonts, t[0], _unit, "km", _unit, false);
        var k2 = Gfx.fitK(dc, 244, Gfx.SAFE_R, fonts, t[1], _unit, "m", _unit, false);
        var k = (k1 > k2) ? k1 : k2;
        k = (k < kMin) ? kMin : k;
        var tops = live ? RouteLayout.climbTops(CAPS[k], band) : RouteLayout.climbTopsAhead(CAPS[k], band);
        _tops = tops;
        _live = live;
        // the rider's line and the ridden grey only while the climb is being ridden
        drawProfile(dc, rc, i, pos, tops[1], live, band);
        // where the rider stands on it: top left in the box, where a climb is still low. On black, so it stays readable over a
        // profile that starts steep; the rider's line begins under it.
        var base = tops[1] + 16;
        var s = rc.start(i);
        var tick = done && !live;
        var l = "climbed";
        if (!tick && pos < s) {
            var d = s - pos;
            l = ((d >= 1000) ? Fmt.km1(d) + " km" : (((d + 5) / 10) * 10).format("%d") + " m") + " to start";
        } else if (!tick) {
            var gain = (rc.gain(i) > 0) ? rc.gain(i) : 1;   // by height, not by distance (the metres left are in GAIN LEFT)
            l = (100.0 * (gain - left) / gain + 0.5).toNumber().format("%d") + "% climbed";
        }
        var lx = Gfx.SAFE_L + (tick ? 24 : 0);
        dc.setColor(Gfx.BG, Gfx.BG);
        dc.fillRectangle(22, tops[1], lx + Gfx.textW(dc, l, _sub) + 8 - 22, 25);   // 25: up to a gap between two dashes of the line
        Gfx.text(dc, lx, base, _sub, l, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        if (tick) {
            dc.setColor(Gfx.GRADE[0], Gfx.BG);
            dc.setPenWidth(3);
            dc.drawLine(Gfx.SAFE_L + 1, base - 8, Gfx.SAFE_L + 6, base - 3);
            dc.drawLine(Gfx.SAFE_L + 6, base - 3, Gfx.SAFE_L + 16, base - 14);
            dc.setPenWidth(1);
        }
        // TO TOP / GAIN LEFT: label, numeral (label -> numeral top: 16 px, rule 11b)
        var cl = 141;
        var cr = 357;
        var top = tops[2];
        if (live) {   // the white flag: the end of something on the way (cyan = the end of the route)
            Gfx.iconLabel(dc, cl, top - 7, _lbl, Gfx.ICON_FLAG, "TO TOP", Gfx.FG, Graphics.TEXT_JUSTIFY_CENTER);
        } else {
            Gfx.text(dc, cl, top + 16, _lbl, "LENGTH", Gfx.LABEL, Graphics.TEXT_JUSTIFY_CENTER);
        }
        Gfx.text(dc, cr, top + 16, _lbl, live ? "GAIN LEFT" : "GAIN", Gfx.LABEL, Graphics.TEXT_JUSTIFY_CENTER);
        var nb = top + 32 + CAPS[k];
        Gfx.valueFit(dc, cl, Gfx.SAFE_L, 232, nb, fonts[k], CAPS[k], t[0], _unit, "km", _unit, Gfx.FG, Gfx.LABEL, false);
        Gfx.valueFit(dc, cr, 244, Gfx.SAFE_R, nb, fonts[k], CAPS[k], t[1], _unit, "m", _unit, Gfx.FG, Gfx.LABEL, false);
        // under them: of how much; for a climb not being ridden its grades (the GRADE strip is only for the one being ridden)
        nb += RouteLayout.HALVES_NOTE_H;
        Gfx.text(dc, cl, nb, _sub, live ? "of " + Fmt.km1(rc.len(i)) + " km" : rc.avg(i).format("%.1f") + "% avg",
                 Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
        Gfx.text(dc, cr, nb, _sub, live ? "of " + rc.gain(i).format("%d") + " m" : rc.maxGrade(i).format("%d") + "% max",
                 Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // Label top of the SURFACE row under GRADE (after drawClimb).
    function surfaceTop() as Number {
        return _tops[3] + RouteLayout.PAIR_ROW;
    }

    // Baseline of the highest / lowest line of the list (after drawList): right under the graphic.
    function lineBase() as Number {
        return _tops[1] + RouteLayout.stripH(_band) + RouteLayout.MINMAX_H;
    }

    // GRADE: the grades of the next 2 km of the climb as a 30 px strip like SURFACE on Route (fixed 2 km scale from the rider, 2 px
    // black between the pieces, the grade inside in black where it fits, the last 56 px fade out where the climb goes on). The first
    // piece is the rest of the part you are in (the grade now). The top inside the 2 km: the strip ends there, a white flag follows.
    // Before the climb the strip starts at its start. Called after drawClimb (which lays out the blocks).
    // surf = SURFACE stands under it as the second row of the block.
    function drawGrade(dc as Dc, rc as RouteClimbs, i as Number, pos as Numeric, surf as Boolean) as Void {
        if (!_live) {
            return;
        }
        var top = _tops[3];
        Gfx.text(dc, Gfx.SAFE_L, top + 16, _lbl, "GRADE %", Gfx.LABEL, Graphics.TEXT_JUSTIFY_LEFT);
        var y0 = top + (surf ? RouteLayout.PAIR_STRIP_Y : 32);
        var g = rc.bins(i);
        var n = g.size();
        var s0 = rc.start(i);
        var len = rc.len(i);
        var q = (pos < s0) ? s0 : pos;            // where the strip starts, m on the route
        var left = s0 + len - q;                  // metres of climb from there
        if (left <= 0) {
            Gfx.icon(dc, Gfx.ICON_FLAG, Gfx.SAFE_L, y0 + 1, Gfx.FG);   // at the top: nothing ahead
            return;
        }
        var binM = len.toFloat() / n;
        var k = ((q - s0) / binM).toNumber();
        k = (k >= n) ? n - 1 : k;
        var m = 0.0;                               // metres from the rider
        var goesOn = left > 2000;
        var end = goesOn ? 2000.0 : left.toFloat();
        while (m < end && k < n) {
            var b = s0 + binM * (k + 1) - q;       // end of this bin, m from the rider
            b = (b > end) ? end : b;
            var xa = 24 + (432 * m / 2000).toNumber();
            var xb = 24 + (432 * b / 2000).toNumber();
            var last = b >= end;
            var wd = xb - xa - (last ? 0 : 2);
            wd = (wd < 4) ? 4 : wd;
            var xe = Gfx.stripPiece(dc, Gfx.GRADE[ClimbNav.gradeIdx(g[k].toFloat())], xa, wd, y0, goesOn);
            var t = g[k].format("%d");
            if (xe - xa >= Gfx.textW(dc, t, _range) + 8) {
                Gfx.text(dc, (xa + xe) / 2 - 1, y0 + 25, _range, t, Gfx.BG, Graphics.TEXT_JUSTIFY_CENTER);
            }
            if (!goesOn && last) {
                var fx = xb + 6;
                Gfx.icon(dc, Gfx.ICON_FLAG, (fx > 428) ? 428 : fx, y0 + 1, Gfx.FG);
            }
            m = b;
            k++;
        }
    }

    // The climb as a profile of its bins: elevation = the grades added up, each bin in its grade colour; live (mark) the
    // ridden part grey and the dashed position line as on the route profile (never scaled). 432 wide from x 24, h = PROFILE_H.
    private function drawProfile(dc as Dc, rc as RouteClimbs, i as Number, pos as Numeric, top as Number, mark as Boolean,
                                 band as Boolean) as Void {
        var g = rc.bins(i);
        var n = g.size();
        var h = RouteLayout.PROFILE_H;
        var bottom = top + h;
        var p = new [n + 1] as Array<Float>;
        p[0] = 0.0;
        var lo = 0.0;
        var hi = 0.0;
        for (var k = 0; k < n; k++) {
            p[k + 1] = p[k] + g[k];
            lo = (p[k + 1] < lo) ? p[k + 1] : lo;
            hi = (p[k + 1] > hi) ? p[k + 1] : hi;
        }
        var span = (hi - lo < 1.0) ? 1.0 : hi - lo;
        var f = mark ? (pos - rc.start(i)).toFloat() / rc.len(i) : 0.0;   // ridden grey only while being ridden
        f = (f < 0.0) ? 0.0 : ((f > 1.0) ? 1.0 : f);
        var mx = 24 + (432 * f).toNumber();
        for (var k = 0; k < n; k++) {
            var xa = 24 + 432 * k / n;
            var xb = 24 + 432 * (k + 1) / n;
            var xe = xb - 1;   // 1 px of black between the bins
            var ya = bottom - ((h - 10) * (p[k] - lo) / span).toNumber();
            var yb = bottom - ((h - 10) * (p[k + 1] - lo) / span).toNumber();
            var ym = (xe > xa) ? ya + (yb - ya) * (mx - xa) / (xe - xa) : ya;
            if (mx > xa) {   // ridden part
                var gx = (mx < xe) ? mx : xe;
                var gy = (mx < xe) ? ym : yb;
                dc.setColor(Gfx.PAST, Gfx.BG);
                dc.fillPolygon([[xa, bottom], [xa, ya], [gx, gy], [gx, bottom]] as Array<Graphics.Point2D>);
            }
            if (mx < xe) {   // still to ride
                var cx = (mx > xa) ? mx : xa;
                var cy = (mx > xa) ? ym : ya;
                dc.setColor(Gfx.GRADE[ClimbNav.gradeIdx(g[k].toFloat())], Gfx.BG);
                dc.fillPolygon([[cx, bottom], [cx, cy], [xe, yb], [xe, bottom]] as Array<Graphics.Point2D>);
            }
        }
        if (!mark) {
            return;
        }
        dc.setColor(Gfx.FG, Gfx.BG);
        if (band) {   // as on Route: one line down through the surface band, 3 px past it, dashes counted from the bottom
            for (var y = RouteLayout.bandTop() + RouteLayout.BAND_H - 5; y > top - 8; y -= 14) {
                var t0 = (y < top) ? top : y;
                if (y + 8 - t0 >= 3) {
                    dc.fillRectangle(mx - 1, t0, 3, y + 8 - t0);
                }
            }
            return;
        }
        for (var y = top; y < bottom; y += 14) {
            dc.fillRectangle(mx - 1, y, 3, (y + 8 > bottom) ? bottom - y : 8);
        }
    }

    // ---- the list: first = first climb on the page, pos / total = metres on the route / route length
    function drawList(dc as Dc, rc as RouteClimbs, pos as Numeric, total as Number, first as Number,
                      band as Boolean, line as Boolean) as Void {
        var count = rc.count();
        var rows = ClimbNav.rows(first, count);
        var pager = count > ClimbNav.ROWS;
        var tops = RouteLayout.listTops(rows, pager, band, line);
        _tops = tops;
        _band = band;
        drawStrip(dc, rc, pos, total, tops[1], RouteLayout.PROFILE_H, band);
        var th = tops[2] + RouteLayout.HEAD_CAP;   // baseline of the column heads
        Gfx.text(dc, COL[0] - 104, th, _sub, "#", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_LEFT);
        Gfx.text(dc, COL[1], th, _sub, "TO START", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        Gfx.text(dc, COL[2], th, _sub, "LENGTH", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        Gfx.text(dc, COL[3], th, _sub, "GAIN", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        Gfx.text(dc, COL[4], th, _sub, "AVG", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
        for (var k = 0; k < rows; k++) {
            drawRow(dc, rc, first + k, pos, RouteLayout.rowTop(tops[2], k), k > 0);
        }
        if (pager) {
            var y = tops[3];
            ClimbHeader.button(dc, RouteLayout.pagerX(0), y, tab, "UP", 0, ClimbNav.canUp(first));
            ClimbHeader.button(dc, RouteLayout.pagerX(1), y, tab, "DOWN", 1, ClimbNav.canDown(first, count));
        }
    }

    // A row: ink top r. Colour bar, number, km to its start ("done" when behind), length, gain, avg (big digits, small grey units).
    private function drawRow(dc as Dc, rc as RouteClimbs, i as Number, pos as Numeric, r as Number, sep as Boolean) as Void {
        var past = rc.start(i) + rc.len(i) <= pos;
        var now = rc.at(pos) == i;   // the climb the rider is on: outlined, "now" in TO START
        var col = past ? Gfx.SUBTLE : Gfx.FG;
        var base = r + 34;
        if (now) {
            dc.setColor(Gfx.FG, Gfx.BG);
            dc.setPenWidth(2);
            dc.drawRoundedRectangle(18, r - 10, 444, RouteLayout.ROW_H - 8, 10);
            dc.setPenWidth(1);
        }
        if (sep) {
            dc.setColor(Gfx.SEP, Gfx.BG);
            dc.fillRectangle(24, r - 14, 432, 1);
        }
        dc.setColor(past ? Gfx.PAST : Gfx.GRADE[ClimbNav.climbIdx(rc.gain(i), rc.avg(i))], Gfx.BG);
        dc.fillRoundedRectangle(24, r, 8, RouteLayout.BAR_H, 3);
        Gfx.text(dc, 42, base, _num, (i + 1).format("%d"), col, Graphics.TEXT_JUSTIFY_LEFT);
        var nums = [Fmt.km1(rc.start(i) - pos), Fmt.km1(rc.len(i)), rc.gain(i).format("%d"), rc.avg(i).format("%.1f")] as Array<String>;
        var units = ["km", "km", "m", "%"] as Array<String>;
        for (var q = 0; q < 4; q++) {
            if (q == 0 && (past || now)) {
                Gfx.text(dc, COL[1], base, _sub, past ? "done" : "now", past ? Gfx.SUBTLE : Gfx.FG, Graphics.TEXT_JUSTIFY_RIGHT);
                continue;
            }
            // number (big) + unit (small, grey) right-aligned at the column edge; drawn here, not through Gfx.value, because
            // the call depth of the climbs list is at the limit of the Edge stack (see docs/findings.md)
            Gfx.text(dc, COL[q + 1], base, _sub, units[q], Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_RIGHT);
            Gfx.text(dc, COL[q + 1] - Gfx.textW(dc, units[q], _sub) - 4, base, _num, nums[q], col, Graphics.TEXT_JUSTIFY_RIGHT);
        }
    }

    // Whole route: every climb a wedge (a steep side, then a slope a quarter as long) at its place (height by gain), upcoming in the colour of its avg grade, done grey,
    // the dashed rider line. In the box and on the x axis (0..480) of the Route profile, so nothing moves when the tabs switch;
    // the numbers stand over the wedges, the one over the highest above the box.
    private function drawStrip(dc as Dc, rc as RouteClimbs, pos as Numeric, total as Number, top as Number, h as Number,
                               band as Boolean) as Void {
        var bottom = top + h;
        dc.setColor(Gfx.OFF_LINE, Gfx.BG);
        dc.fillRectangle(0, bottom - 3, 480, 4);   // the base line ends on the same row as the wedges
        var most = 1;
        for (var i = 0; i < rc.count(); i++) {
            most = (rc.gain(i) > most) ? rc.gain(i) : most;
        }
        var len = (total > 0) ? total : 1;
        var lastX = -100;       // right edge of the last number drawn: a number that would touch it is skipped
        for (var i = 0; i < rc.count(); i++) {
            var xa = (480.0 * rc.start(i) / len).toNumber();
            var xb = (480.0 * (rc.start(i) + rc.len(i)) / len).toNumber();
            xb = (xb < xa + 6) ? xa + 6 : xb;
            var hh = 12 + (h - 20) * rc.gain(i) / most;   // the highest peaks 8 px below the box top, so its number clears the tab bar
            var past = rc.start(i) + rc.len(i) <= pos;
            dc.setColor(past ? Gfx.PAST : Gfx.GRADE[ClimbNav.climbIdx(rc.gain(i), rc.avg(i))], Gfx.BG);
            dc.fillPolygon([[xa, bottom], [xb, bottom - hh], [xb + (xb - xa) / 4, bottom]] as Array<Graphics.Point2D>);   // a short slope on the right
            var num = (i + 1).format("%d");   // the climb number over its peak: white, grey once done
            var nw = Gfx.textW(dc, num, _sub);
            var nx = xb - nw / 2;
            nx = (nx + nw > Gfx.SAFE_R) ? Gfx.SAFE_R - nw : ((nx < Gfx.SAFE_L) ? Gfx.SAFE_L : nx);
            if (nx >= lastX + 6) {
                Gfx.text(dc, nx, bottom - hh - 6, _sub, num, past ? Gfx.SUBTLE : Gfx.FG, Graphics.TEXT_JUSTIFY_LEFT);
                lastX = nx + nw;
            }
        }
        var rx = (480.0 * pos / len + 0.5).toNumber();
        dc.setColor(Gfx.FG, Gfx.BG);
        // the rider line like on the Route profile: dashes counted from the bottom, ending 3 px below the base line, or below the surface band
        var end = band ? RouteLayout.bandTop() + RouteLayout.BAND_H + 3 : bottom + 4;
        for (var y = end - 8; y > top - 8; y -= 14) {
            var t0 = (y < top) ? top : y;
            if (y + 8 - t0 >= 3) {
                dc.fillRectangle(rx - 1, t0, 3, y + 8 - t0);
            }
        }
    }
}
