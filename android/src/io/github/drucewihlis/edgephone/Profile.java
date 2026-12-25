package io.github.drucewihlis.edgephone;

import java.util.ArrayList;
import java.util.List;

/**
 * Port of server/gpxprofile.py (build) with identical output. The order of the floating point operations is the Python one:
 * do not "simplify" the arithmetic. Python round() is Math.rint here.
 */
final class Profile {
    int len;
    int asc;
    int hi;
    int lo;
    String p;   // cumulative ascent "v1;..."
    String e;   // elevation shape "e1;..."
    String t;   // track "t1;..."
    String c;   // climbs "c1;..."

    static final class Climb {
        int start;     // m
        int len;       // m
        int gain;      // m
        int max;       // %
        int[] bins;    // grades, %
    }

    private static final String ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    private static final char ESC = '_';
    private static final double RESAMPLE_M = 20.0;
    private static final double SMOOTH_M = 100.0;
    private static final double HYSTERESIS_M = 3.0;
    private static final double ASCENT_SCALE = 1.09;
    private static final int ELEV_POINTS = 120;
    private static final int TRACK_POINTS = 49;
    private static final int ELEV_OFFSET = 200;
    private static final int DEFAULT_STEP = 200;
    private static final double CLIMB_MIN_GAIN = 80;
    private static final double CLIMB_MIN_LEN = 500;
    private static final double CLIMB_MIN_AVG = 3.0;
    private static final double CLIMB_DIP_M = 10;
    private static final double CLIMB_DIP_FRAC = 0.10;
    private static final double CLIMB_TRIM_M = 200;
    private static final double CLIMB_TRIM_PCT = 2.0;
    private static final int CLIMB_MAX_CHARS = 500;
    private static final int MAX_LEN = 2000;
    private static final double RAD = Math.PI / 180.0;   // as CPython; Math.toRadians differs on old Java

    static double haversine(double lat1, double lon1, double lat2, double lon2) {
        double r = 6371008.8;
        double p1 = lat1 * RAD;
        double p2 = lat2 * RAD;
        double dp = p2 - p1;
        double dl = (lon2 - lon1) * RAD;
        double s1 = Math.sin(dp / 2);
        double s2 = Math.sin(dl / 2);
        double a = s1 * s1 + Math.cos(p1) * Math.cos(p2) * (s2 * s2);
        return 2 * r * Math.asin(Math.sqrt(a));
    }

    static Profile build(List<double[]> pts) throws Gpx.BadGpx {
        double firstEle = Double.NaN;
        for (double[] q : pts) {
            if (!Double.isNaN(q[2])) {
                firstEle = q[2];
                break;
            }
        }
        if (Double.isNaN(firstEle)) {
            throw new Gpx.BadGpx("GPX has no elevation data", !pts.isEmpty());
        }
        // cumulative distance and elevation; duplicates dropped, missing elevation filled
        int size = pts.size();
        double[] dist = new double[size];
        double[] ele = new double[size];
        List<double[]> kept = new ArrayList<double[]>(size);
        double[] last = pts.get(0);
        kept.add(last);
        ele[0] = Double.isNaN(last[2]) ? firstEle : last[2];
        int n = 1;
        for (int i = 1; i < size; i++) {
            double[] q = pts.get(i);
            double d = haversine(last[0], last[1], q[0], q[1]);
            if (d < 0.5) {
                continue;
            }
            dist[n] = dist[n - 1] + d;
            ele[n] = Double.isNaN(q[2]) ? ele[n - 1] : q[2];
            n++;
            kept.add(q);
            last = q;
        }
        if (n < 2) {
            throw new Gpx.BadGpx("route has no length");
        }
        double total = dist[n - 1];

        // resample every RESAMPLE_M
        double whole = floorDiv(total, RESAMPLE_M);
        if (whole > 1000000) {
            throw new Gpx.BadGpx("route is too long");
        }
        int steps = (int) whole;
        int m = steps + 1 + (total - steps * RESAMPLE_M > 1e-6 ? 1 : 0);
        double[] xs = new double[m];
        for (int i = 0; i <= steps; i++) {
            xs[i] = i * RESAMPLE_M;
        }
        if (m > steps + 1) {
            xs[m - 1] = total;
        }
        double[] raw = new double[m];
        for (int i = 0, j = 0; i < m; i++) {
            double x = xs[i];
            while (j < n - 2 && dist[j + 1] < x) {
                j++;
            }
            raw[i] = lerp(dist, ele, j, x);
        }
        double[] ys = smooth(raw);
        double[] cum = cumulativeAscent(ys);
        for (int i = 0; i < cum.length; i++) {
            cum[i] = cum[i] * ASCENT_SCALE;
        }

        Profile out = new Profile();
        int step = DEFAULT_STEP;
        while (true) {
            out.p = makeProfile(total, step, sampleCumulative(xs, cum, total, step));
            if (out.p.length() <= MAX_LEN) {
                break;
            }
            step += 100;
        }
        out.e = encodeElevation(xs, ys, total);
        out.t = encodeTrack(kept, dist, n);
        out.c = encodeClimbs(findClimbs(xs, ys), total);
        out.len = (int) Math.rint(total);
        out.asc = (int) Math.rint(cum[cum.length - 1]);
        double max = ele[0];
        double min = ele[0];
        for (int i = 1; i < n; i++) {
            max = ele[i] > max ? ele[i] : max;
            min = ele[i] < min ? ele[i] : min;
        }
        out.hi = (int) Math.rint(max);
        out.lo = (int) Math.rint(min);
        return out;
    }

