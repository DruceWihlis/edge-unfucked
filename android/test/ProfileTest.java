package io.github.drucewihlis.edgephone;

import java.io.ByteArrayInputStream;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.Charset;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/** Runs on a plain JVM from the repo root: java -cp <classes> io.github.drucewihlis.edgephone.ProfileTest <golden.json> */
public final class ProfileTest {
    private static final Charset UTF8 = Charset.forName("UTF-8");
    private static int inexact;

    private static void check(boolean ok, String what) {
        if (!ok) {
            throw new AssertionError(what);
        }
    }

    private static void pass(String what) {
        System.out.println("PASS " + what);
    }

    private static double num(Object o) {
        return ((Double) o).doubleValue();
    }

    private static void same(double a, double b, String what) {
        if (a != b) {
            inexact++;
            check(Math.abs(a - b) <= 1e-9, what + ": " + a + " != " + b);
        }
    }

    private static void compare(Map<?, ?> want, List<double[]> pts, String what) throws Exception {
        Surface.Prep prep = Surface.prepare(pts);
        List<?> shape = (List<?>) want.get("shape");
        List<?> cum = (List<?>) want.get("cum");
        check(prep.shape.length == shape.size() && prep.cum.length == cum.size(), what + ": shape size");
        for (int i = 0; i < shape.size(); i++) {
            same(prep.shape[i][0], num(((List<?>) shape.get(i)).get(0)), what + " lat");
            same(prep.shape[i][1], num(((List<?>) shape.get(i)).get(1)), what + " lon");
            same(prep.cum[i], num(cum.get(i)), what + " cum");
        }
        Profile p;
        try {
            p = Profile.build(pts);
        } catch (Gpx.BadGpx e) {
            check(want.containsKey("error"), what + ": " + e.getMessage());
            check(e.noElevation == ((Boolean) want.get("noele")).booleanValue(), what + ": noElevation");
            return;
        }
        check(!want.containsKey("error"), what + ": should fail");
        String got = p.len + " " + p.asc + " " + p.hi + " " + p.lo + " " + p.p + " " + p.e + " " + p.t + " " + p.c;
        String exp = (int) num(want.get("len")) + " " + (int) num(want.get("asc")) + " " + (int) num(want.get("hi")) + " "
                + (int) num(want.get("lo")) + " " + want.get("p") + " " + want.get("e") + " " + want.get("t") + " " + want.get("c");
        check(got.equals(exp), what + "\n" + got + "\n" + exp);
        check(Profile.decodeElevation(p.e).length == 121, what + ": elevation");
        for (Profile.Climb c : Profile.decodeClimbs(p.c)) {
            check(c.bins.length >= 6 && c.bins.length <= 40 && c.len > 0, what + ": climb");
        }
    }

    private static Gpx.Track parse(String xml) throws IOException, Gpx.BadGpx {
        return Gpx.parse(new ByteArrayInputStream(xml.getBytes(UTF8)));
    }

    private static void refused(String xml, String what) throws IOException {
        try {
            parse(xml);
        } catch (Gpx.BadGpx e) {
            check(!e.noElevation, what);
            pass(what);
            return;
        }
        throw new AssertionError(what);
    }

    private static final String A = "<trkpt lat='43' lon='-2'><ele>10</ele></trkpt>";
    private static final String B = "<trkpt lat='43.01' lon='-2'><ele> 20.5 </ele></trkpt>";

