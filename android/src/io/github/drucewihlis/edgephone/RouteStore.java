package io.github.drucewihlis.edgephone;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Collections;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * The routes on the phone, one small JSON file each, and the reply for the Edge: the same as GET /v1/routes of the server
 * (server/README.md). A route stays until the rider deletes it. No Android classes here, so it is tested on a plain JVM (android/test).
 */
final class RouteStore {
    static final int MAX_RESPONSE = 4500;        // bytes, as on the server: the background of the Edge takes ~8 KB
    static final int LIMIT = 8;                  // routes the Edge keeps
    private static final int SURFACE_VERSION = 2;  // raise it when stored surface strings must not be trusted any more
    private static final int SURFACE_ROOM = 400;   // bytes a surface string can take (server/surface.py MAX_STRING)
    private static final long PENDING_S = 600;   // a surface not there after this long: the Edge stops waiting for it
    static final String PENDING = "pending", OK = "ok", FAILED = "failed";

    static final class Route {
        String id, name, p, e, t, c, s;
        String surface = PENDING;      // PENDING, OK or FAILED
        int len, asc, hi, lo;
        long changed;                  // epoch s: the newest go to the Edge first ("Put it on my Unf*cked screen" makes it new)
        long added;                    // epoch s: the order of the list, the last added on top
        long surfaceAt;                // epoch s of the last try to look up the surface
        boolean taken;                 // the Edge has fetched it as it is now
        boolean off;                   // the rider left it on the phone: not for the Edge
        Surface.Prep prep;             // what the surface is looked up from; null once it is there

        List<Profile.Climb> climbs() {
            return Profile.decodeClimbs(c);
        }
    }

    private final File dir;
    private List<Route> all;           // newest first

    RouteStore(File dir) {
        this.dir = dir;
    }

    synchronized List<Route> list() {
        if (all == null) {
            all = new ArrayList<Route>();
            File[] files = dir.listFiles();
            for (int i = 0; files != null && i < files.length; i++) {
                if (files[i].getName().endsWith(".json")) {
                    try {
                        all.add(fromJson(read(files[i])));
                    } catch (IOException e) {
                        // unreadable: the others still work
                    } catch (RuntimeException e) {
                        // damaged: the same
                    }
                }
            }
            sort();
        }
        return new ArrayList<Route>(all);
    }

    synchronized Route get(String id) {
        for (Route r : list()) {
            if (r.id.equals(id)) {
                return r;
            }
        }
        return null;
    }

    /** A new route. The same track added again takes the place of the old one. */
    synchronized Route add(List<double[]> pts, String name, long now) throws Gpx.BadGpx, IOException {
        Profile p = Profile.build(pts);
        Route r = new Route();
        r.name = cleanName(name);
        r.len = p.len;
        r.asc = p.asc;
        r.hi = p.hi;
        r.lo = p.lo;
        r.p = p.p;
        r.e = p.e;
        r.t = p.t;
        r.c = p.c;
        r.prep = Surface.prepare(pts);
        r.added = r.changed = now;
        for (Route old : list()) {
            r.added = Math.max(r.added, old.added + 1);        // on top, whatever the clock says
            r.changed = Math.max(r.changed, old.changed + 1);
            if (old.len == r.len && old.t.equals(r.t) && old.e.equals(r.e)) {
                r.id = old.id;
                if (OK.equals(old.surface)) {
                    r.surface = OK;
                    r.s = old.s;
                    r.prep = null;
                }
            }
        }
        if (r.id == null) {
            long n = now;
            while (get(Long.toString(n, 36)) != null) {
                n++;
            }
            r.id = Long.toString(n, 36);
        }
        put(r);
        return r;
    }

