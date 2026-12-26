import Toybox.Lang;

// Triangles on the day strip and the rain bar of Daylight (design-principles 26b): where each one stands and from which side it points.
// Normally now is above the bar and the finish below it. When a battery dies before the finish its triangle takes the upper side and
// now moves down to the finish. Two on the same side may overlap down to NEAR px between their tips, the later one moves right.
// Pure (DayMarksTest).
class DayMarks {
    static const NOW = 0;
    static const EDGE = 1;
    static const PHONE = 2;
    static const FINISH = 3;
    static const NEAR = 11;     // px between two tips; a triangle is 15 px wide

    var x as Array<Number> = [-1, -1, -1, -1] as Array<Number>;   // tip, -1 = no such triangle
    var up as Array<Boolean> = [true, true, true, false] as Array<Boolean>;   // above the bar
    var order as Array<Number> = [FINISH, PHONE, EDGE, NOW] as Array<Number>;   // drawing order: from right to left on each side

    // at = the true x of the four (-1 = none), maxX = right end of the bar.
    function place(at as Array<Number>, maxX as Number) as Void {
        for (var i = 0; i < 4; i++) {
            x[i] = at[i];
        }
        up[NOW] = at[EDGE] < 0 && at[PHONE] < 0;
        var a = apart(EDGE, PHONE, maxX);
        order[0] = a[1];
        order[1] = a[0];
        var b = up[NOW] ? [NOW, FINISH] as Array<Number> : apart(NOW, FINISH, maxX);
        order[2] = b[1];
        order[3] = b[0];
    }

    // Two on the same side: keeps NEAR between them, returns [left, right].
    private function apart(i as Number, j as Number, maxX as Number) as Array<Number> {
        var l = (x[j] >= 0 && x[j] < x[i]) ? j : i;
        var r = i + j - l;
        if (x[l] >= 0 && x[r] >= 0 && x[r] - x[l] < NEAR) {
            x[r] = x[l] + NEAR;
            if (x[r] > maxX) {   // no room on the right: the left one gives way
                x[r] = maxX;
                x[l] = maxX - NEAR;
            }
        }
        return [l, r] as Array<Number>;
    }
}
