package io.github.drucewihlis.edgephone;

import java.io.IOException;
import java.io.UnsupportedEncodingException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * Port of server/surface.py with identical output: Valhalla map matching (Overpass as fallback) -> "s1;A120R30...".
 * The HTTP is the caller's (Http). compute() blocks for seconds: not on the main thread. Never logs coordinates.
 */
final class Surface {
    static final class Prep {
        double[][] shape;   // {lat, lon}
        double[] cum;       // m
    }

    interface Http {
        /** The body of a 200; throws Status for other codes, IOException for network trouble. */
        byte[] post(String url, String contentType, byte[] body) throws IOException;
    }

    static final class Status extends IOException {
        final int code;

        Status(int code) {
            super("HTTP " + code);
            this.code = code;
        }
    }

    interface Sleeper {
        void sleep(double seconds);
    }

    /** Replaced in tests. */
    static Sleeper sleeper = new Sleeper() {
        @Override
        public void sleep(double seconds) {
            try {
                Thread.sleep((long) Math.ceil(seconds * 1000));
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
            }
        }
    };

    static final String VALHALLA_URL = "https://valhalla1.openstreetmap.de/trace_attributes";
    static final String OVERPASS_URL = "https://overpass-api.de/api/interpreter";

    private static final double MIN_INTERVAL = 1.1;
    private static final int RETRIES = 2;
    private static final double BACKOFF = 2.0;
    private static final double STEP_M = 120.0;
    private static final double CORNER_TOL_M = 5.0;
    private static final double MAX_GAP_M = 150.0;
    private static final int CHUNK = 800;
    private static final int CHUNK_OVERLAP = 3;
    private static final int OVERPASS_CHUNK = 150;
    private static final double MATCH_M = 25.0;
    private static final double MIN_RUN_M = 50.0;
    private static final int MAX_STRING = 400;
    private static final double CELL = 0.0005;
    private static final double RAD = Math.PI / 180.0;

    private static Set<String> set(String words) {
        return new HashSet<String>(Arrays.asList(words.split(" ")));
    }

    private static final Set<String> PATH_USES = set("path mountain_bike footway bridleway pedestrian sidewalk steps elevator");
    private static final Set<String> ASPHALT = set("asphalt paved concrete:lanes chipseal metal");
    private static final Set<String> ROUGH = set("paving_stones sett cobblestone unhewn_cobblestone concrete:plates bricks brick"
            + " metal_grid wood");
    private static final Set<String> GRAVEL = set("gravel fine_gravel compacted pebblestone unpaved rock");
    private static final Set<String> TRAIL = set("dirt ground earth mud sand grass grass_paver woodchips snow ice");
    private static final Set<String> BAD = set("intermediate bad very_bad horrible very_horrible impassable");
    private static final Set<String> ROADS = set("motorway trunk primary secondary tertiary unclassified residential"
            + " living_street service road cycleway motorway_link trunk_link primary_link secondary_link tertiary_link");

