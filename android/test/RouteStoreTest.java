package io.github.drucewihlis.edgephone;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.InetAddress;
import java.net.Socket;
import java.util.List;
import java.util.Map;

/** Runs on a plain JVM: java -cp <classes> io.github.drucewihlis.edgephone.RouteStoreTest <empty folder> (from the repository root) */
public final class RouteStoreTest {
    private static void check(boolean ok, String what) {
        if (!ok) {
            throw new AssertionError(what);
        }
        System.out.println("PASS " + what);
    }

    private static List<double[]> gpx(String name) throws Exception {
        InputStream in = new FileInputStream("tools/testdata/" + name + ".gpx");
        try {
            return Gpx.parse(in).pts;
        } finally {
            in.close();
        }
    }

    /** The same route somewhere else, so it is another one. */
    private static List<double[]> moved(List<double[]> pts, double by) {
        for (double[] p : pts) {
            p[1] += by;
        }
        return pts;
    }

    private static boolean sends(RouteStore s, String id, long now) {
        for (RouteStore.Route r : s.reply(8, true, now).routes) {
            if (r.id.equals(id)) {
                return true;
            }
        }
        return false;
    }

    private static List<?> routes(RouteStore.Reply r) {
        return (List<?>) ((Map<?, ?>) Json.parse(r.body)).get("routes");
    }

    private static Map<?, ?> first(RouteStore.Reply r) {
        return (Map<?, ?>) routes(r).get(0);
    }

