import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;

// The checklist in the profile area (y 18..228 by default, taller when blocks are hidden: dy centres it; x 24..456): four rows of a dot and a line of text, fixed places, 44 px
// pitch. Done: cyan dot, grey text. Current: blinking dot (ring / filled), white text, optional grey text at the right end. Not reached
// yet: dark dot, dim text. Rules and texts: Steps.
module StepsScreen {
    const TOP = 57;       // centre of the first row
    const PITCH = 44;
    const DOT_X = 36;
    const TEXT_X = 60;

    function draw(dc as Dc, c as Steps.StepCtx, cur as Number, font as Graphics.FontType, sched as Boolean,
                  secs as Number, dy as Number) as Void {
        var on = (System.getTimer() / 1000) % 2 == 0;   // onUpdate runs about once a second: the current dot blinks
        for (var row = 0; row < 4; row++) {
            var st = Steps.rowState(row, cur, c.phone);
            var cy = TOP + dy + row * PITCH;
            var dot = Gfx.past;
            var tc = Gfx.past;
            if (st == Steps.ROW_DONE) {
                dot = Gfx.DIST;
                tc = Gfx.subtle;
            } else if (st == Steps.ROW_CUR) {
                dot = Gfx.FG;
                tc = Gfx.FG;
            } else if (st == Steps.ROW_OFF) {
                tc = Gfx.subtle;
            }
            dc.setColor(dot, Gfx.BG);
            if (st == Steps.ROW_CUR && !on) {
                dc.setPenWidth(3);   // blink: ring only / filled
                dc.drawCircle(DOT_X, cy, 7);
                dc.setPenWidth(1);
            } else {
                dc.fillCircle(DOT_X, cy, 8);
            }
            Gfx.text(dc, TEXT_X, cy + 8, font, Steps.rowName(row), tc, Graphics.TEXT_JUSTIFY_LEFT);
            var r = Steps.rightText(row, st, c, sched, secs);
            if (r.length() > 0) {
                Gfx.text(dc, Gfx.SAFE_R, cy + 8, font, r, Gfx.subtle, Graphics.TEXT_JUSTIFY_RIGHT);
            }
        }
    }
}