    /** Writes a route, new or changed (also the Undo of delete). */
    synchronized void put(Route r) throws IOException {
        list();
        if (!dir.isDirectory() && !dir.mkdirs()) {
            throw new IOException("no folder for the routes");
        }
        File tmp = new File(dir, r.id + ".tmp"), file = new File(dir, r.id + ".json");
        FileOutputStream out = new FileOutputStream(tmp);
        try {
            out.write(toJson(r).getBytes("UTF-8"));
            out.getFD().sync();
        } finally {
            out.close();
        }
        if (!tmp.renameTo(file)) {
            throw new IOException("cannot save the route");
        }
        remove(r.id);
        all.add(r);
        sort();
    }

    synchronized Route delete(String id) {
        Route r = get(id);
        if (r != null) {
            new File(dir, id + ".json").delete();
            remove(id);
        }
        return r;
    }

    /** First in line for the Edge again. */
    synchronized void toFront(String id, long now) throws IOException {
        Route r = get(id);
        if (r != null) {
            long last = now;
            for (Route other : list()) {
                last = Math.max(last, other.changed + 1);
            }
            r.changed = last;
            r.taken = false;
            r.off = false;
            put(r);
        }
    }

    /** The next route whose surface is missing and was not tried in the last `pause` seconds, or null. */
    synchronized Route wantsSurface(long now, long pause) {
        for (Route r : list()) {
            if (!OK.equals(r.surface) && r.prep != null && (r.surfaceAt > now || now - r.surfaceAt >= pause)) {
                return r;
            }
        }
        return null;
    }

    synchronized void surfaceStarted(String id, long now) throws IOException {
        Route r = get(id);
        if (r != null) {
            r.surface = PENDING;
            r.surfaceAt = now;
            put(r);
        }
    }

    /** s = null: no luck this time. A route deleted meanwhile is simply not found. */
    synchronized void surfaceDone(String id, String s) throws IOException {
        Route r = get(id);
        if (r != null) {
            r.surface = s != null ? OK : FAILED;
            r.s = s;
            if (s != null) {
                r.prep = null;
                r.taken = false;
            }
            put(r);
        }
    }

    // ---- the reply for the Edge

    static final class Reply {
        String body;
        List<Route> routes = new ArrayList<Route>();     // the ones in it, as they were
    }

    private static Map<String, Object> item(Route r, long now) {
        Map<String, Object> m = new LinkedHashMap<String, Object>();
        m.put("id", r.id);
        m.put("name", r.name);
        m.put("len", r.len);
        m.put("asc", r.asc);
        m.put("p", r.p);
        m.put("e", r.e);
        m.put("t", r.t);
        m.put("changed", r.changed);
        m.put("hi", r.hi);
        m.put("lo", r.lo);
        m.put("c", r.c);
        if (OK.equals(r.surface)) {
            m.put("s", r.s);
        } else if (PENDING.equals(r.surface) && now - Math.max(r.changed, r.surfaceAt) < PENDING_S) {
            m.put("sp", 1);
        }
        return m;
    }

    private static String body(List<Map<String, Object>> items, boolean used) {
        Map<String, Object> all = new LinkedHashMap<String, Object>();
        all.put("v", 1);
        all.put("routes", items);
        all.put("paired", true);
        all.put("app", used ? 1 : 0);
        return Json.write(all);
    }

    /**
     * used = the rider keeps routes in this app ("app":1): then the Edge does not ask the server, also when the list is empty. fit_routes of
     * the server: until it fits, the climbs go from the older routes, then their surface, then the oldest routes.
     */
    synchronized Reply reply(int limit, boolean used, long now) {
        Reply out = new Reply();
        List<Map<String, Object>> items = new ArrayList<Map<String, Object>>();
        List<Route> newest = list();
        Collections.sort(newest, new Comparator<Route>() {
            @Override
            public int compare(Route a, Route b) {
                return Long.compare(b.changed, a.changed);
            }
        });
        for (Route r : newest) {
            if (r.off) {
                continue;
            }
            if (items.size() >= Math.min(limit, LIMIT)) {
                break;
            }
            Map<String, Object> m = item(r, now);
            items.add(m);
            out.routes.add(r);
        }
        while (true) {
            out.body = body(items, used);
            if (items.isEmpty() || utf8(out.body) <= MAX_RESPONSE) {
                return out;
            }
            if (!drop(items, "c", 1) && !drop(items, "s", 1) && !(items.size() == 1 && drop(items, "s", 0))) {
                items.remove(items.size() - 1);
                out.routes.remove(out.routes.size() - 1);
            }
        }
    }