    // ---- downsampling
    static Prep prepare(List<double[]> pts) {
        int size = pts.size();
        double[][] kept = new double[size][];
        double[] dist = new double[size];
        double[] last = pts.get(0);
        kept[0] = last;
        int n = 1;
        for (int i = 1; i < size; i++) {
            double[] p = pts.get(i);
            double d = Profile.haversine(last[0], last[1], p[0], p[1]);
            if (d < 0.5) {
                continue;
            }
            dist[n] = dist[n - 1] + d;
            kept[n++] = p;
            last = p;
        }
        double kx = 111320.0 * Math.cos(kept[0][0] * RAD);
        double ky = 110574.0;
        double[] x = new double[n];
        double[] y = new double[n];
        for (int i = 0; i < n; i++) {
            x[i] = kept[i][1] * kx;
            y[i] = kept[i][0] * ky;
        }
        boolean[] keep = new boolean[n];
        keep[0] = true;
        keep[n - 1] = true;
        ArrayList<int[]> stack = new ArrayList<int[]>();
        stack.add(new int[] {0, n - 1});
        while (!stack.isEmpty()) {   // Douglas-Peucker: the corners
            int[] top = stack.remove(stack.size() - 1);
            int a = top[0];
            int b = top[1];
            if (b - a < 2) {
                continue;
            }
            double ax = x[a];
            double ay = y[a];
            double dx = x[b] - ax;
            double dy = y[b] - ay;
            double ln = hypot(dx, dy);
            double far = -1.0;
            int fi = a;
            for (int i = a + 1; i < b; i++) {
                double px = x[i] - ax;
                double py = y[i] - ay;
                double d = ln > 0 ? Math.abs(px * dy - py * dx) / ln : hypot(px, py);
                if (d > far) {
                    far = d;
                    fi = i;
                }
            }
            if (far > CORNER_TOL_M) {
                keep[fi] = true;
                stack.add(new int[] {a, fi});
                stack.add(new int[] {fi, b});
            }
        }
        int[] out = new int[n];
        int m = 1;
        for (int i = 1; i < n; i++) {
            if (!keep[i]) {
                continue;
            }
            if (dist[i] - dist[out[m - 1]] > MAX_GAP_M) {   // long straight gaps: points about every STEP_M
                for (int j = out[m - 1] + 1; j < i; j++) {
                    if (dist[j] - dist[out[m - 1]] >= STEP_M && dist[i] - dist[j] >= STEP_M / 2) {
                        out[m++] = j;
                    }
                }
            }
            out[m++] = i;
        }
        Prep prep = new Prep();
        prep.shape = new double[m][];
        prep.cum = new double[m];
        for (int k = 0; k < m; k++) {
            prep.shape[k] = new double[] {kept[out[k]][0], kept[out[k]][1]};
            prep.cum[k] = dist[out[k]];
        }
        return prep;
    }

    /** math.hypot of CPython 3.10+ (Math.hypot can differ in the last bit). */
    static double hypot(double a, double b) {
        a = Math.abs(a);
        b = Math.abs(b);
        double max = a > b ? a : b;
        if (max == 0.0 || Double.isInfinite(max) || Double.isNaN(max)) {
            return max;
        }
        int exp = Math.getExponent(max) + 1;
        if (exp < -1000 || exp > 1000) {
            return Math.hypot(a, b);
        }
        double scale = Math.scalb(1.0, -exp);
        double csum = 1.0;
        double frac1 = 0.0;
        double frac2 = 0.0;
        for (int i = 0; i < 2; i++) {
            double v = (i == 0 ? a : b) * scale;
            double hi = v * v;
            frac1 += mulError(v, v, hi);
            double sum = csum + hi;
            frac2 += (csum - sum) + hi;
            csum = sum;
        }
        double h = Math.sqrt(csum - 1.0 + (frac1 + frac2));
        double pr = -h * h;
        frac1 += mulError(-h, h, pr);
        double sum = csum + pr;
        frac2 += (csum - sum) + pr;
        csum = sum;
        double rest = csum - 1.0 + (frac1 + frac2);
        h += rest / (2.0 * h);
        return h / scale;
    }

    /** x * y - product, exactly (Dekker; Java 8 has no fma). */
    private static double mulError(double x, double y, double product) {
        double t = x * 134217729.0;
        double xh = t - (t - x);
        double xl = x - xh;
        t = y * 134217729.0;
        double yh = t - (t - y);
        double yl = y - yh;
        return ((xh * yh - product) + xh * yl + xl * yh) + xl * yl;
    }

    private static List<int[]> chunkRanges(int n, int size, int overlap) {
        List<int[]> out = new ArrayList<int[]>();
        if (n <= size) {
            out.add(new int[] {0, n});
            return out;
        }
        int s = 0;
        while (true) {
            int e = Math.min(n, s + size);
            out.add(new int[] {s, e});
            if (e >= n) {
                return out;
            }
            s = e - overlap;
        }
    }

    // ---- HTTP
    private static final Object THROTTLE = new Object();
    private static boolean requested;
    private static long lastRequest;   // System.nanoTime()