    /** Python's float a // b. */
    static double floorDiv(double a, double b) {
        double mod = a % b;
        double div = (a - mod) / b;
        if (mod != 0 && (b < 0) != (mod < 0)) {
            div -= 1.0;
        }
        if (div == 0) {
            return 0.0;
        }
        double floor = Math.floor(div);
        return div - floor > 0.5 ? floor + 1.0 : floor;
    }

    /** ys at distance x, in the segment j of xs. */
    private static double lerp(double[] xs, double[] ys, int j, double x) {
        double span = xs[j + 1] - xs[j];
        double t = span <= 0 ? 0.0 : Math.min(1.0, Math.max(0.0, (x - xs[j]) / span));
        return ys[j] + t * (ys[j + 1] - ys[j]);
    }

    private static double[] smooth(double[] ys) {
        int half = Math.max(1, (int) Math.rint(SMOOTH_M / RESAMPLE_M / 2));
        double[] out = new double[ys.length];
        for (int i = 0; i < ys.length; i++) {
            int lo = Math.max(0, i - half);
            int hi = Math.min(ys.length, i + half + 1);
            // sum() of Python 3.12+ is compensated (Neumaier)
            double sum = 0.0;
            double rest = 0.0;
            for (int k = lo; k < hi; k++) {
                double x = ys[k];
                double s = sum + x;
                if (Math.abs(sum) >= Math.abs(x)) {
                    rest += (sum - s) + x;
                } else {
                    rest += (x - s) + sum;
                }
                sum = s;
            }
            if (rest != 0) {
                sum += rest;
            }
            out[i] = sum / (hi - lo);
        }
        return out;
    }

    private static double[] cumulativeAscent(double[] ys) {
        double ref = ys[0];
        int mode = 0;   // 0 undecided, 1 up, -1 down
        double asc = 0.0;
        double[] out = new double[ys.length];
        for (int i = 1; i < ys.length; i++) {
            double v = ys[i];
            if (mode == 1) {
                if (v > ref) {
                    asc += v - ref;
                    ref = v;
                } else if (v <= ref - HYSTERESIS_M) {
                    ref = v;
                    mode = -1;
                }
            } else if (mode == -1) {
                if (v < ref) {
                    ref = v;
                } else if (v >= ref + HYSTERESIS_M) {
                    asc += v - ref;
                    ref = v;
                    mode = 1;
                }
            } else if (v >= ref + HYSTERESIS_M) {
                asc += v - ref;
                ref = v;
                mode = 1;
            } else if (v <= ref - HYSTERESIS_M) {
                ref = v;
                mode = -1;
            }
            out[i] = asc;
        }
        return out;
    }

    private static double[] sampleCumulative(double[] xs, double[] cum, double total, int step) {
        int n = (int) Math.ceil(total / step - 1e-9);
        double[] out = new double[n + 1];
        for (int k = 0, j = 0; k <= n; k++) {
            double x = Math.min((double) k * step, total);
            while (j < xs.length - 2 && xs[j + 1] < x) {
                j++;
            }
            out[k] = lerp(xs, cum, j, x);
        }
        return out;
    }

    private static void two(StringBuilder b, int v) {
        b.append(ALPHABET.charAt(v >> 6)).append(ALPHABET.charAt(v & 63));
    }

    private static String makeProfile(double total, int step, double[] samples) throws Gpx.BadGpx {
        StringBuilder b = new StringBuilder("v1;").append((long) Math.rint(total)).append(';').append(step).append(';');
        for (int i = 0; i + 1 < samples.length; i++) {
            int v = (int) Math.rint(samples[i + 1]) - (int) Math.rint(samples[i]);
            if (v < 0 || v > 4095) {
                throw new Gpx.BadGpx("per-step ascent out of range");
            }
            if (v < 63) {
                b.append(ALPHABET.charAt(v));
            } else {
                b.append(ESC);
                two(b, v);
            }
        }
        return b.toString();
    }