    /** Takes `key` off the oldest route that has it, but not off the first `from`. */
    private static boolean drop(List<Map<String, Object>> items, String key, int from) {
        for (int i = items.size() - 1; i >= from; i--) {
            if (items.get(i).remove(key) != null) {
                return true;
            }
        }
        return false;
    }

    /** The Edge has got this reply. */
    synchronized void taken(Reply reply) {
        for (Route r : reply.routes) {
            if (!r.taken && get(r.id) == r) {
                r.taken = true;
                try {
                    put(r);
                } catch (IOException e) {
                    // only the text on the screen of the phone depends on it
                }
            }
        }
    }

    /**
     * Do all of these reach the Edge complete, climbs and surface included? The room of a surface not there yet is kept free, so the
     * answer does not change when it arrives.
     */
    synchronized boolean whole(List<Route> routes, long now) {
        if (routes.size() > LIMIT) {
            return false;
        }
        List<Map<String, Object>> items = new ArrayList<Map<String, Object>>();
        int room = 0;
        for (Route r : routes) {
            Map<String, Object> m = item(r, now);
            if (!OK.equals(r.surface)) {
                m.remove("sp");
                room += SURFACE_ROOM;
            }
            items.add(m);
        }
        return utf8(body(items, true)) + room <= MAX_RESPONSE;
    }

    /** The routes meant for the Edge, the last added on top. */
    synchronized List<Route> chosen() {
        List<Route> out = list();
        for (int i = out.size() - 1; i >= 0; i--) {
            if (out.get(i).off) {
                out.remove(i);
            }
        }
        return out;
    }

    /** The rider has to pick: not all the routes meant for the Edge fit on it. */
    synchronized boolean crowded(long now) {
        return !whole(chosen(), now);
    }

    /** These go to the Edge, all the others stay on the phone. */
    synchronized void choose(Collection<String> ids) throws IOException {
        for (Route r : list()) {
            boolean off = !ids.contains(r.id);
            if (r.off != off) {
                r.off = off;
                r.taken = false;
                put(r);
            }
        }
    }

    // ---- small things

    static String cleanName(String s) {
        StringBuilder b = new StringBuilder();
        int n = 0;
        boolean gap = false;
        for (int i = 0; s != null && i < s.length() && n < 60; ) {
            int c = s.codePointAt(i);
            i += Character.charCount(c);
            if (Character.isWhitespace(c) || Character.isSpaceChar(c)) {
                gap = n > 0;
            } else if (!hidden(Character.getType(c))) {
                if (gap) {
                    b.append(' ');
                    n++;
                    gap = false;
                }
                if (n < 60) {
                    b.appendCodePoint(c);
                    n++;
                }
            }
        }
        String out = b.toString().trim();
        return out.length() > 0 ? out : "Route";
    }

    private static boolean hidden(int type) {
        return type == Character.CONTROL || type == Character.FORMAT || type == Character.SURROGATE || type == Character.PRIVATE_USE
                || type == Character.UNASSIGNED;
    }

    /** What the route is called: the name inside the GPX, else the name of the file. */
    static String nameOf(String inside, String file) {
        String s = inside != null && inside.trim().length() > 0 ? inside.trim() : file;
        return s == null ? null : s.replaceAll("(?i)\\.(gpx|xml)$", "");
    }

    private static int utf8(String s) {
        try {
            return s.getBytes("UTF-8").length;
        } catch (IOException e) {
            throw new IllegalStateException(e);
        }
    }

