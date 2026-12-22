import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;

// Full-screen setup / pairing screen of the Route field (480x800, everything inside the safe area):
// title, QR (black on a white card with round corners, quiet zone 4 modules, integer module size, as large as fits), the pairing
// code in big digits, the site address and Skip (grey) and Done (accent) buttons; without a code only a full-width Skip. Before the first server reply it shows a spinner
// and "Getting your code…"; without a phone link "Connect your phone", after a failed fetch "Couldn't reach the server"
// with a live countdown and the error code. Logic: SetupLogic / SetupModel.
module SetupScreen {
    // Tap areas [x, y, w, h] in screen pixels: the Skip button with the hint under it, and the profile area (checklist /
    // "tap to add profile": RouteLayout.profileRect()).
    // Skip alone is full width; with a code on screen Skip (grey, left) and Done (accent, right) share the row with a 24 px
    // gap that belongs to neither tap area.
    const SKIP_FULL = [24, 630, 432, 130] as Array<Number>;
    const SKIP_L = [24, 630, 204, 130] as Array<Number>;
    const DONE_R = [252, 630, 204, 130] as Array<Number>;
    // Three groups: title (cap 36..58) + QR card 90..460, code 490..549 + site 567..583, buttons 639..715 + hint. The hint stands on the
    // line of the clock on every other screen (Gfx.CLOCK_BASE).
    const TITLE_BASE = 58;
    const BTN_Y = 639;
    const BTN_H = 76;
    const QR_TOP = 90;
    const QR_MAX = 370;     // largest QR square incl. quiet zone
    const CODE_BASE = 549;
    const SITE_BASE = 583;

    // Tap areas of the buttons for SetupLogic.BTN_*: [Skip area or null, Done area or null].
    function skipRect(layout as Number) as Array<Number> or Null {
        return (layout == SetupLogic.BTN_SKIP) ? SKIP_FULL : ((layout == SetupLogic.BTN_BOTH) ? SKIP_L : null);
    }

    function doneRect(layout as Number) as Array<Number> or Null {
        return (layout == SetupLogic.BTN_BOTH) ? DONE_R : null;
    }

