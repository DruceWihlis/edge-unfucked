package io.github.drucewihlis.edgephone;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.InetAddress;
import java.net.Socket;

/** Runs on a plain JVM: java -cp <classes> io.github.drucewihlis.edgephone.BatteryServerTest */
public final class BatteryServerTest {
    private static int level = 64;
    static volatile int bars = -1;
    static volatile int version = -1;
    static volatile String net = "";
    private static boolean plugged;
    private static int asks;

    private static String send(String request) throws IOException {
        Socket s = new Socket(InetAddress.getByAddress(new byte[] {127, 0, 0, 1}), BatteryServer.PORT);
        s.getOutputStream().write(request.getBytes("US-ASCII"));
        ByteArrayOutputStream all = new ByteArrayOutputStream();
        InputStream in = s.getInputStream();
        for (int b = in.read(); b >= 0; b = in.read()) {
            all.write(b);
        }
        s.close();
        return all.toString("US-ASCII");
    }

    private static void check(boolean ok, String what) {
        if (!ok) {
            throw new AssertionError(what);
        }
        System.out.println("PASS " + what);
    }

    public static void main(String[] a) throws Exception {
        BatteryServer srv = new BatteryServer(new BatteryServer.Source() {
            @Override public int percent() { return level; }
            @Override public boolean charging() { return plugged; }
            @Override public int signal() { return bars; }
            @Override public String network() { return net; }
            @Override public int routesVersion() { return version; }
            @Override public void asked(int p) { asks++; }
            @Override public RouteStore.Reply routes(int limit) { return null; }
            @Override public void tookRoutes(RouteStore.Reply reply) { }
        });
        String get = "GET /battery HTTP/1.1\r\nHost: 127.0.0.1\r\nUser-Agent: x\r\n\r\n";
        String r = send(get);
        String body = "{\"v\":1,\"pct\":64,\"chg\":0}";
        check(r.startsWith("HTTP/1.1 200 OK\r\n") && r.endsWith("\r\n\r\n" + body), "the level");
        check(r.contains("Content-Length: " + body.length() + "\r\n") && !r.contains("chunked"), "Content-Length, not chunked");
        plugged = true;
        level = 100;
        check(send(get).endsWith("{\"v\":1,\"pct\":100,\"chg\":1}"), "charging");
        bars = 2;
        net = "4G";
        check(send(get).endsWith(",\"chg\":1,\"sig\":2,\"net\":\"4G\"}"), "signal and network");
        bars = 0;
        net = "";
        check(send(get).endsWith(",\"chg\":1,\"sig\":0}"), "no signal");
        bars = -1;
        version = 7;
        check(send(get).endsWith(",\"chg\":1,\"rv\":7}"), "route list version");
        version = -1;
        check(Network.name(20, 0).equals("5G") && Network.name(13, 3).equals("5G") && Network.name(13, 1).equals("4G")
                && Network.name(15, 0).equals("3G") && Network.name(2, 0).equals("2G") && Network.name(18, 0).equals(""), "network names");
        level = -1;
        check(send(get).startsWith("HTTP/1.1 503"), "level unknown");
        level = 5;
        check(send("GET / HTTP/1.1\r\n\r\n").startsWith("HTTP/1.1 404"), "other paths");
        check(send("POST /battery HTTP/1.1\r\n\r\n").startsWith("HTTP/1.1 404"), "only GET");
        check(send("\r\n").startsWith("HTTP/1.1 404"), "rubbish");
        Socket hang = new Socket(InetAddress.getByAddress(new byte[] {127, 0, 0, 1}), BatteryServer.PORT);   // connects and says nothing
        long t = System.currentTimeMillis();
        check(send(get).endsWith("\"pct\":5,\"chg\":1}") && System.currentTimeMillis() - t < 5000, "a silent client does not block the next one for long");
        hang.close();
        Thread.sleep(100);
        check(asks == 6, "asks counted: " + asks);
        srv.close();
        new BatteryServer(new BatteryServer.Source() {
                @Override public RouteStore.Reply routes(int limit) { return null; }
                @Override public void tookRoutes(RouteStore.Reply reply) { }
            @Override public int percent() { return 1; }
            @Override public boolean charging() { return false; }
            @Override public int signal() { return -1; }
            @Override public String network() { return ""; }
            @Override public int routesVersion() { return -1; }
            @Override public void asked(int p) { }
        }).close();
        check(true, "the port is free again after close");
    }
}
