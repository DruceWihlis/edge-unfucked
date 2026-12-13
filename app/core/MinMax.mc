import Toybox.Lang;

// Highest and lowest point of the route under the profile: which values to show and whether the block fits.
module MinMax {
    const TRI = 12;     // triangle width / height, px
    const GAP_TRI = 3;  // triangle to number
    const GAP_MID = 8;  // highest number to the second triangle
    const MIN_GAP = 12; // least free space to a neighbouring text

    // [highest, lowest] in whole metres: the exact values from the server when both are Numbers and lo <= hi, else the
    // extremes of the shape samples (121 of them: they cut sharp peaks).
    function pick(hi as Object or Null, lo as Object or Null, shapeHi as Number, shapeLo as Number) as Array<Number> {
        if (hi instanceof Number && lo instanceof Number && lo <= hi) {
            return [hi, lo] as Array<Number>;
        }
        return [shapeHi, shapeLo] as Array<Number>;
    }

    // Width of the whole block "▲400 ▼4 m" from the widths of the highest number and of "4 m".
    function blockW(wHi as Number, wLo as Number) as Number {
        return TRI + GAP_TRI + wHi + GAP_MID + TRI + GAP_TRI + wLo;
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