    private static Object requestJson(Http http, String url, String body, String contentType) throws IOException {
        byte[] bytes = body.getBytes("UTF-8");
        String err = "";
        for (int attempt = 0; attempt <= RETRIES; attempt++) {
            synchronized (THROTTLE) {
                if (requested) {
                    double wait = MIN_INTERVAL - (System.nanoTime() - lastRequest) / 1e9;
                    if (wait > 0) {
                        sleeper.sleep(wait);
                    }
                }
                requested = true;
                lastRequest = System.nanoTime();
            }
            byte[] data = null;
            try {
                data = http.post(url, contentType, bytes);
            } catch (Status e) {
                err = e.getMessage();
                if (e.code < 500 && e.code != 429) {
                    break;
                }
            } catch (IOException e) {
                err = e.getClass().getSimpleName();
            } catch (IllegalArgumentException e) {
                err = e.getClass().getSimpleName();
            }
            if (data != null) {
                String text = new String(data, "UTF-8");
                return Json.parse(text.startsWith("\ufeff") ? text.substring(1) : text);   // bad JSON: no retry
            }
            if (attempt < RETRIES) {
                sleeper.sleep(BACKOFF * (1 << attempt));
            }
        }
        throw new IOException(err);
    }

    // ---- Valhalla
    private static char valhallaCategory(Object surface, Object use) {
        String s = lower(surface);
        String u = lower(use);
        if (s.equals("paved_smooth") || s.equals("paved")) {
            return 'A';
        }
        if (s.equals("paved_rough")) {
            return 'R';
        }
        if (s.equals("compacted") || s.equals("gravel")) {
            return PATH_USES.contains(u) ? 'T' : 'G';
        }
        if (s.equals("dirt") || s.equals("path")) {
            return 'T';
        }
        return 'U';
    }

    private static String lower(Object o) {
        if (o == null || Boolean.FALSE.equals(o)) {
            return "";
        }
        String s = (String) o;
        StringBuilder b = new StringBuilder(s.length());   // not by the phone's locale
        for (int i = 0; i < s.length(); i++) {
            b.append(Character.toLowerCase(s.charAt(i)));
        }
        return b.toString();
    }

    /** repr(round(v, 6)). */
    private static String coordinate(double v) {
        double r = new BigDecimal(v).setScale(6, RoundingMode.HALF_EVEN).doubleValue();
        boolean negative = v < 0 || 1 / v < 0;
        if (r == 0) {
            return negative ? "-0.0" : "0.0";
        }
        BigDecimal d = BigDecimal.valueOf(r).stripTrailingZeros();
        if (Math.abs(r) < 1e-4) {
            String digits = d.unscaledValue().abs().toString();
            int exp = d.scale() - digits.length() + 1;
            String mantissa = digits.length() == 1 ? digits : digits.charAt(0) + "." + digits.substring(1);
            return (negative ? "-" : "") + mantissa + "e-" + (exp < 10 ? "0" : "") + exp;
        }
        String s = d.toPlainString();
        return s.indexOf('.') < 0 ? s + ".0" : s;
    }

    private static char[] valhallaChunk(Http http, double[][] shape, int from, int to) throws IOException {
        StringBuilder q = new StringBuilder("{\"shape\": [");
        for (int i = from; i < to; i++) {
            q.append(i > from ? ", " : "").append("{\"lat\": ").append(coordinate(shape[i][0]))
                    .append(", \"lon\": ").append(coordinate(shape[i][1])).append('}');
        }
        q.append("], \"costing\": \"bicycle\", \"shape_match\": \"map_snap\", \"filters\": {\"action\": \"include\", ")
                .append("\"attributes\": [\"edge.surface\", \"edge.use\", \"edge.length\", \"matched.type\", ")
                .append("\"matched.edge_index\", \"matched.distance_along_edge\"]}}");
        Map<?, ?> res = (Map<?, ?>) requestJson(http, VALHALLA_URL, q.toString(), "application/json");
        char[] cats = matchPoints(to - from, list(res.get("edges")), list(res.get("matched_points")));
        for (char c : cats) {
            if (c != 0) {
                return cats;
            }
        }
        throw new IOException("no edges");
    }

