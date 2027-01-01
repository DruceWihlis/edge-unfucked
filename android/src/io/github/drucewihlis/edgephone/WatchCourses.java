package io.github.drucewihlis.edgephone;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * The courses the watch should have: the newest routes of the app, MAX at most. The watch app (app/watch) reads the list, loads what is
 * missing and removes every other course it ever loaded. No Android classes here, so it is tested on a plain JVM (android/test).
 */
final class WatchCourses {
    static final int MAX = 5;

    static final class Item {
        String id, key, name;
    }

    private final File dir;
    private final RouteStore routes;

    WatchCourses(File dir, RouteStore routes) {
        this.dir = dir;
        this.routes = routes;
    }

    synchronized void save(String id, String name, List<double[]> pts) throws IOException {
        if (!dir.isDirectory() && !dir.mkdirs()) {
            throw new IOException("no folder for the courses");
        }
        File tmp = new File(dir, id + ".tmp");
        FileOutputStream out = new FileOutputStream(tmp);
        try {
            out.write(Course.fit(name, pts));
        } finally {
            out.close();
        }
        if (!tmp.renameTo(new File(dir, id + ".fit"))) {
            throw new IOException("cannot save the course");
        }
    }

    /** The newest routes that have a course file; one added before there were any has none. */
    synchronized List<Item> wanted() {
        List<Item> out = new ArrayList<Item>();
        for (RouteStore.Route r : routes.list()) {
            byte[] fit = out.size() < MAX ? read(r.id) : null;
            if (fit != null) {
                Item i = new Item();
                i.id = r.id;
                i.name = r.name;
                i.key = Course.key(fit);
                out.add(i);
            }
        }
        return out;
    }

    /** Changes the watch has not taken: wanted and not there, or there and not wanted. has = the keys it has, comma separated. */
    synchronized int waiting(String has) {
        java.util.Set<String> there = new java.util.HashSet<String>();
        for (String k : has.split(",")) {
            if (k.length() > 0) {
                there.add(k);
            }
        }
        int n = 0;
        for (Item i : wanted()) {
            if (!there.remove(i.key)) {
                n++;
            }
        }
        return n + there.size();
    }

    boolean has(String id) {
        return new File(dir, id + ".fit").isFile();
    }

    /** used = the rider keeps routes in this app. Without that ("app":0) the watch must not remove anything. */
    String list(boolean used) {
        List<Object> items = new ArrayList<Object>();
        for (Item i : wanted()) {
            Map<String, Object> m = new LinkedHashMap<String, Object>();
            m.put("id", i.key);
            m.put("n", i.name);
            items.add(m);
        }
        Map<String, Object> all = new LinkedHashMap<String, Object>();
        all.put("v", 1);
        all.put("app", used ? 1 : 0);
        all.put("courses", items);
        return Json.write(all);
    }

    /** The file of a wanted course, or null. */
    synchronized byte[] file(String key) {
        for (Item i : wanted()) {
            if (i.key.equals(key)) {
                return read(i.id);
            }
        }
        return null;
    }

    /** Files of routes deleted for good. Not right after a delete: the rider may still tap Undo. */
    synchronized void clean() {
        File[] files = dir.listFiles();
        for (int i = 0; files != null && i < files.length; i++) {
            if (routes.get(files[i].getName().replaceAll("\\..*$", "")) == null) {
                files[i].delete();
            }
        }
    }

    private byte[] read(String id) {
        File f = new File(dir, id + ".fit");
        try {
            return f.isFile() ? Routes.all(new FileInputStream(f), 1024 * 1024) : null;
        } catch (IOException e) {
            return null;
        }
    }
}
