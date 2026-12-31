package io.github.drucewihlis.edgephone;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.zip.CRC32;

/** A route as a FIT course file for a watch. The same track and name always give the same bytes. No Android classes here. */
final class Course {
    static final int MAX_POINTS = 2000;      // about 40 KB: it goes over Bluetooth
    private static final int ENUM = 0, STRING = 7, U16 = 0x84, S32 = 0x85, U32 = 0x86, U32Z = 0x8c;
    private static final long EPOCH = 1104537600L;     // 2025-01-01 in FIT time (seconds since 1989-12-31)
    private static final double SPEED = 5;             // m/s, only so that the times go up

    /** pts = {lat, lon, ele}, ele may be NaN. */
    static byte[] fit(String name, List<double[]> track) {
        List<double[]> pts = thin(track);
        int n = pts.size();
        double[] dist = new double[n];
        for (int i = 1; i < n; i++) {
            dist[i] = dist[i - 1] + metres(pts.get(i - 1), pts.get(i));
        }
        Out all = new Out();
        byte[] title = title(name);
        double[] first = pts.get(0), last = pts.get(n - 1);
        long unique = unique(title, pts), start = EPOCH + unique % 10000000L, cm = Math.round(dist[n - 1] * 100), ms = Math.round(dist[n - 1] / SPEED * 1000);
        all.def(0, 0, 0, 1, ENUM, 1, 2, U16, 2, 2, U16, 3, 4, U32Z, 4, 4, U32);                 // file: a course
        all.put(1, 0, 1, 6, 2, 255, 2, 1, 4, unique | 1, 4, start);
        all.def(1, 31, 4, 1, ENUM, 5, 16, STRING);                                              // its name, sport 2 = cycling
        all.put(1, 1, 1, 2);
        all.write(title, 0, title.length);
        all.def(2, 19, 253, 4, U32, 2, 4, U32, 3, 4, S32, 4, 4, S32, 5, 4, S32, 6, 4, S32, 7, 4, U32, 8, 4, U32, 9, 4, U32);    // the lap
        all.put(1, 2, 4, start, 4, start, 4, semi(first[0]), 4, semi(first[1]), 4, semi(last[0]), 4, semi(last[1]), 4, ms, 4, ms, 4, cm);
        all.def(3, 21, 253, 4, U32, 0, 1, ENUM, 1, 1, ENUM);
        all.put(1, 3, 4, start, 1, 0, 1, 0);                                                    // timer: start
        all.def(4, 20, 253, 4, U32, 0, 4, S32, 1, 4, S32, 2, 2, U16, 5, 4, U32);
        double ele = 0;
        for (int i = n - 1; i >= 0; i--) {                                                      // the first height there is
            ele = Double.isNaN(pts.get(i)[2]) ? ele : pts.get(i)[2];
        }
        for (int i = 0; i < n; i++) {
            double[] p = pts.get(i);
            ele = Double.isNaN(p[2]) ? ele : p[2];
            all.put(1, 4, 4, start + (long) (dist[i] / SPEED), 4, semi(p[0]), 4, semi(p[1]), 2, Math.round((ele + 500) * 5), 4, Math.round(dist[i] * 100));
        }
        all.put(1, 3, 4, start + ms / 1000, 1, 0, 1, 9);                                        // timer: stop
        byte[] data = all.toByteArray();
        Out file = new Out();
        file.put(1, 14, 1, 16, 2, 2100, 4, data.length, 1, '.', 1, 'F', 1, 'I', 1, 'T');
        file.put(2, crc(file.toByteArray()));
        file.write(data, 0, data.length);
        file.put(2, crc(file.toByteArray()));
        return file.toByteArray();
    }

    /** What the watch knows a course by: another track or name = another key. */
    static String key(byte[] fit) {
        CRC32 c = new CRC32();
        c.update(fit, 0, fit.length);
        return String.format(Locale.US, "%08x", c.getValue());
    }