    /**
     * Per segment the category that covers most of the matched path between points i and i + 1, or 0. Edges are tied to
     * our points through matched_points (one per point sent): the shape indices of an edge count the points of
     * Valhalla's own path geometry, not ours.
     */
    private static char[] matchPoints(int n, List<?> edges, List<?> matched) {
        char[] cats = new char[n - 1];
        if (matched.size() != n) {
            return cats;
        }
        double[] start = new double[edges.size() + 1];   // km along the matched path where each edge begins
        for (int k = 0; k < edges.size(); k++) {
            start[k + 1] = start[k] + number(((Map<?, ?>) edges.get(k)).get("length"));
        }
        int[] edge = new int[n];                         // -1 = not matched
        double[] at = new double[n];                     // km along the path
        for (int i = 0; i < n; i++) {
            Map<?, ?> m = (Map<?, ?>) matched.get(i);
            Object k = m.get("edge_index");
            double d = isInt(k) ? (Double) k : -1;
            if ("unmatched".equals(m.get("type")) || d < 0 || d >= edges.size()) {
                edge[i] = -1;
                continue;
            }
            edge[i] = (int) d;
            at[i] = start[edge[i]] + number(m.get("distance_along_edge")) * number(((Map<?, ?>) edges.get(edge[i])).get("length"));
        }
        for (int i = 0; i < n - 1; i++) {
            if (edge[i] < 0 || edge[i + 1] < 0) {
                continue;
            }
            Map<Character, Double> got = new LinkedHashMap<Character, Double>();
            for (int k = edge[i]; k <= edge[i + 1]; k++) {
                double km = Math.min(at[i + 1], start[k + 1]) - Math.max(at[i], start[k]);
                if (km > 0) {
                    char c = category((Map<?, ?>) edges.get(k));
                    Double had = got.get(c);
                    got.put(c, (had == null ? 0 : had) + km);
                }
            }
            char best = category((Map<?, ?>) edges.get(edge[i]));
            double most = 0;
            for (Map.Entry<Character, Double> g : got.entrySet()) {
                if (g.getValue() > most) {
                    most = g.getValue();
                    best = g.getKey();
                }
            }
            cats[i] = best;
        }
        return cats;
    }

    private static char category(Map<?, ?> edge) {
        return valhallaCategory(edge.get("surface"), edge.get("use"));
    }

    private static double number(Object o) {
        return o instanceof Double ? (Double) o : 0;
    }

    private static boolean isInt(Object o) {
        return o instanceof Double && ((Double) o).doubleValue() == Math.rint(((Double) o).doubleValue());
    }

    private static List<?> list(Object o) {
        return o == null ? new ArrayList<Object>() : (List<?>) o;
    }

    // ---- Overpass matcher
    private static char osmCategory(Map<?, ?> tags) {
        Object surface = tags.containsKey("surface") ? tags.get("surface") : "";
        Object hw = tags.containsKey("highway") ? tags.get("highway") : "";
        boolean bad = BAD.contains(tags.get("smoothness"));
        Object tt = tags.get("tracktype");
        if (ASPHALT.contains(surface) || "concrete".equals(surface)) {
            return bad ? 'R' : 'A';
        }
        if (ROUGH.contains(surface)) {
            return 'R';
        }
        if (GRAVEL.contains(surface)) {
            return 'G';
        }
        if (TRAIL.contains(surface)) {
            return 'T';
        }
        if ("grade1".equals(tt) || "grade2".equals(tt)) {
            return 'G';
        }
        if ("grade3".equals(tt) || "grade4".equals(tt) || "grade5".equals(tt)) {
            return 'T';
        }
        if ("track".equals(hw)) {
            Object scale = tags.get("mtb:scale");
            return scale != null && !"".equals(scale) || "no".equals(tags.get("bicycle")) ? 'T' : 'G';
        }
        if ("path".equals(hw) || "bridleway".equals(hw)) {
            return 'T';
        }
        if ("footway".equals(hw)) {
            Object f = tags.get("footway");
            return "sidewalk".equals(f) || "crossing".equals(f) ? 'A' : 'T';
        }
        if (ROADS.contains(hw) || "pedestrian".equals(hw)) {
            return bad ? 'R' : 'A';
        }
        return 'U';
    }

