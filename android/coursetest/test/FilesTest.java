package io.github.drucewihlis.coursetest;

import java.io.IOException;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedList;
import java.util.List;
import java.util.Random;

/** A pretend watch. It shows that our side is consistent, not that the real watch does the same. Run by tools/build_coursetest.sh. */
public final class FilesTest {
    /** Takes our pieces apart, answers in pieces of 60 bytes. */
    static final class Watch implements Files.Link {
        final List<byte[]> files = new ArrayList<byte[]>();     // position + 1 = index, null = deleted
        final List<Integer> types = new ArrayList<Integer>(), asked = new ArrayList<Integer>();
        final LinkedList<byte[]> out = new LinkedList<byte[]>();
        final Wire.Unframer in = new Wire.Unframer();
        boolean deletes = true, limits = true, breakOnce;
        byte[] sending;
        int at, sum, end;

        Watch() {
            send(5024, Wire.join(Wire.body(2, 150, 2, 3943, 4, 12345, 2, 1900, 2, 500), new byte[] {0, 0, 0}));
            send(5050, new byte[] {2, 1, 1});
            send(5043, new byte[300]);
        }

        void send(int type, byte[] body) {
            byte[] f = Wire.frame(type, body);
            for (int i = 0; i < f.length; i += 60) {
                out.add(Arrays.copyOfRange(f, i, Math.min(f.length, i + 60)));
            }
        }

        void chunk() {
            int n = Math.min(200, end - at);
            int now = Wire.crc(sending, at, at + n, sum);
            send(5004, Wire.join(Wire.body(1, 0, 2, breakOnce ? now ^ 1 : now, 4, at), Arrays.copyOfRange(sending, at, at + n)));
            if (!breakOnce) {
                at += n;
                sum = now;
            }
            breakOnce = false;
        }

        @Override
        public void write(byte[] piece) {
            check(piece.length <= 19, "piece size");
            for (byte[] m : in.add(piece, 0)) {
                int type = Wire.u16(m, 0);
                byte[] b = Arrays.copyOfRange(m, 2, m.length);
                asked.add(type);
                if (type == 5002) {
                    int index = Wire.u16(b, 0);
                    long limit = Wire.u32(b, 9);
                    sending = index == 0 ? directory() : files.get(index - 1);
                    if (sending == null) {
                        send(5000, Wire.body(2, 5002, 1, 0, 1, 1, 4, 0));
                        continue;
                    }
                    end = limit > 0 && limits ? (int) Math.min(limit, sending.length) : sending.length;
                    at = sum = 0;
                    send(5000, Wire.body(2, 5002, 1, 0, 1, 0, 4, sending.length));
                    if (end > 0) {
                        chunk();
                    }
                } else if (type == 5000 && Wire.u16(b, 0) == 5004) {
                    check(Wire.u32(b, 4) == at || b[3] == 2, "offset");
                    if (b[3] != 2 && at < end) {
                        chunk();
                    }
                } else if (type == 5006 || type == 5008) {
                    check(b.length == (type == 5006 ? 2 : 3) && (type == 5006 || b[2] == 0x10), "delete layout");
                    if (deletes || type == 5008) {
                        files.set(Wire.u16(b, 0) - 1, null);
                    }
                    send(5000, Wire.body(2, type, 1, deletes || type == 5008 ? 0 : 2));
                } else if (type != 5000 && type != 5030) {
                    send(5000, Wire.body(2, type, 1, 0, 1, 0));
                }
            }
        }

        byte[] directory() {
            byte[] d = new byte[0];
            for (int i = 0; i < files.size(); i++) {
                if (files.get(i) != null) {
                    d = Wire.join(d, Wire.body(2, i + 1, 1, 128, 1, types.get(i), 2, i + 7, 1, 0, 1, 0xf0, 4, files.get(i).length, 4, 1100000000L));
                }
            }
            return d;
        }

        @Override
        public byte[] read(long ms) throws IOException {
            if (out.isEmpty()) {
                throw new IOException("nothing more comes");
            }
            return out.removeFirst();
        }

        @Override
        public void say(String what) {
        }
    }

