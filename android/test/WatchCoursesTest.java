package io.github.drucewihlis.edgephone;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.net.InetAddress;
import java.net.Socket;
import java.util.List;

/** Runs on a plain JVM: java -cp <classes> io.github.drucewihlis.edgephone.WatchCoursesTest <empty folder> (from the repository root) */
public final class WatchCoursesTest {
    private static void check(boolean ok, String what) {
        if (!ok) {
            throw new AssertionError(what);
        }
        System.out.println("PASS " + what);
    }

    private static byte[] ask(String request) throws Exception {
        Socket k = new Socket(InetAddress.getByAddress(new byte[] {127, 0, 0, 1}), BatteryServer.PORT);
        k.getOutputStream().write((request + "\r\n\r\n").getBytes("US-ASCII"));
        ByteArrayOutputStream all = new ByteArrayOutputStream();
        for (int b = k.getInputStream().read(); b >= 0; b = k.getInputStream().read()) {
            all.write(b);
        }
        k.close();
        return all.toByteArray();
    }

    public static void main(String[] a) throws Exception {
        RouteStore routes = new RouteStore(new File(a[0], "watch-routes"));
        final WatchCourses w = new WatchCourses(new File(a[0], "watch"), routes);
        check(w.list(false).equals("{\"v\":1,\"app\":0,\"courses\":[]}"), "nothing yet");
        RouteStore.Route[] r = new RouteStore.Route[7];
        for (int i = 0; i < r.length; i++) {
            List<double[]> pts = Gpx.parse(new FileInputStream("tools/testdata/demo.gpx")).pts;
            for (double[] p : pts) {
                p[1] += i * 0.5;
            }
            r[i] = routes.add(pts, "Route " + i, 1766700000L + i);
            if (i > 0) {                             // the first one is from before there were courses
                w.save(r[i].id, r[i].name, pts);
            }
            if (i == 6) {
                byte[] fit = Course.fit("Vuelta al Gorbeia larga", pts);
                FileOutputStream out = new FileOutputStream(new File(a[0], "course.fit"));
                out.write(fit);
                out.close();
                check(Course.key(fit).equals(Course.key(Course.fit("Vuelta al Gorbeia larga", pts))) && !Course.key(fit).equals(w.wanted().get(0).key),
                        "the same course has the same key, another name another key");
            }
        }
        List<WatchCourses.Item> five = w.wanted();
        check(five.size() == 5 && five.get(0).id.equals(r[6].id) && five.get(4).id.equals(r[2].id), "the newest five");
        RouteStore.Route gone = routes.delete(r[5].id);
        check(w.wanted().size() == 5 && w.wanted().get(1).id.equals(r[4].id) && w.wanted().get(4).id.equals(r[1].id), "deleted: the next one moves up");
        routes.put(gone);
        check(w.wanted().get(1).key.equals(five.get(1).key), "undo");
        routes.delete(r[5].id);
        w.clean();
        check(!w.has(r[5].id) && w.has(r[4].id), "clean");
        check(!w.has(r[0].id), "a route from before has no course");

        List<double[]> big = new java.util.ArrayList<double[]>();
        for (int i = 0; i < 30000; i++) {
            big.add(new double[] {43 + i * 5e-5, -3 + 0.01 * Math.sin(i / 200.0), i % 7 == 0 ? Double.NaN : 100});
        }
        int left = Course.thin(big).size();
        check(left <= Course.MAX_POINTS && left > 200 && Course.fit("Big", big).length < 45000, "a huge track is thinned out: " + left);

        final String[] have = {null};
        BatteryServer srv = new BatteryServer(null, new BatteryServer.Courses() {
            @Override public String list(String has) { have[0] = has; return w.list(true); }
            @Override public byte[] file(String key) { return w.file(key); }
        });
        String key = w.wanted().get(0).key;
        String list = new String(ask("GET /v1/courses HTTP/1.1"), "UTF-8");
        check(list.startsWith("HTTP/1.1 200") && list.endsWith(w.list(true)) && list.contains("\"id\":\"" + key + "\"") && have[0] == null, "the list over HTTP");
        ask("GET /v1/courses?have=" + key + ",x HTTP/1.1");
        check((key + ",x").equals(have[0]), "the watch says what it has");
        byte[] got = ask("GET /v1/course/" + key + ".fit HTTP/1.1"), fit = w.file(key);
        String head = new String(got, 0, got.length - fit.length, "US-ASCII");
        check(head.contains("Content-Length: " + fit.length + "\r\n") && head.endsWith("\r\n\r\n") && java.util.Arrays.equals(fit,
                java.util.Arrays.copyOfRange(got, got.length - fit.length, got.length)), "a course over HTTP");
        check(new String(ask("GET /v1/course/../../x.fit HTTP/1.1"), "US-ASCII").startsWith("HTTP/1.1 404"), "an unknown course");
        srv.close();
    }
}