    /** Leaves out points on a straight line, more and more of them until the rest fits. */
    static List<double[]> thin(List<double[]> pts) {
        List<double[]> out = pts;
        for (double off = 2, gap = 100; out.size() > MAX_POINTS; off *= 1.5, gap *= 1.5) {
            boolean[] keep = new boolean[pts.size()];
            keep[0] = keep[pts.size() - 1] = true;
            ArrayList<int[]> todo = new ArrayList<int[]>();
            todo.add(new int[] {0, pts.size() - 1});
            while (!todo.isEmpty()) {
                int[] part = todo.remove(todo.size() - 1);
                int far = -1;
                double most = off;
                for (int i = part[0] + 1; i < part[1]; i++) {
                    double d = aside(pts.get(i), pts.get(part[0]), pts.get(part[1]));
                    if (d > most) {
                        most = d;
                        far = i;
                    }
                }
                if (far > 0) {
                    keep[far] = true;
                    todo.add(new int[] {part[0], far});
                    todo.add(new int[] {far, part[1]});
                }
            }
            out = new ArrayList<double[]>();
            double since = 0;
            for (int i = 0; i < keep.length; i++) {
                since += i > 0 ? metres(pts.get(i - 1), pts.get(i)) : 0;
                if (keep[i] || since >= gap) {         // the heights need points on straight roads too
                    out.add(pts.get(i));
                    since = 0;
                }
            }
        }
        return out;
    }

    private static double metres(double[] a, double[] b) {
        double la = Math.toRadians(a[0]), lb = Math.toRadians(b[0]);
        double x = Math.sin((lb - la) / 2), y = Math.sin(Math.toRadians(b[1] - a[1]) / 2);
        return 2 * 6371008.8 * Math.asin(Math.min(1, Math.sqrt(x * x + Math.cos(la) * Math.cos(lb) * y * y)));
    }

    /** Metres from p to the line a-b. */
    private static double aside(double[] p, double[] a, double[] b) {
        double k = 111195, kx = k * Math.cos(Math.toRadians(a[0]));
        double bx = (b[1] - a[1]) * kx, by = (b[0] - a[0]) * k, px = (p[1] - a[1]) * kx, py = (p[0] - a[0]) * k;
        double len = bx * bx + by * by, t = len > 0 ? Math.max(0, Math.min(1, (px * bx + py * by) / len)) : 0;
        return Math.hypot(px - t * bx, py - t * by);
    }

    /** 15 bytes and a zero, no character cut in two: the watch shows no more. */
    private static byte[] title(String name) {
        byte[] out = new byte[16];
        int at = 0;
        try {
            for (int i = 0; i < name.length(); ) {
                int c = name.codePointAt(i);
                byte[] b = new String(Character.toChars(c)).getBytes("UTF-8");
                if (at + b.length > 15) {
                    break;
                }
                System.arraycopy(b, 0, out, at, b.length);
                at += b.length;
                i += Character.charCount(c);
            }
        } catch (IOException e) {
            throw new IllegalStateException(e);
        }
        return out;
    }

    private static long unique(byte[] title, List<double[]> pts) {
        CRC32 c = new CRC32();
        c.update(title, 0, title.length);
        Out o = new Out();
        for (double[] p : pts) {
            o.put(4, semi(p[0]), 4, semi(p[1]));
        }
        c.update(o.toByteArray(), 0, o.size());
        return c.getValue();
    }

    private static long semi(double degrees) {
        return Math.round(degrees * (1L << 31) / 180);
    }

    static int crc(byte[] b) {
        int c = 0;
        for (byte x : b) {
            c ^= x & 0xff;
            for (int k = 0; k < 8; k++) {
                c = (c & 1) != 0 ? c >>> 1 ^ 0xa001 : c >>> 1;
            }
        }
        return c;
    }

    private static final class Out extends ByteArrayOutputStream {
        /** bytes, value, bytes, value ... little endian */
        void put(long... v) {
            for (int i = 0; i < v.length; i += 2) {
                for (int k = 0; k < v[i]; k++) {
                    write((int) (v[i + 1] >> 8 * k));
                }
            }
        }

        /** fields = number, bytes, type ... */
        void def(int local, int message, int... fields) {
            put(1, 0x40 | local, 1, 0, 1, 0, 2, message, 1, fields.length / 3);
            for (int f : fields) {
                write(f);
            }
        }
    }

    private Course() {
    }
}
