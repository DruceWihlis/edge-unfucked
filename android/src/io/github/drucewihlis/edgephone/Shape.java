package io.github.drucewihlis.edgephone;

/** The colours of the elevation profile, the same rules as RouteShape and ClimbNav on the Edge. No Android classes here. */
final class Shape {
    static final int MIN_SPAN = 200;     // m: a flat route must look flat
    static final int[] GRADE = {0xff22e06a, 0xffc8f032, 0xffffdd00, 0xffff8f1f, 0xffff3b30, 0xffff2d95};
    private static final int STEEP = 4;       // red

    static int grade(double g) {
        return g < 2 ? 0 : g < 5 ? 1 : g < 8 ? 2 : g < 12 ? 3 : g < 18 ? 4 : 5;
    }

    /** An index into GRADE for every interval between two samples: smoothed, short runs merged, steep pieces keep their own colour. */
    static int[] colors(int[] ele, int lengthM) {
        int segs = ele.length - 1;
        double step = Math.max(1, lengthM / segs);
        double[] sm = new double[segs + 1];
        for (int i = 0; i <= segs; i++) {
            double sum = 0;
            int k = 0;
            for (int j = Math.max(0, i - 2); j <= Math.min(segs, i + 2); j++) {
                sum += ele[j];
                k++;
            }
            sm[i] = sum / k;
        }
        int[] out = new int[segs];
        for (int i = 0; i < segs; i++) {
            int a = i > 1 ? i - 1 : 0, b = Math.min(i + 2, segs);
            out[i] = grade((sm[b] - sm[a]) / ((b - a) * step) * 100);
        }
        for (int pass = 0; pass < 3; pass++) {
            for (int i = 0; i < segs; ) {
                int j = i;
                while (j < segs && out[j] == out[i]) {
                    j++;
                }
                if (j - i < 3) {
                    int c = i > 0 ? out[i - 1] : j < segs ? out[j] : out[i];
                    for (int k = i; k < j; k++) {
                        out[k] = c;
                    }
                }
                i = j;
            }
        }
        for (int i = 0; i < segs; i++) {
            int raw = grade((ele[i + 1] - ele[i]) / step * 100);
            if (raw >= STEEP && raw > out[i]) {
                out[i] = raw;
            }
        }
        return out;
    }

    private Shape() {
    }
}
