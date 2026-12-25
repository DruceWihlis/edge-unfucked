package io.github.drucewihlis.edgephone;

import java.io.IOException;
import java.nio.charset.Charset;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/** Runs on a plain JVM: java -cp <classes> io.github.drucewihlis.edgephone.SurfaceTest <golden.json> */
public final class SurfaceTest {
    private static final Charset UTF8 = Charset.forName("UTF-8");

    private static void check(boolean ok, String what) {
        if (!ok) {
            throw new AssertionError(what);
        }
    }

    public static void main(String[] a) throws Exception {
        final List<Double> sleeps = new ArrayList<Double>();
        Surface.sleeper = new Surface.Sleeper() {
            @Override
            public void sleep(double seconds) {
                sleeps.add(seconds);
            }
        };
        Map<?, ?> golden = (Map<?, ?>) Json.parse(new String(Files.readAllBytes(Paths.get(a[0])), UTF8));
        int cases = 0;
        int requests = 0;
        for (Object o : (List<?>) golden.get("surface")) {
            Map<?, ?> c = (Map<?, ?>) o;
            final String name = (String) c.get("name");
            List<double[]> pts = new ArrayList<double[]>();
            for (Object p : (List<?>) c.get("pts")) {
                List<?> q = (List<?>) p;
                pts.add(new double[] {((Double) q.get(0)).doubleValue(), ((Double) q.get(1)).doubleValue(), 0});
            }
            final List<?> calls = (List<?>) c.get("calls");
            final int[] at = {0};
            final String[] wrong = {null};
            sleeps.clear();
            String got = Surface.compute(Surface.prepare(pts), new Surface.Http() {
                @Override
                public byte[] post(String url, String contentType, byte[] body) throws IOException {
                    Map<?, ?> call = at[0] < calls.size() ? (Map<?, ?>) calls.get(at[0]) : null;
                    at[0]++;
                    if (call == null || !call.get("url").equals(url) || !call.get("type").equals(contentType)
                            || !call.get("body").equals(new String(body, UTF8))) {
                        wrong[0] = "request " + at[0] + " differs: " + new String(body, UTF8);
                        throw new Surface.Status(400);
                    }
                    int status = ((Double) call.get("status")).intValue();
                    if (status == 0) {
                        throw new IOException("down");
                    }
                    if (status != 200) {
                        throw new Surface.Status(status);
                    }
                    return ((String) call.get("resp")).getBytes(UTF8);
                }
            });
            check(wrong[0] == null, name + ": " + wrong[0]);
            check(at[0] == calls.size(), name + ": " + at[0] + " requests, not " + calls.size());
            String want = (String) c.get("result");
            check(want == null ? got == null : want.equals(got), name + "\n" + got + "\n" + want);
            List<Double> backoff = new ArrayList<Double>();
            for (Double s : sleeps) {
                if (s >= 2) {
                    backoff.add(s);
                } else {
                    check(s > 0 && s <= 1.1, name + ": throttle " + s);
                }
            }
            check(backoff.equals(c.get("backoff")), name + ": backoff " + backoff);
            if (got != null) {
                check(got.length() <= 400, name + ": too long");
                check(!Surface.decode(got).isEmpty(), name + ": decode");
            }
            System.out.println("PASS " + name + ": " + calls.size() + " requests, "
                    + (got == null ? "failed" : got.length() + " bytes"));
            cases++;
            requests += calls.size();
        }
        check(cases > 0, "no cases");
        System.out.println("PASS " + cases + " surface cases, " + requests + " requests");
    }
}