    private static String encodeElevation(double[] xs, double[] ys, double total) throws Gpx.BadGpx {
        StringBuilder b = new StringBuilder("e1;").append(ELEV_POINTS + 1).append(';');
        for (int k = 0, j = 0; k <= ELEV_POINTS; k++) {
            double x = total * k / ELEV_POINTS;
            while (j < xs.length - 2 && xs[j + 1] < x) {
                j++;
            }
            int q = (int) Math.rint(lerp(xs, ys, j, x)) + ELEV_OFFSET;
            if (q < 0 || q > 4095) {
                throw new Gpx.BadGpx("elevation out of range");
            }
            two(b, q);
        }
        return b.toString();
    }

    private static String encodeTrack(List<double[]> pts, double[] dist, int count) throws Gpx.BadGpx {
        double total = dist[count - 1];
        StringBuilder data = new StringBuilder();
        String first = "";
        int lat = 0;
        int lon = 0;
        for (int k = 0, j = 0; k < TRACK_POINTS; k++) {
            double x = total * k / (TRACK_POINTS - 1);
            while (j < count - 2 && dist[j + 1] < x) {
                j++;
            }
            double span = dist[j + 1] - dist[j];
            double t = span <= 0 ? 0.0 : Math.min(1.0, Math.max(0.0, (x - dist[j]) / span));
            double[] a = pts.get(j);
            double[] b = pts.get(j + 1);
            int qa = (int) Math.rint((a[0] + t * (b[0] - a[0])) * 10000);
            int qo = (int) Math.rint((a[1] + t * (b[1] - a[1])) * 10000);
            if (k == 0) {
                first = qa + "," + qo;
            } else {
                int va = qa - lat + 2048;
                int vo = qo - lon + 2048;
                if (va < 0 || va > 4095 || vo < 0 || vo > 4095) {
                    throw new Gpx.BadGpx("track delta out of range");
                }
                two(data, va);
                two(data, vo);
            }
            lat = qa;
            lon = qo;
        }
        return "t1;" + TRACK_POINTS + ";" + first + ";" + data;
    }

    private static final class Found {
        double start;
        double length;
        double gain;
        int maxPct;
        int[] bins;
    }

    /** The same segment as a scan from the start, found by bisection. */
    private static double interp(double[] xs, double[] ys, double x) {
        int a = 0;
        int b = xs.length - 2;
        while (a < b) {
            int mid = (a + b) >>> 1;
            if (xs[mid + 1] < x) {
                a = mid + 1;
            } else {
                b = mid;
            }
        }
        return lerp(xs, ys, a, x);
    }

    private static List<Found> findClimbs(double[] xs, double[] ys) {
        int n = ys.length;
        List<Found> out = new ArrayList<Found>();
        int pos = 0;
        while (pos < n - 1) {
            int start = pos;
            while (start < n - 1 && ys[start + 1] <= ys[start]) {   // down to the local minimum
                start++;
            }
            int top = start;
            for (int i = start + 1; i < n; i++) {
                if (ys[i] <= ys[start]) {
                    start = i;
                    top = i;
                } else if (ys[i] > ys[top]) {
                    top = i;
                } else if (ys[i] < ys[top] - Math.max(CLIMB_DIP_M, CLIMB_DIP_FRAC * (ys[top] - ys[start]))) {
                    break;
                }
            }
            pos = Math.max(top, pos + 1);
            // trim a gentle lead-in and a flat summit plateau
            while (start < top) {
                double x2 = Math.min(xs[start] + CLIMB_TRIM_M, xs[top]);
                if (interp(xs, ys, x2) - ys[start] >= CLIMB_TRIM_PCT / 100 * (x2 - xs[start])) {
                    break;
                }
                start++;
            }
            while (top > start) {
                double x1 = Math.max(xs[top] - CLIMB_TRIM_M, xs[start]);
                if (ys[top] - interp(xs, ys, x1) >= CLIMB_TRIM_PCT / 100 * (xs[top] - x1)) {
                    break;
                }
                top--;
            }
            double gain = ys[top] - ys[start];
            double length = xs[top] - xs[start];
            if (gain >= CLIMB_MIN_GAIN && length >= CLIMB_MIN_LEN && gain / length * 100 >= CLIMB_MIN_AVG) {
                out.add(climb(xs, ys, start, top));
            }
        }
        return out;
    }

