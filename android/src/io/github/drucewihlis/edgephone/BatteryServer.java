package io.github.drucewihlis.edgephone;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.ServerSocket;
import java.net.Socket;

/**
 * Tiny HTTP server on 127.0.0.1 only: GET /battery -> {"v":1,"pct":64,"chg":0}. The Edge asks it through Garmin Connect.
 * Nothing outside the phone can reach it. Always sends Content-Length: Garmin Connect loses chunked replies. No Android classes here,
 * so it is tested on a plain JVM (android/test).
 */
final class BatteryServer implements Runnable {
    static final int PORT = 27615;   // the same as PhoneClient.URL on the Edge

    interface Source {
        int percent();        // 0..100, -1 = unknown
        boolean charging();
        void asked(int percent);   // the Edge has just read the level
    }

    private final Source source;
    private final ServerSocket socket;

    BatteryServer(Source source) throws IOException {
        this.source = source;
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
        boolean ok = first != null && (first.startsWith("GET /battery ") || first.startsWith("GET /battery?"));
        int p = ok ? source.percent() : -1;
        String body = ok && p >= 0 ? "{\"v\":1,\"pct\":" + p + ",\"chg\":" + (source.charging() ? 1 : 0) + "}" : "{\"v\":1}";
        String status = !ok ? "404 Not Found" : p < 0 ? "503 Service Unavailable" : "200 OK";
        byte[] b = body.getBytes("US-ASCII");
        OutputStream out = s.getOutputStream();
        out.write(("HTTP/1.1 " + status + "\r\nContent-Type: application/json\r\nContent-Length: " + b.length
                + "\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n").getBytes("US-ASCII"));
        out.write(b);
        out.flush();
        if (ok && p >= 0) {
            source.asked(p);
        }
    }
}