    private static final class Segment {
        double sx;
        double sy;
        double ex;
        double ey;
        char cat;
    }

    private static long cell(double v, double size) {
        return (long) Profile.floorDiv(v, size);
    }

    private static Long key(long cx, long cy) {
        return Long.valueOf(cx << 32 ^ (cy & 0xffffffffL));
    }

    private static char[] matchWays(double[][] shape, List<?> elements) {
        double kx = 111320.0 * Math.cos(shape[0][0] * RAD);
        double ky = 110574.0;
        double wx = CELL * kx;
        double wy = CELL * ky;
        long minX = Long.MAX_VALUE;
        long minY = Long.MAX_VALUE;
        long maxX = Long.MIN_VALUE;
        long maxY = Long.MIN_VALUE;
        for (double[] p : shape) {
            long cx = cell(p[1] * kx, wx);
            long cy = cell(p[0] * ky, wy);
            minX = Math.min(minX, cx);
            minY = Math.min(minY, cy);
            maxX = Math.max(maxX, cx);
            maxY = Math.max(maxY, cy);
        }
        minX--;   // only cells near the track matter
        minY--;
        maxX++;
        maxY++;
        Map<Long, List<Segment>> grid = new HashMap<Long, List<Segment>>();
        for (Object o : elements) {
            Map<?, ?> el = (Map<?, ?>) o;
            List<?> geom = list(el.get("geometry"));
            Map<?, ?> tags = el.get("tags") == null ? new HashMap<Object, Object>() : (Map<?, ?>) el.get("tags");
            if (!"way".equals(el.get("type")) || geom.size() < 2) {
                continue;
            }
            char cat = osmCategory(tags);
            double[] px = new double[geom.size()];
            double[] py = new double[geom.size()];
            for (int i = 0; i < px.length; i++) {
                Map<?, ?> g = (Map<?, ?>) geom.get(i);
                px[i] = ((Double) g.get("lon")).doubleValue() * kx;
                py[i] = ((Double) g.get("lat")).doubleValue() * ky;
            }
            for (int i = 0; i + 1 < px.length; i++) {
                Segment s = new Segment();
                s.sx = px[i];
                s.sy = py[i];
                s.ex = px[i + 1];
                s.ey = py[i + 1];
                s.cat = cat;
                long x1 = Math.min(cell(Math.max(s.sx, s.ex), wx), maxX);
                long y1 = Math.min(cell(Math.max(s.sy, s.ey), wy), maxY);
                for (long cx = Math.max(cell(Math.min(s.sx, s.ex), wx), minX); cx <= x1; cx++) {
                    for (long cy = Math.max(cell(Math.min(s.sy, s.ey), wy), minY); cy <= y1; cy++) {
                        List<Segment> at = grid.get(key(cx, cy));
                        if (at == null) {
                            at = new ArrayList<Segment>();
                            grid.put(key(cx, cy), at);
                        }
                        at.add(s);
                    }
                }
            }
        }
        char[] out = new char[shape.length - 1];
        Set<Segment> seen = new HashSet<Segment>();
        for (int i = 0; i < out.length; i++) {
            double ax = shape[i][1] * kx;
            double ay = shape[i][0] * ky;
            double bx = shape[i + 1][1] * kx;
            double by = shape[i + 1][0] * ky;
            double mx = (ax + bx) / 2;
            double my = (ay + by) / 2;
            double tb = Math.atan2(by - ay, bx - ax);
            double best = Double.POSITIVE_INFINITY;
            long cx = cell(mx, wx);
            long cy = cell(my, wy);
            seen.clear();
            for (long gx = cx - 1; gx <= cx + 1; gx++) {
                for (long gy = cy - 1; gy <= cy + 1; gy++) {
                    List<Segment> at = grid.get(key(gx, gy));
                    if (at == null) {
                        continue;
                    }
                    for (Segment s : at) {
                        if (!seen.add(s)) {
                            continue;
                        }
                        double dx = s.ex - s.sx;
                        double dy = s.ey - s.sy;
                        double ln2 = dx * dx + dy * dy;
                        double t = ln2 == 0 ? 0.0 : Math.max(0.0, Math.min(1.0, ((mx - s.sx) * dx + (my - s.sy) * dy) / ln2));
                        double d = hypot(mx - (s.sx + t * dx), my - (s.sy + t * dy));
                        if (d > MATCH_M) {
                            continue;
                        }
                        double ang = Math.abs(Math.atan2(dy, dx) - tb) % Math.PI;
                        ang = Math.min(ang, Math.PI - ang);
                        double score = d + ang * 20.0;
                        if (score < best) {
                            best = score;
                            out[i] = s.cat;
                        }
                    }
                }
            }
        }
        return out;
    }

