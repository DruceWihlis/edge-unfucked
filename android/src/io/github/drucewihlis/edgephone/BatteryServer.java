package io.github.drucewihlis.edgephone;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.ServerSocket;
import java.net.Socket;

/**
 * Tiny HTTP server on 127.0.0.1 only. The Edge asks it through Garmin Connect:
 * GET /battery -> {"v":1,"pct":64,"chg":0,"sig":2,"net":"4G"} (sig = cellular signal 0..4, net = 5G/4G/3G/2G, both only when known; "rv" = version of the route list, only with routes kept in the app); GET /v1/routes?limit=8 -> the routes (RouteStore.reply), the same path as on the server.
 * For the watch app: GET /v1/courses[?have=key,key] -> what it should have (WatchCourses.list), GET /v1/course/<key>.fit -> one of them.
 * Nothing outside the phone can reach it. Always sends Content-Length: Garmin Connect loses chunked replies. No Android classes here,
 * so it is tested on a plain JVM (android/test).
 */
final class BatteryServer implements Runnable {
    static final int PORT = 27615;   // the same as PhoneClient.URL on the Edge

    interface Source {
        int percent();        // 0..100, -1 = unknown
        boolean charging();
        int signal();         // cellular signal 0..4, -1 = unknown (no SIM, no permission)
        String network();     // "5G", "4G", "3G", "2G" or ""
        int routesVersion();  // changes with the route list the Edge would get, -1 = no routes kept here
        void asked(int percent);   // the Edge has just read the level
        RouteStore.Reply routes(int limit);
        void tookRoutes(RouteStore.Reply reply);   // the Edge has just read them
    }

    /** For the watch; called on the server's thread. */
    interface Courses {
        String list(String have);     // have = the keys of the courses on the watch, comma separated; null = it did not say
        byte[] file(String key);      // null = no such course
    }

    private final Source source;
    private final Courses courses;    // may be null
    private final ServerSocket socket;

    BatteryServer(Source source) throws IOException {
        this(source, null);
    }

    BatteryServer(Source source, Courses courses) throws IOException {
        this.source = source;
        this.courses = courses;
        socket = new ServerSocket(PORT, 4, InetAddress.getByAddress(new byte[] {127, 0, 0, 1}));
        Thread t = new Thread(this, "battery-server");
        t.setDaemon(true);
        t.start();
    }

    void close() {
        try {
            socket.close();
        } catch (IOException e) {
            // already closed
        }
    }

    @Override
    public void run() {
        while (!socket.isClosed()) {
            Socket s = null;
            try {
                s = socket.accept();
                s.setSoTimeout(3000);
                serve(s);
            } catch (IOException e) {
                // closed, or a client that went away: next one
            } catch (RuntimeException e) {
                // never let one bad request stop the server
            } finally {
                if (s != null) {
                    try {
                        s.close();
                    } catch (IOException e) {
                        // nothing to do
                    }
                }
            }
        }
    }

    private void serve(Socket s) throws IOException {
        BufferedReader in = new BufferedReader(new InputStreamReader(s.getInputStream(), "US-ASCII"), 1024);
        String first = in.readLine();
        String line = first;
        for (int i = 0; i < 64 && line != null && line.length() > 0; i++) {   // the headers are not used
            line = in.readLine();
        }
        if (first != null && (first.startsWith("GET /v1/routes ") || first.startsWith("GET /v1/routes?"))) {
            RouteStore.Reply r = source.routes(limit(first));
            answer(s, "200 OK", r.body);
            source.tookRoutes(r);
            return;
        }
        if (courses != null && first != null && (first.startsWith("GET /v1/courses ") || first.startsWith("GET /v1/courses?"))) {
            int at = first.indexOf("?have=");
            answer(s, "200 OK", courses.list(at < 0 ? null : first.substring(at + 6).split("[ &]", 2)[0].replace("%2C", ",")));
            return;
        }
        if (courses != null && first != null && first.startsWith("GET /v1/course/")) {
            byte[] fit = courses.file(first.substring(15).split("[.? ]", 2)[0]);
            if (fit != null) {
                answer(s, "200 OK", "application/octet-stream", fit);
            } else {
                answer(s, "404 Not Found", "{\"v\":1}");
            }
            return;
        }
        boolean ok = first != null && (first.startsWith("GET /battery ") || first.startsWith("GET /battery?"));
        int p = ok ? source.percent() : -1;
        String body = ok && p >= 0 ? "{\"v\":1,\"pct\":" + p + ",\"chg\":" + (source.charging() ? 1 : 0) + cellular() + routesPart() + "}" : "{\"v\":1}";
        String status = !ok ? "404 Not Found" : p < 0 ? "503 Service Unavailable" : "200 OK";
        answer(s, status, body);
        if (ok && p >= 0) {
            source.asked(p);
        }
    }

    private String routesPart() {
        int v = source.routesVersion();
        return v < 0 ? "" : ",\"rv\":" + v;
    }

    private String cellular() {
        int s = source.signal();
        if (s < 0) {
            return "";
        }
        String n = source.network();
        return ",\"sig\":" + s + (n.length() > 0 ? ",\"net\":\"" + n + "\"" : "");
    }

    /** "GET /v1/routes?limit=8 HTTP/1.1" -> 8. */
    static int limit(String line) {
        int at = line.indexOf("limit="), n = 0;
        for (int i = at + 6; at >= 0 && i < line.length() && Character.isDigit(line.charAt(i)) && n < 100; i++) {
            n = n * 10 + line.charAt(i) - '0';
        }
        return n > 0 ? n : RouteStore.LIMIT;
    }

    private static void answer(Socket s, String status, String body) throws IOException {
        answer(s, status, "application/json", body.getBytes("UTF-8"));
    }

    private static void answer(Socket s, String status, String type, byte[] b) throws IOException {
        OutputStream out = s.getOutputStream();
        out.write(("HTTP/1.1 " + status + "\r\nContent-Type: " + type + "\r\nContent-Length: " + b.length
                + "\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n").getBytes("US-ASCII"));
        out.write(b);
        out.flush();
    }
}