    private static Found climb(double[] xs, double[] ys, int a, int b) {
        double length = xs[b] - xs[a];
        double best = 0.0;
        for (int i = a, j = a; i < b; i++) {
            j = Math.max(j, i + 1);
            while (j < b && xs[j] - xs[i] < 100) {
                j++;
            }
            if (xs[j] > xs[i]) {
                double g = (ys[j] - ys[i]) / (xs[j] - xs[i]) * 100;
                best = g > best ? g : best;
            }
        }
        int nb = Math.min(40, Math.max(6, (int) Math.rint(length / 250)));
        double[] edges = new double[nb + 1];
        for (int k = 0; k <= nb; k++) {
            edges[k] = interp(xs, ys, xs[a] + length * k / nb);
        }
        double run = length / nb;
        Found f = new Found();
        f.start = xs[a];
        f.length = length;
        f.gain = ys[b] - ys[a];
        f.maxPct = Math.min(63, Math.max(0, (int) Math.rint(best)));
        f.bins = new int[nb];
        for (int k = 0; k < nb; k++) {
            f.bins[k] = (int) Math.rint((edges[k + 1] - edges[k]) / run * 100);
        }
        return f;
    }

    private static char one(int v) {
        return ALPHABET.charAt(Math.min(63, Math.max(0, v)));
    }

    private static String encodeClimbs(List<Found> climbs, double total) {
        int unit = total <= 204000 ? 50 : total <= 409000 ? 100 : 200;
        List<String> items = new ArrayList<String>();
        List<Found> kept = new ArrayList<Found>(climbs);
        for (Found f : climbs) {
            StringBuilder b = new StringBuilder();
            two(b, Math.min(4095, Math.max(0, (int) Math.rint(f.start / unit))));
            two(b, Math.min(4095, Math.max(0, (int) Math.rint(f.length / unit))));
            two(b, Math.min(4095, Math.max(0, (int) Math.rint(f.gain))));
            b.append(one(f.maxPct));
            for (int g : f.bins) {
                b.append(one(g + 8));
            }
            items.add(b.toString());
        }
        while (true) {
            StringBuilder s = new StringBuilder("c1;").append(unit).append(';');
            for (int k = 0; k < items.size(); k++) {
                if (k > 0) {
                    s.append(';');
                }
                s.append(items.get(k));
            }
            if (s.length() <= CLIMB_MAX_CHARS || items.isEmpty()) {
                return s.toString();
            }
            int low = 0;
            for (int k = 1; k < kept.size(); k++) {
                if (kept.get(k).gain < kept.get(low).gain) {
                    low = k;
                }
            }
            items.remove(low);
            kept.remove(low);
        }
    }

    private static int digit(char ch) {
        int v = ALPHABET.indexOf(ch);
        if (v < 0) {
            throw new IllegalArgumentException("bad character");
        }
        return v;
    }

    /** "e1;<count>;<data>" -> metres. Throws IllegalArgumentException. */
    static int[] decodeElevation(String e) {
        String[] part = e.split(";", 3);
        if (part.length != 3 || !part[0].equals("e1") || part[2].length() != 2L * Integer.parseInt(part[1])) {
            throw new IllegalArgumentException("bad elevation string");
        }
        int[] out = new int[part[2].length() / 2];
        for (int i = 0; i < out.length; i++) {
            out[i] = digit(part[2].charAt(2 * i)) * 64 + digit(part[2].charAt(2 * i + 1)) - ELEV_OFFSET;
        }
        return out;
    }

    /** "c1;<unit>;<climb>;..." -> climbs in metres. Throws IllegalArgumentException. */
    static List<Climb> decodeClimbs(String c) {
        String[] part = c.split(";");
        if (part.length < 2 || !part[0].equals("c1")) {
            throw new IllegalArgumentException("bad climbs string");
        }
        int unit = Integer.parseInt(part[1]);
        List<Climb> out = new ArrayList<Climb>();
        for (int i = 2; i < part.length; i++) {
            String s = part[i];
            if (s.length() == 0) {
                continue;
            }
            if (s.length() < 7) {
                throw new IllegalArgumentException("bad climbs string");
            }
            Climb k = new Climb();
            k.start = (digit(s.charAt(0)) * 64 + digit(s.charAt(1))) * unit;
            k.len = (digit(s.charAt(2)) * 64 + digit(s.charAt(3))) * unit;
            k.gain = digit(s.charAt(4)) * 64 + digit(s.charAt(5));
            k.max = digit(s.charAt(6));
            k.bins = new int[s.length() - 7];
            for (int b = 0; b < k.bins.length; b++) {
                k.bins[b] = digit(s.charAt(7 + b)) - 8;
            }
            out.add(k);
        }
        return out;
    }
}