    private static void gpx() throws Exception {
        String two = "<trk><trkseg>" + A + B + "</trkseg></trk>";
        Gpx.Track t = parse("<gpx>" + two + "</gpx>");
        check(t.pts.size() == 2 && t.pts.get(1)[2] == 20.5 && t.name == null, "plain");
        pass("plain GPX, no name");
        refused("<!DOCTYPE gpx><gpx>" + two + "</gpx>", "DOCTYPE rejected");
        refused("<!DOCTYPE gpx [<!ENTITY a 'aaaa'>]><gpx><name>&a;</name>" + two + "</gpx>", "internal entity rejected");
        refused("<!DOCTYPE gpx SYSTEM 'file:///etc/passwd'><gpx>" + two + "</gpx>", "external DTD rejected");
        refused("<gpx><trk><trkseg>" + A + "</trkseg></trk></gpx>", "one point");
        refused("<gpx>", "broken XML");
        refused("<gpx>" + two + "<trkpt lat='91' lon='0'/></gpx>", "latitude out of range");
        refused("<gpx>" + two + "<trkpt lon='0'/></gpx>", "latitude missing");
        refused("<gpx>" + two + "<trkpt lat='1' lon='0'><ele>NaN</ele></trkpt></gpx>", "elevation NaN");
        refused("<gpx>" + two + "<trkpt lat='1d' lon='0'/></gpx>", "Java-only number");

        t = parse("<gpx><rte><name>R</name><rtept lat='1' lon='2'/><rtept lat='1.1' lon='2'/></rte></gpx>");
        check(t.pts.size() == 2 && Double.isNaN(t.pts.get(0)[2]) && "R".equals(t.name), "rtept");
        pass("rtept only, rte name, missing elevation is NaN");
        try {
            Profile.build(t.pts);
            throw new AssertionError("no elevation");
        } catch (Gpx.BadGpx e) {
            check(e.noElevation, "noElevation flag");
            pass("no elevation");
        }

        String ns = "<?xml version='1.0'?><g:gpx xmlns:g='http://www.topografix.com/GPX/1/1'><g:metadata><g:name>M</g:name>"
                + "</g:metadata><g:trk><g:name>  </g:name><g:trkseg><g:trkpt lat='1' lon='2'><g:ele>3</g:ele></g:trkpt>"
                + "<g:trkpt lat='1.1' lon='2'/></g:trkseg></g:trk><g:trk><g:name> Ruta \u00f1 </g:name></g:trk></g:gpx>";
        t = parse(ns);
        check(t.pts.size() == 2 && t.pts.get(0)[2] == 3 && "Ruta \u00f1".equals(t.name), "namespaces: " + t.name);
        pass("namespace prefixes, first non-empty trk name");
        t = parse("<gpx xmlns='x'><metadata><name>M</name></metadata>" + two + "<wpt><name>W</name></wpt></gpx>");
        check("M".equals(t.name), "metadata name");
        pass("metadata name");
        t = parse("<gpx><rtept lat='5' lon='5'/><rtept lat='6' lon='6'/>" + two + "</gpx>");
        check(t.pts.get(0)[0] == 43, "trkpt preferred");
        pass("trkpt preferred");
    }

    private static void json() {
        Object o = Json.parse(" {\"a\":[1,2.5,-3e2,true,false,null,\"\\u00e9\\n\\\"\"],\"b\":{}} ");
        check(Json.write(o).equals("{\"a\":[1,2.5,-300,true,false,null,\"\u00e9\\n\\\"\"],\"b\":{}}"), Json.write(o));
        check(Json.write("\u0001\u001f\\\t").equals("\"\\u0001\\u001f\\\\\\t\""), "escapes");
        StringBuilder deep = new StringBuilder();
        for (int i = 0; i < 65; i++) {
            deep.append('[');
        }
        for (String bad : new String[] {"", "{", "[1,]", "01", "\"a", "{a:1}", "1 2", "NaN", deep.toString()}) {
            try {
                Json.parse(bad);
                throw new AssertionError("accepted " + bad);
            } catch (IllegalArgumentException e) {
                // expected
            }
        }
        pass("JSON read and write");
    }

    public static void main(String[] a) throws Exception {
        json();
        gpx();
        Map<?, ?> golden = (Map<?, ?>) Json.parse(new String(Files.readAllBytes(Paths.get(a[0])), UTF8));
        List<?> files = (List<?>) golden.get("gpx");
        for (Object o : files) {
            Map<?, ?> want = (Map<?, ?>) o;
            InputStream in = new FileInputStream((String) want.get("path"));
            try {
                compare(want, Gpx.parse(in).pts, (String) want.get("path"));
            } finally {
                in.close();
            }
        }
        check(files.size() > 0, "no GPX files");
        pass(files.size() + " GPX files");
        List<?> tracks = (List<?>) golden.get("tracks");
        int errors = 0;
        for (int i = 0; i < tracks.size(); i++) {
            Map<?, ?> want = (Map<?, ?>) tracks.get(i);
            List<double[]> pts = new ArrayList<double[]>();
            for (Object o : (List<?>) want.get("pts")) {
                List<?> q = (List<?>) o;
                pts.add(new double[] {num(q.get(0)), num(q.get(1)), q.get(2) == null ? Double.NaN : num(q.get(2))});
            }
            compare(want, pts, "track " + i);
            errors += want.containsKey("error") ? 1 : 0;
        }
        pass(tracks.size() + " random tracks (" + errors + " refused), shape/cum values not bit-exact: " + inexact);
    }
}
