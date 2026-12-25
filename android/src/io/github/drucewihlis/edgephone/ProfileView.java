package io.github.drucewihlis.edgephone;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.view.View;
import java.util.List;

/** The elevation profile as on the Edge, and under it the band of the road surface (grey until it is known). */
final class ProfileView extends View {
    static final int[] SURFACE = {0xff3d5cff, 0xffb47cff, 0xffe8a58a, 0xffc0612b, 0xff4a4a4a};      // A R G T U
    private static final String CATS = "ARGTU";

    private final int[] ele, cols;
    private final List<int[]> runs;     // null = not known
    private final boolean band;
    private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Path path = new Path();
    private int lo = Integer.MAX_VALUE, hi = Integer.MIN_VALUE;

    ProfileView(Context c, RouteStore.Route r, boolean band) {
        super(c);
        ele = Profile.decodeElevation(r.e);
        cols = Shape.colors(ele, r.len);
        runs = r.s != null ? Surface.decode(r.s) : null;
        this.band = band;
        for (int e : ele) {
            lo = Math.min(lo, e);
            hi = Math.max(hi, e);
        }
        hi = Math.max(hi, lo + Shape.MIN_SPAN);
        setContentDescription("Elevation from " + r.lo + " to " + r.hi + " m");
    }

    static int color(int category) {
        int i = CATS.indexOf(category);
        return SURFACE[i < 0 ? SURFACE.length - 1 : i];
    }

    @Override
    protected void onDraw(Canvas canvas) {
        float d = getResources().getDisplayMetrics().density, w = getWidth();
        float bandH = band ? 9 * d : 0, base = getHeight() - (band ? bandH + 7 * d : 0), top = 4 * d, foot = 5 * d;
        int segs = cols.length;
        for (int i = 0; i < segs; ) {
            int j = i;
            path.rewind();
            path.moveTo(w * i / segs, base);
            path.lineTo(w * i / segs, y(ele[i], top, base - foot));
            while (j < segs && cols[j] == cols[i]) {
                j++;
                path.lineTo(w * j / segs + (j < segs ? 0.5f : 0), y(ele[j], top, base - foot));     // no hairline between two colours
            }
            path.lineTo(w * j / segs + (j < segs ? 0.5f : 0), base);
            path.close();
            paint.setColor(Shape.GRADE[cols[i]]);
            canvas.drawPath(path, paint);
            i = j;
        }
        if (!band) {
            return;
        }
        float y = getHeight() - bandH;
        if (runs == null) {
            paint.setColor(0xff262626);
            canvas.drawRect(0, y, w, getHeight(), paint);
            return;
        }
        long sum = 0, at = 0;
        for (int[] r : runs) {
            sum += r[1];
        }
        for (int[] r : runs) {
            float x = w * at / Math.max(1, sum);
            at += r[1];
            paint.setColor(color(r[0]));
            canvas.drawRect(x, y, Math.max(x + d, w * at / Math.max(1, sum) - (at < sum ? 2 * d : 0)), getHeight(), paint);
        }
        paint.setColor(Color.BLACK);
    }

    private float y(int e, float top, float bottom) {
        return bottom - (bottom - top) * (e - lo) / (hi - lo);
    }
}