    private void remove(String id) {
        for (int i = all.size() - 1; i >= 0; i--) {
            if (all.get(i).id.equals(id)) {
                all.remove(i);
            }
        }
    }

    private void sort() {
        Collections.sort(all, new Comparator<Route>() {
            @Override
            public int compare(Route a, Route b) {
                return a.added != b.added ? Long.compare(b.added, a.added) : b.id.compareTo(a.id);
            }
        });
    }

    private static String read(File f) throws IOException {
        InputStream in = new FileInputStream(f);
        try {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] b = new byte[8192];
            for (int n = in.read(b); n >= 0; n = in.read(b)) {
                out.write(b, 0, n);
            }
            return out.toString("UTF-8");
        } finally {
            in.close();
        }
    }

    private static String toJson(Route r) {
        Map<String, Object> m = new LinkedHashMap<String, Object>();
        m.put("id", r.id);
        m.put("name", r.name);
        m.put("len", r.len);
        m.put("asc", r.asc);
        m.put("hi", r.hi);
        m.put("lo", r.lo);
        m.put("p", r.p);
        m.put("e", r.e);
        m.put("t", r.t);
        m.put("c", r.c);
        m.put("s", r.s);
        m.put("sv", SURFACE_VERSION);
        m.put("surface", r.surface);
        m.put("surfaceAt", r.surfaceAt);
        m.put("changed", r.changed);
        m.put("added", r.added);
        m.put("taken", r.taken);
        m.put("off", r.off);
        if (r.prep != null) {
            List<Object> prep = new ArrayList<Object>();     // lat, lon, distance, lat, lon, distance ...
            for (int i = 0; i < r.prep.cum.length; i++) {
                prep.add(r.prep.shape[i][0]);
                prep.add(r.prep.shape[i][1]);
                prep.add(r.prep.cum[i]);
            }
            m.put("prep", prep);
        }
        return Json.write(m);
    }

    private static Route fromJson(String text) {
        Map<?, ?> m = (Map<?, ?>) Json.parse(text);
        Route r = new Route();
        r.id = (String) m.get("id");
        r.name = (String) m.get("name");
        r.len = num(m, "len").intValue();
        r.asc = num(m, "asc").intValue();
        r.hi = num(m, "hi").intValue();
        r.lo = num(m, "lo").intValue();
        r.p = (String) m.get("p");
        r.e = (String) m.get("e");
        r.t = (String) m.get("t");
        r.c = (String) m.get("c");
        r.s = (String) m.get("s");
        r.surface = (String) m.get("surface");
        r.surfaceAt = num(m, "surfaceAt").longValue();
        if (OK.equals(r.surface) && (m.get("sv") == null || num(m, "sv").intValue() < SURFACE_VERSION)) {
            r.surface = FAILED;     // made by the old matching, wrong: share the route again to get it
            r.s = null;
        }
        r.changed = num(m, "changed").longValue();
        r.added = m.get("added") != null ? num(m, "added").longValue() : r.changed;
        r.taken = Boolean.TRUE.equals(m.get("taken"));
        r.off = Boolean.TRUE.equals(m.get("off"));
        if (r.id == null || r.name == null || r.p == null || r.e == null || r.t == null || r.c == null || r.surface == null) {
            throw new IllegalArgumentException("not a route");
        }
        Profile.decodeElevation(r.e);      // throws when damaged
        List<?> prep = (List<?>) m.get("prep");
        if (prep != null) {
            int n = prep.size() / 3;
            r.prep = new Surface.Prep();
            r.prep.shape = new double[n][];
            r.prep.cum = new double[n];
            for (int i = 0; i < n; i++) {
                r.prep.shape[i] = new double[] {(Double) prep.get(3 * i), (Double) prep.get(3 * i + 1)};
                r.prep.cum[i] = (Double) prep.get(3 * i + 2);
            }
        }
        return r;
    }

    private static Double num(Map<?, ?> m, String key) {
        return (Double) m.get(key);
    }
}