    /** "%.5f" of Python: the exact binary value, half even, the sign of a negative zero kept. */
    private static String fixed5(double v) {
        String s = new BigDecimal(v).setScale(5, RoundingMode.HALF_EVEN).toPlainString();
        return (v < 0 || 1 / v < 0) && !s.startsWith("-") ? "-" + s : s;
    }

    private static String quote(String s) throws UnsupportedEncodingException {
        StringBuilder b = new StringBuilder();
        for (byte x : s.getBytes("UTF-8")) {
            char c = (char) (x & 0xff);
            if (c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || c >= '0' && c <= '9' || "_.-~/".indexOf(c) >= 0) {
                b.append(c);
            } else {
                b.append('%').append("0123456789ABCDEF".charAt(c >> 4)).append("0123456789ABCDEF".charAt(c & 15));
            }
        }
        return b.toString();
    }

    private static char[] overpassChunk(Http http, double[][] shape) throws IOException {
        double south = shape[0][0];
        double north = south;
        double west = shape[0][1];
        double east = west;
        for (double[] p : shape) {
            south = p[0] < south ? p[0] : south;
            north = p[0] > north ? p[0] : north;
            west = p[1] < west ? p[1] : west;
            east = p[1] > east ? p[1] : east;
        }
        double pad = 0.0004;
        String q = "[out:json][timeout:60];way[highway](" + fixed5(south - pad) + "," + fixed5(west - pad) + ","
                + fixed5(north + pad) + "," + fixed5(east + pad) + ");out geom tags;";
        Map<?, ?> res = (Map<?, ?>) requestJson(http, OVERPASS_URL, "data=" + quote(q), "application/x-www-form-urlencoded");
        return matchWays(shape, list(res.get("elements")));
    }

    private static char[] overpassPart(Http http, double[][] shape) {
        char[] out = new char[shape.length - 1];
        int at = 0;
        boolean any = false;
        for (int[] r : chunkRanges(shape.length, OVERPASS_CHUNK, 1)) {
            try {
                char[] part = overpassChunk(http, Arrays.copyOfRange(shape, r[0], r[1]));
                System.arraycopy(part, 0, out, at, part.length);
            } catch (Exception e) {
                // these segments stay unknown
            }
            at += r[1] - r[0] - 1;
        }
        for (char c : out) {
            any |= c != 0;
        }
        return any ? out : null;
    }

    // ---- assembly
    /** The "s1;..." string, or null when it failed. Never throws. */
    static String compute(Prep prep, Http http) {
        try {
            int n = prep.shape.length;
            char[] seg = new char[n - 1];
            boolean anyOk = false;
            for (int[] r : chunkRanges(n, CHUNK, CHUNK_OVERLAP)) {
                char[] part;
                try {
                    part = valhallaChunk(http, prep.shape, r[0], r[1]);
                } catch (Exception e) {
                    part = overpassPart(http, Arrays.copyOfRange(prep.shape, r[0], r[1]));
                }
                if (part == null) {
                    continue;
                }
                anyOk = true;
                for (int i = 0; i < part.length; i++) {
                    if (part[i] != 0) {
                        seg[r[0] + i] = part[i];
                    }
                }
            }
            if (!anyOk) {
                return null;
            }
            List<Run> runs = new ArrayList<Run>(seg.length);
            for (int i = 0; i < seg.length; i++) {
                runs.add(new Run(seg[i] == 0 ? 'U' : seg[i], prep.cum[i + 1] - prep.cum[i]));
            }
            String s = encode(runs, prep.cum[n - 1]);
            for (int i = 3; i < s.length(); i++) {
                if ("ARGT".indexOf(s.charAt(i)) >= 0) {
                    return s;
                }
            }
            return null;
        } catch (Exception e) {
            return null;
        }
    }

