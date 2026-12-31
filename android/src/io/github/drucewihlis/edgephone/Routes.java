package io.github.drucewihlis.edgephone;

import android.content.Context;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;

/** The one RouteStore of the app and the thread that looks up road surfaces. The surface is the only thing that needs the internet. */
final class Routes {
    private static final String AGENT = "edge-unfucked-android/0.9.0 (+https://github.com/DruceWihlis/edge-unfucked)";
    private static final int MAX_REPLY = 32 * 1024 * 1024;
    static final long RETRY_S = 60;      // the app or the Edge is there again: not more often than this

    private static RouteStore store;
    private static WatchCourses watch;
    private static boolean working;

    static synchronized RouteStore store(Context c) {
        if (store == null) {
            store = new RouteStore(new File(c.getFilesDir(), "routes"));
        }
        return store;
    }

    static synchronized WatchCourses watch(Context c) {
        if (watch == null) {
            watch = new WatchCourses(new File(c.getFilesDir(), "watch"), store(c));
        }
        return watch;
    }

    /** Has the rider ever kept a route in this app? Then the Edge asks only the app. */
    static boolean used(Context c) {
        return Store.prefs(c).getBoolean("routes", false);
    }

    static long now() {
        return System.currentTimeMillis() / 1000;
    }

    /** Looks up every missing surface, one after the other, unless that is going on already. */
    static synchronized void surfaces(final Context any) {
        final Context c = any.getApplicationContext();
        if (working || store(c).wantsSurface(now(), RETRY_S) == null) {
            return;
        }
        working = true;
        Thread t = new Thread("surface") {
            @Override
            public void run() {
                try {
                    lookUp(c);
                } catch (IOException e) {
                    Store.log(c, "ERROR, surface not saved: " + e.getClass().getSimpleName());
                } finally {
                    synchronized (Routes.class) {
                        working = false;
                    }
                }
            }
        };
        t.setDaemon(true);
        t.start();
    }

    private static void lookUp(Context c) throws IOException {
        RouteStore s = store(c);
        for (RouteStore.Route r = s.wantsSurface(now(), RETRY_S); r != null; r = s.wantsSurface(now(), RETRY_S)) {
            Surface.Prep prep = r.prep;
            s.surfaceStarted(r.id, now());
            String found = null;
            try {
                found = Surface.compute(prep, HTTP);
            } catch (RuntimeException e) {
                // an answer nobody expected: the same as none
            }
            s.surfaceDone(r.id, found);
            Store.log(c, found != null ? "surface found" : "no surface, trying again later");     // never a place or a name
        }
    }

    private static final Surface.Http HTTP = new Surface.Http() {
        @Override
        public byte[] post(String url, String type, byte[] body) throws IOException {
            HttpURLConnection con = (HttpURLConnection) new URL(url).openConnection();
            try {
                con.setConnectTimeout(30000);
                con.setReadTimeout(30000);
                con.setRequestMethod("POST");
                con.setRequestProperty("Content-Type", type);
                con.setRequestProperty("User-Agent", AGENT);
                con.setRequestProperty("Accept", "application/json");
                con.setDoOutput(true);
                con.setFixedLengthStreamingMode(body.length);
                OutputStream out = con.getOutputStream();
                out.write(body);
                out.close();
                int code = con.getResponseCode();
                if (code != 200) {
                    throw new Surface.Status(code);
                }
                return all(con.getInputStream(), MAX_REPLY);
            } finally {
                con.disconnect();
            }
        }
    };

    /** The whole stream, or an exception when it is longer than max. */
    static byte[] all(InputStream in, int max) throws IOException {
        try {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] b = new byte[16384];
            for (int n = in.read(b); n >= 0; n = in.read(b)) {
                if (out.size() + n > max) {
                    throw new IOException("too large");
                }
                out.write(b, 0, n);
            }
            return out.toByteArray();
        } finally {
            in.close();
        }
    }

    private Routes() {
    }
}
