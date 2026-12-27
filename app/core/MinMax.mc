import Toybox.Lang;

// Highest and lowest point of the route (which values to trust), and the place of a text between two others (the rain
// on the grey line of Route).
module MinMax {
    const MIN_GAP = 12; // least free space to a neighbouring text

    // [highest, lowest] in whole metres: the exact values from the server when both are Numbers and lo <= hi, else the
    // extremes of the shape samples (121 of them: they cut sharp peaks).
    function pick(hi as Object or Null, lo as Object or Null, shapeHi as Number, shapeLo as Number) as Array<Number> {
        if (hi instanceof Number && lo instanceof Number && lo <= hi) {
            return [hi, lo] as Array<Number>;
        }
        return [shapeHi, shapeLo] as Array<Number>;
    }

    // Left edge of a block `w` wide, or -1 when it does not fit. `leftEnd` / `rightStart` are the real ends of the
    // neighbouring texts; the block is centred between the fixed ends `fixedL` / `fixedR` (widest left and right text) so
    // it does not jump while the neighbours change, else between the real ends; at least MIN_GAP to each neighbour.
    function place(leftEnd as Number, rightStart as Number, fixedL as Number, fixedR as Number, w as Number) as Number {
        var x = (fixedL + fixedR - w) / 2;
        if (x >= leftEnd + MIN_GAP && x + w <= rightStart - MIN_GAP) {
            return x;
        }
        x = (leftEnd + rightStart - w) / 2;
        return (x >= leftEnd + MIN_GAP && x + w <= rightStart - MIN_GAP) ? x : -1;
    }
}