    // ---- encoding
    private static final class Run {
        final char cat;
        final double len;   // metres, later whole units of 10 m

        Run(char cat, double len) {
            this.cat = cat;
            this.len = len;
        }
    }

    private static List<Run> mergeEqual(List<Run> runs) {
        List<Run> out = new ArrayList<Run>(runs.size());
        for (Run r : runs) {
            Run last = out.isEmpty() ? null : out.get(out.size() - 1);
            if (last != null && last.cat == r.cat) {
                out.set(out.size() - 1, new Run(r.cat, last.len + r.len));
            } else if (r.len > 0 || last == null) {
                out.add(r);
            }
        }
        return out;
    }

    /** Merge the shortest run into its longer neighbour while it is short or (limit >= 0) the string is too long. */
    private static List<Run> absorb(List<Run> runs, double minLen, int limit) {
        runs = mergeEqual(runs);
        while (runs.size() > 1) {
            int i = 0;
            for (int k = 1; k < runs.size(); k++) {
                if (runs.get(k).len < runs.get(i).len) {
                    i = k;
                }
            }
            if (runs.get(i).len >= minLen && (limit < 0 || render(runs).length() <= limit)) {
                break;
            }
            double left = i > 0 ? runs.get(i - 1).len : -1;
            double right = i + 1 < runs.size() ? runs.get(i + 1).len : -1;
            int j = left >= right ? i - 1 : i + 1;
            Run merged = new Run(runs.get(j).cat, runs.get(i).len + runs.get(j).len);
            int lo = Math.min(i, j);
            runs.set(lo, merged);
            runs.remove(lo + 1);
            runs = mergeEqual(runs);
        }
        return runs;
    }

    private static String render(List<Run> runs) {
        StringBuilder b = new StringBuilder("s1;");
        for (Run r : runs) {
            b.append(r.cat).append((long) r.len);
        }
        return b.toString();
    }

    private static String encode(List<Run> runs, double totalM) {
        runs = absorb(runs, MIN_RUN_M, -1);
        long totalU = Math.max(1, (long) Math.rint(totalM / 10.0));
        double cum = 0.0;
        long prev = 0;
        List<Run> units = new ArrayList<Run>(runs.size());
        for (int k = 0; k < runs.size(); k++) {
            cum += runs.get(k).len;
            long b = k == runs.size() - 1 ? totalU
                    : Math.min(totalU, (long) Math.rint(cum * totalU / Math.max(totalM, 1e-9)));
            if (b - prev > 0) {
                units.add(new Run(runs.get(k).cat, b - prev));
            }
            prev = b;
        }
        if (units.isEmpty()) {
            units.add(new Run('U', totalU));
        }
        return render(absorb(units, 0, MAX_STRING));
    }

    /** "s1;A120R30" -> {category char, units}. Throws IllegalArgumentException. */
    static List<int[]> decode(String s) {
        if (!s.startsWith("s1;")) {
            throw new IllegalArgumentException("bad surface string");
        }
        List<int[]> out = new ArrayList<int[]>();
        char cur = 0;
        int from = 3;
        for (int i = 3; i <= s.length(); i++) {
            char ch = i < s.length() ? s.charAt(i) : 0;
            if (i < s.length() && Character.isDigit(ch)) {
                continue;
            }
            if (cur != 0) {
                out.add(new int[] {cur, Integer.parseInt(s.substring(from, i))});
            }
            cur = ch;
            from = i + 1;
        }
        return out;
    }
}