    /** file_id with the type, course with the name, then filler records. */
    static byte[] fit(int type, String name, int records) {
        byte[] n = Arrays.copyOf(name.getBytes(java.nio.charset.StandardCharsets.UTF_8), 40);
        byte[] data = Wire.join(new byte[] {0x40, 0, 0, 0, 0, 2, 0, 1, 0, 4, 4, (byte) 0x86}, new byte[] {0, (byte) type, 1, 2, 3, 4},
                new byte[] {0x41, 0, 1, 0, 31, 2, 4, 1, 0, 5, 40, 7}, new byte[] {1, 2}, n, new byte[] {0x42, 0, 0, 20, 0, 1, 0, 4, (byte) 0x85});
        byte[] fill = new byte[records * 5];
        new Random(1).nextBytes(fill);
        for (int i = 0; i < fill.length; i += 5) {
            fill[i] = 2;
        }
        data = Wire.join(data, fill);
        byte[] head = Wire.join(Wire.body(1, 14, 1, 16, 2, 2100, 4, data.length), new byte[] {'.', 'F', 'I', 'T'});
        byte[] f = Wire.join(head, Wire.body(2, Wire.crc(head, 0, 12, 0)), data);
        return Wire.join(f, Wire.body(2, Wire.crc(f, 0, f.length, 0)));
    }

    public static void main(String[] a) throws IOException {
        frames();
        Watch w = new Watch();
        w.files.add(fit(4, "a ride", 500));
        w.files.add(fit(6, "Бильбао \u2013 Gorbeia", 900));
        w.files.add(fit(6, "Short", 3));
        w.types.addAll(Arrays.asList(4, 6, 6));
        w.breakOnce = true;
        Files f = new Files(w);
        f.hello();
        List<Files.Course> c = f.list();
        check(c.size() == 2 && c.get(0).index == 2 && c.get(0).number == 8 && c.get(0).flags == 0xf0, "list");
        f.name(c.get(0));
        f.name(c.get(1));
        check("Бильбао \u2013 Gorbeia".equals(c.get(0).name) && "Short".equals(c.get(1).name), "names");
        w.limits = false;
        f.name(c.get(0));
        check(c.get(0).name != null, "a watch that does not keep to the limit");
        check(!w.asked.contains(5006) && !w.asked.contains(5008), "reading changes nothing");

        byte[] whole = w.files.get(1);
        check(f.remove(c.get(0), false), "delete");
        c = f.list();
        check(c.size() == 1 && c.get(0).index == 3 && w.files.get(0) != null, "only that one is gone");

        w.deletes = false;
        check(!f.remove(c.get(0), false) && f.list().size() == 1, "refused");
        c.get(0).name = "Another";
        refuses(f, w, c.get(0));                 // the name on the screen is not the one on the watch
        c.get(0).name = "Short";
        check(f.remove(c.get(0), true) && f.list().isEmpty(), "archive");

        w.deletes = true;
        Files.Course ride = new Files.Course();
        ride.index = 1;
        ride.size = w.files.get(0).length;
        refuses(f, w, ride);                     // a ride is never deleted
        ride.index = 0;
        refuses(f, w, ride);                     // nor index 0, the list itself
        check(w.files.get(0) != null, "the ride is still there");
        for (int i = 0; i < whole.length; i++) {
            Wire.fit(Arrays.copyOf(whole, i));                    // cut anywhere: no exception
        }
        System.out.println("FilesTest ok");
    }

    private static void refuses(Files f, Watch w, Files.Course c) {
        w.asked.clear();
        try {
            f.remove(c, false);
        } catch (IOException e) {
            check(!w.asked.contains(5006) && !w.asked.contains(5008), "nothing was sent");
            return;
        }
        check(false, "must refuse");
    }

    private static void frames() {
        check(Wire.crc("123456789".getBytes(), 0, 9, 0) == 0xbb3d, "CRC-16/ARC");
        Random r = new Random(2);
        for (int n = 0; n < 1100; n++) {
            byte[] b = new byte[n];
            r.nextBytes(b);
            for (int i = 0; n % 3 == 0 && i < n; i++) {
                b[i] = (byte) (n % 2 == 0 ? 7 : i % 5);
            }
            byte[] f = Wire.frame(5004, b);
            for (int i = 1; i < f.length - 1; i++) {
                check(f[i] != 0, "no zero inside");
            }
            List<byte[]> m = new Wire.Unframer().add(f, 0);
            check(m.size() == 1 && Wire.u16(m.get(0), 0) == 5004 && Arrays.equals(Arrays.copyOfRange(m.get(0), 2, n + 2), b), "frame " + n);
            f[f.length / 2] ^= 1;
            check(new Wire.Unframer().add(f, 0).isEmpty(), "broken frame " + n);
        }
    }

    static void check(boolean ok, String what) {
        if (!ok) {
            throw new AssertionError(what);
        }
    }
}