    function draw(dc as Dc, m as SetupModel, fLbl as Graphics.FontType, fTitle as Graphics.FontType,
                  fCode as Graphics.FontType, fBtn as Graphics.FontType) as Void {
        var st = m.state();
        var rows = null;
        var qr = m.qr;
        if (st == 2 && qr != null) {
            rows = qr;
        }
        var line = SetupLogic.setupLine(st, rows != null);
        Gfx.text(dc, 240, TITLE_BASE, fTitle, line, Gfx.FG, Graphics.TEXT_JUSTIFY_CENTER);
        if (st == 2) {
            var code = m.code as String;
            var site = m.site;
            if (rows != null) {
                drawQr(dc, rows as Dictionary);
                Gfx.text(dc, 240, CODE_BASE, fCode, code, Gfx.FG, Graphics.TEXT_JUSTIFY_CENTER);
                if (site != null) {
                    Gfx.text(dc, 240, SITE_BASE, fLbl, site, Gfx.LABEL, Graphics.TEXT_JUSTIFY_CENTER);
                }
            } else {   // no QR (no public address configured on the server): the code takes its place
                Gfx.text(dc, 240, 300, fCode, code, Gfx.FG, Graphics.TEXT_JUSTIFY_CENTER);
                if (site != null) {
                    Gfx.text(dc, 240, 356, fLbl, site, Gfx.LABEL, Graphics.TEXT_JUSTIFY_CENTER);
                }
            }
        } else {
            drawWait(dc, fLbl, m);
        }
        var layout = SetupLogic.buttons(st);
        var hint = SetupLogic.setupHint(st);
        dc.setColor(0x262626, Gfx.BG);
        if (layout == SetupLogic.BTN_BOTH) {
            dc.fillRoundedRectangle(24, BTN_Y, 204, BTN_H, 16);
            Gfx.text(dc, 126, BTN_Y + BTN_H / 2 + 14, fBtn, "Skip", Gfx.FG, Graphics.TEXT_JUSTIFY_CENTER);
            dc.setColor(Gfx.DIST, Gfx.BG);
            dc.fillRoundedRectangle(252, BTN_Y, 204, BTN_H, 16);
            Gfx.text(dc, 354, BTN_Y + BTN_H / 2 + 14, fBtn, "Done", Gfx.BG, Graphics.TEXT_JUSTIFY_CENTER);
        } else {
            dc.fillRoundedRectangle(24, BTN_Y, 432, BTN_H, 16);
            Gfx.text(dc, 240, BTN_Y + BTN_H / 2 + 14, fBtn, "Skip", Gfx.FG, Graphics.TEXT_JUSTIFY_CENTER);
        }
        Gfx.text(dc, 240, Gfx.CLOCK_BASE, fLbl, hint, Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // Black modules on a white square with round corners (inside the quiet zone), centred in the QR area; the quiet zone (4 modules) is part of the white square.
    function drawQr(dc as Dc, q as Dictionary) as Void {
        var n = q["n"] as Number;
        var rows = q["rows"] as Array<String>;
        var cell = QR_MAX / (n + 8);
        var side = cell * (n + 8);
        var x0 = 240 - side / 2;
        var y0 = QR_TOP + (QR_MAX - side) / 2;
        dc.setColor(Gfx.FG, Gfx.BG);
        dc.fillRoundedRectangle(x0, y0, side, side, 22);
        dc.setColor(Gfx.BG, Gfx.FG);
        for (var r = 0; r < n; r++) {
            var c = 0;
            while (c < n) {
                if (!QrCode.dark(rows, n, r, c)) {
                    c++;
                    continue;
                }
                var e = c + 1;
                while (e < n && QrCode.dark(rows, n, r, e)) {
                    e++;
                }
                dc.fillRectangle(x0 + (c + 4) * cell, y0 + (r + 4) * cell, (e - c) * cell, cell);
                c = e;
            }
        }
    }

    // Before a code exists. 0 waiting: spinner (ring of 8 dots, the bright one advances once per second) + "Getting your
    // code…"; 1 server not reached, 3 phone not connected: a still ring and the reason. Rows at 414 / 448 / 482.
    function drawWait(dc as Dc, fLbl as Graphics.FontType, m as SetupModel) as Void {
        var st = m.state();
        var cx = 240;
        var cy = 330;
        var phase = (System.getTimer() / 1000) % 8;
        var tail = [Gfx.FG, 0xb0b0b0, 0x7a7a7a, 0x4f4f4f] as Array<Number>;
        for (var i = 0; i < 8; i++) {
            var a = i * Math.PI / 4.0 - Math.PI / 2.0;
            var back = (phase - i + 8) % 8;
            dc.setColor((st != 0) ? 0x333333 : ((back < 4) ? tail[back] : 0x333333), Gfx.BG);
            dc.fillCircle(cx + (44 * Math.cos(a)).toNumber(), cy + (44 * Math.sin(a)).toNumber(), 9);
        }
        var l1 = "Getting your code…";
        var l2 = null;
        if (st == 3) {
            l1 = "Connect your phone";
            l2 = "Bluetooth on, Garmin Connect open";
        } else if (st == 1) {
            l1 = "Couldn't reach the server";
            l2 = FetchSchedule.countdown(m.nextAt - Time.now().value()) + " to next try";
        }
        Gfx.text(dc, 240, 414, fLbl, l1, Gfx.FG, Graphics.TEXT_JUSTIFY_CENTER);
        if (l2 != null) {
            Gfx.text(dc, 240, 448, fLbl, l2, Gfx.LABEL, Graphics.TEXT_JUSTIFY_CENTER);
        }
        var ec = m.errCode;
        if (st == 1 && ec != null) {
            Gfx.text(dc, 240, 482, fLbl, ec.format("%d") + " error", Gfx.SUBTLE, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }
}