    public static void main(String[] a) throws Exception {
        File dir = new File(a[0], "routes");
        final RouteStore s = new RouteStore(dir);
        check(s.list().isEmpty() && s.reply(8, false, 0).body.equals("{\"v\":1,\"routes\":[],\"paired\":true,\"app\":0}"), "nothing yet, never used");
        check(s.reply(8, true, 0).body.endsWith("\"app\":1}"), "empty, but the rider uses the app");

        long t = 1766700000L;
        RouteStore.Route demo = s.add(gpx("demo"), "  Sunday\n hills\u0007 ", t);
        check(demo.name.equals("Sunday hills") && demo.len == 46991 && demo.asc == 900, "added, name cleaned");
        check(((Double) first(s.reply(8, true, t + 1)).get("sp")) == 1 && !first(s.reply(8, true, t + 1)).containsKey("s"), "surface pending");
        check(!first(s.reply(8, true, t + 700)).containsKey("sp"), "the Edge does not wait for a surface for ever");
        check(s.wantsSurface(t, 60) == demo, "surface wanted");
        s.surfaceStarted(demo.id, t + 2);
        check(s.wantsSurface(t + 30, 60) == null && s.wantsSurface(t + 62, 60) != null, "a pause between two tries");
        s.surfaceDone(demo.id, null);
        check(s.get(demo.id).surface.equals("failed") && s.wantsSurface(t + 70, 60) != null, "failed: tried again");
        s.taken(s.reply(8, true, t));
        check(s.get(demo.id).taken, "the Edge has it");
        s.surfaceDone(demo.id, "s1;A4699");
        check(!s.get(demo.id).taken && s.get(demo.id).prep == null && first(s.reply(8, true, t)).get("s").equals("s1;A4699"), "surface found: the Edge needs it again");

        RouteStore again = new RouteStore(dir);
        check(again.list().size() == 1 && again.reply(8, true, t).body.equals(s.reply(8, true, t).body), "the same after a restart");
        File saved = new File(dir.listFiles()[0].getPath());
        String json = new String(java.nio.file.Files.readAllBytes(saved.toPath()), "UTF-8");
        java.nio.file.Files.write(saved.toPath(), json.replace("\"sv\":2,", "").getBytes("UTF-8"));
        RouteStore.Route old = new RouteStore(dir).list().get(0);
        check(!json.equals(new String(java.nio.file.Files.readAllBytes(saved.toPath()), "UTF-8")) && old.s == null
                && old.surface.equals("failed"), "a surface of the old matching is dropped");
        java.nio.file.Files.write(saved.toPath(), json.getBytes("UTF-8"));
        RouteStore.Route same = s.add(gpx("demo"), "Another name", t + 100);
        check(s.list().size() == 1 && same.id.equals(demo.id) && same.name.equals("Another name") && same.s != null, "the same track replaces the old one");

        for (int i = 1; i <= 9; i++) {
            s.add(moved(gpx("synthetic_40km"), i * 0.5), "Loop " + i, t + 100 + i);
        }
        RouteStore.Reply r = s.reply(8, true, t + 200);
        check(r.body.getBytes("UTF-8").length <= RouteStore.MAX_RESPONSE && routes(r).size() == r.routes.size() && r.routes.size() >= 3,
                "a full phone: " + r.routes.size() + " of 10 routes in " + r.body.getBytes("UTF-8").length + " bytes");
        check(first(r).get("name").equals("Loop 9") && first(r).containsKey("c"), "the newest first and complete");
        check(s.list().size() == 10 && !sends(s, demo.id, t) && sends(s, r.routes.get(0).id, t), "the old one stays on the phone only");
        s.toFront(demo.id, t);
        check(sends(s, demo.id, t) && first(s.reply(8, true, t)).get("id").equals(demo.id), "to the front: it goes to the Edge again");
        check(s.list().get(9).id.equals(demo.id), "but the list stays in the order of adding");
        RouteStore.Route late = s.add(gpx("flat_70km"), "Late", t - 5000);
        check(s.list().get(0) == late && first(s.reply(8, true, t)).get("name").equals("Late"), "just added: on top, even with a wrong clock");
        s.delete(late.id);

        check(s.crowded(t), "ten routes: the rider has to pick");
        List<RouteStore.Route> some = new java.util.ArrayList<RouteStore.Route>();
        for (RouteStore.Route x : s.list()) {
            some.add(x);
            if (!s.whole(some, t)) {
                some.remove(x);
                break;
            }
        }
        java.util.List<String> ids = new java.util.ArrayList<String>();
        for (RouteStore.Route x : some) {
            ids.add(x.id);
        }
        check(!ids.isEmpty() && ids.size() < 9, ids.size() + " fit complete");
        s.choose(ids);
        RouteStore.Reply picked = s.reply(8, true, t + 200);
        check(!s.crowded(t) && picked.routes.size() == ids.size() && s.chosen().size() == ids.size(), "only the picked ones go");
        for (Object o : routes(picked)) {
            check(((Map<?, ?>) o).containsKey("c"), "each of them with its climbs");
        }
        check(new RouteStore(dir).chosen().size() == ids.size(), "the choice survives a restart");
        String left = null;
        for (RouteStore.Route x : s.list()) {
            left = x.off ? x.id : left;
        }
        s.toFront(left, t);
        check(!s.get(left).off && s.crowded(t), "one more put on the Edge: pick again");
        s.choose(ids);

        RouteStore.Route gone = s.delete(demo.id);
        check(s.get(demo.id) == null && new RouteStore(dir).list().size() == 9, "deleted");
        s.put(gone);
        check(new RouteStore(dir).list().get(9).id.equals(demo.id), "undo: back in its place");
        FileOutputStream bad = new FileOutputStream(new File(dir, "zz.json"));
        bad.write("{\"id\":\"zz\"".getBytes("US-ASCII"));
        bad.close();
        check(new RouteStore(dir).list().size() == 10, "a damaged file is skipped");

        check(RouteStore.nameOf(null, "Ride.GPX").equals("Ride") && RouteStore.nameOf(" ", null) == null && RouteStore.cleanName(null).equals("Route"), "names");
        int[] c = Shape.colors(Profile.decodeElevation(demo.e), demo.len);
        check(c.length == 120 && Shape.grade(4.9) == 1 && Shape.grade(18) == 5, "colours of the profile");
        check(BatteryServer.limit("GET /v1/routes?limit=3 HTTP/1.1") == 3 && BatteryServer.limit("GET /v1/routes HTTP/1.1") == 8, "limit");

        // the way the Edge gets them
        final int[] took = {0};
        BatteryServer srv = new BatteryServer(new BatteryServer.Source() {
            @Override public int signal() { return -1; }
            @Override public String network() { return ""; }
            @Override public int routesVersion() { return -1; }
            @Override public int percent() { return 50; }
            @Override public boolean charging() { return false; }
            @Override public void asked(int p) { }
            @Override public RouteStore.Reply routes(int limit) { return s.reply(limit, true, 0); }
            @Override public void tookRoutes(RouteStore.Reply reply) { took[0] = reply.routes.size(); }
        });
        Socket k = new Socket(InetAddress.getByAddress(new byte[] {127, 0, 0, 1}), BatteryServer.PORT);
        k.getOutputStream().write("GET /v1/routes?limit=2 HTTP/1.1\r\nAuthorization: Bearer x\r\n\r\n".getBytes("US-ASCII"));
        ByteArrayOutputStream all = new ByteArrayOutputStream();
        for (int b = k.getInputStream().read(); b >= 0; b = k.getInputStream().read()) {
            all.write(b);
        }
        k.close();
        String text = all.toString("UTF-8"), body = text.substring(text.indexOf("\r\n\r\n") + 4);
        Thread.sleep(100);
        check(text.startsWith("HTTP/1.1 200 OK") && text.contains("Content-Length: " + body.getBytes("UTF-8").length + "\r\n")
                && body.equals(s.reply(2, true, 0).body) && took[0] == 2, "over HTTP");
        srv.close();
    }
}
