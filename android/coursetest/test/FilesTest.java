package io.github.drucewihlis.coursetest;

import java.io.IOException;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedList;
import java.util.List;
import java.util.Random;

/**
 * A pretend watch that talks like the Epix did in the logs of test 5 and 6. What it does with our list is made up: this shows that our side
 * is consistent, not that the real watch deletes. Run by tools/build_coursetest.sh.
 */
public final class FilesTest {
    /** Takes our pieces apart, answers in pieces of 60 bytes. */
    static final class Watch implements Files.Link {
        final List<String> courses = new ArrayList<String>(), said = new ArrayList<String>();
        final List<Integer> asked = new ArrayList<Integer>();
        final LinkedList<byte[]> out = new LinkedList<byte[]>();
        final Wire.Unframer in = new Wire.Unframer();
        int bit = 0x10, form, places = 3, rides = 2, syncs, naming;     // form -1: it never deletes
        boolean eatsPlace, eatsRide, full;
        long last;
        byte[] coming;
        int at, sum;

        Watch() {
            send(5024, Wire.join(Wire.body(2, 150, 2, 3943, 4, 12345, 2, 2808, 2, 500), new byte[] {0, 0, 0}));
            send(5050, new byte[] {2, 1, 1});
            send(5043, new byte[300]);
        }

        void send(int type, byte[] body) {
            byte[] f = Wire.frame(type, body);
            for (int i = 0; i < f.length; i += 60) {
                out.add(Arrays.copyOfRange(f, i, Math.min(f.length, i + 60)));
            }
        }

        @Override
        public void write(byte[] piece) {
            check(piece.length <= 19, "piece size");
            for (byte[] m : in.add(piece, 0)) {
                int type = Wire.u16(m, 0);
                byte[] b = Arrays.copyOfRange(m, 2, m.length);
                asked.add(type);
                if (type == 5043 || type == 5044) {
                    check(Wire.u32(b, 2) == 0 && Wire.u32(b, 6) == b.length - 14 && Wire.u32(b, 10) == b.length - 14, "envelope");
                    check(b.length + 6 <= 500, "fits into a packet, " + b.length);
                    Proto p = new Proto(Arrays.copyOfRange(b, 14, b.length));
                    if (p.has(43)) {
                        files(Wire.u16(b, 0), p.one(43));
                    } else {
                        sync(p.one(22));
                    }
                } else if (type == 5005) {
                    check(b[4] == (byte) 128 && b[5] == 6 && b.length == 22, "create layout");
                    coming = new byte[(int) Wire.u32(b, 0)];
                    at = sum = 0;
                    send(5000, Wire.body(2, 5005, 1, 0, 1, 0, 2, 65531, 1, 128, 1, 6, 2, 9));
                } else if (type == 5003) {
                    check(Wire.u16(b, 0) == 65531 && Wire.u32(b, 2) == coming.length, "upload layout");
                    send(5000, Wire.body(2, 5003, 1, 0, 1, 0, 4, 0, 4, coming.length, 2, 0));
                } else if (type == 5004) {
                    sum = Wire.crc(b, 7, b.length, sum);
                    check(b.length + 6 <= 375 && Wire.u32(b, 3) == at && Wire.u16(b, 1) == sum, "upload piece");
                    System.arraycopy(b, 7, coming, at, b.length - 7);
                    at += b.length - 7;
                    send(5000, Wire.body(2, 5004, 1, 0, 1, 0, 4, at));
                    if (at == coming.length) {
                        courses.add(Wire.fit(coming).name);
                    }
                } else if (type != 5000 && type != 5030) {
                    send(5000, Wire.body(2, type, 1, 0, 1, 0));
                }
            }
        }

        /** The file service, two pages, the name only on the first of a type, the answer in two pieces. */
        void files(int id, Proto p) {
            boolean second = p.one(9).has(1);
            byte[] r = Proto.whole(1, 0);
            for (int i = 0; i < (second ? rides : courses.size()); i++) {
                byte[] name = i == 0 ? Proto.bytes(2, (second ? "FIT_TYPE_4" : "FIT_TYPE_6").getBytes()) : new byte[0];
                r = Wire.join(r, Proto.bytes(4, Proto.bytes(2, Wire.join(name, Proto.whole(3, 7)))));
            }
            r = Proto.bytes(43, Proto.bytes(10, second ? r : Wire.join(r, Proto.whole(2, 1))));
            int half = r.length / 2;
            send(5000, Wire.body(2, 5043, 1, 0, 2, id, 4, 0, 1, 0, 1, 0));
            send(5044, Wire.join(Wire.body(2, id, 4, 0, 4, r.length, 4, half), Arrays.copyOf(r, half)));
            send(5044, Wire.join(Wire.body(2, id, 4, half, 4, r.length, 4, r.length - half), Arrays.copyOfRange(r, half, r.length)));
        }

        void sync(Proto e) {
            int what = e.first();
            Proto q = e.one(what);
            if (what == 1) {
                full = q.number(1, 0) == 1;
                syncs++;
                naming = 0;
                tell(5044, 2, Proto.whole(1, 1));
                byte[] p = new byte[0];
                for (int i = 0; full && i < places; i++) {
                    p = Wire.join(p, Proto.bytes(1, Proto.bytes(1, id("place " + i))));
                }
                tell(5043, 14, Proto.bytes(1, p));
            } else if (what == 15) {
                byte[] l = Proto.bytes(1, line("a ride", 2));
                for (String c : courses) {
                    l = Wire.join(l, Proto.bytes(1, line(c, 9)));
                }
                tell(5043, 24, Wire.join(full ? Proto.bytes(1, l) : new byte[0], Proto.whole(2, 1)));
            } else if (what == 25 && q.has(2) || what == 29 && q.has(1)) {
                Proto op = what == 25 ? q.one(2) : q.one(1);
                check(Arrays.equals(op.raw(1), id(courses.get(naming))) && op.number(2, 0) == 1, "asks for the name");
                tell(5043, 28, Wire.join(Proto.whole(1, 0), Proto.bytes(2, Wire.join(Proto.bytes(1, op.raw(1)), Proto.whole(2, 9),
                        Proto.bytes(4, Proto.bytes(2, courses.get(naming++).getBytes()))))));
            } else if (what == 25 || what == 29) {
                tell(5043, 18, Wire.join(Proto.whole(1, last), Proto.whole(2, 1), Proto.whole(3, 0x73)));
            } else if (what == 19) {
                check(full != q.has(1) && (full || q.number(1, 0) > last), "changes only in a short sync, with a number that grows");
                last = q.number(1, last);
                tell(5043, q.number(3, 0) == bit ? 26 : 30, Proto.bytes(1, Proto.bytes(1, id("another"))));
            } else if (what == 27) {
                Proto list = q.has(2) && q.raw(2).length == 0 ? q.one(1) : q.has(3) ? q.one(3) : q.one(2);
                Proto first = list.one(1);
                int is = list.all().length > 0 && q.raw(1).length > 0 ? 4 : q.has(3) ? 3 : first.has(8) ? 1 : first.has(4) ? 0 : 2;
                for (Proto l : list.all(1)) {
                    check(l.number(2, 0) == 9 && l.number(3, 0) == 1, "deleted mark");
                    for (int i = courses.size() - 1; i >= 0 && is == form; i--) {
                        if (Arrays.equals(id(courses.get(i)), l.raw(1))) {
                            courses.remove(i);
                            places -= eatsPlace ? 1 : 0;
                            rides -= eatsRide ? 1 : 0;
                        }
                    }
                }
                tell(5043, 30, Proto.bytes(1, Proto.bytes(1, id("another"))));
            } else if (what == 31) {
                tell(5043, 3, Proto.whole(1, 1));
            }
        }

        static byte[] id(String name) {
            return Arrays.copyOf(name.getBytes(), 16);
        }

        static byte[] line(String name, int type) {
            return Wire.join(Proto.bytes(1, id(name)), Proto.whole(2, type), Proto.bytes(4, Proto.whole(1, 5)), Proto.bytes(7, Proto.whole(1, 5)));
        }

        void tell(int type, int field, byte[] body) {
            byte[] m = Proto.bytes(22, Proto.bytes(field, body));
            send(type, Wire.join(Wire.body(2, 77, 4, 0, 4, m.length, 4, m.length), m));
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
            said.add(what);
        }

        @Override
        public void progress(String what) {
        }
    }

    public static void main(String[] a) throws Exception {
        frames();
        java.lang.reflect.Field way = Files.class.getDeclaredField("way");
        way.setAccessible(true);
        for (int[] kind : new int[][] {{0x02, 0}, {0x01, 1}, {0x10, 2}, {0x20, 3}, {0x10, 4}, {0x10, -1}, {0x04, 0}}) {
            way.setInt(null, -1);
            Watch w = new Watch();
            w.bit = kind[0];
            w.form = kind[1];
            for (int i = 0; i < 11; i++) {
                w.courses.add("Course " + i);
            }
            Files f = new Files(w);
            f.hello();
            List<Files.Course> c = f.courses(true);
            check(c.size() == 11 && "Course 0".equals(c.get(0).name) && "Course 10".equals(c.get(10).name), "list with names");
            check(!w.asked.contains(5006) && w.last == 0, "looking changes nothing");
            List<Files.Course> left = f.remove(c.subList(3, 4));
            boolean can = kind[1] >= 0 && kind[0] != 4;
            check(left.size() == (can ? 10 : 11) && w.courses.contains("Course 3") != can && w.courses.contains("Course 4"), "one, " + w.said);
            if (can) {
                int before = w.syncs;
                w.courses.add("New one");
                check(f.remove(c).size() == 1 && w.courses.equals(Arrays.asList("New one")), "all that were shown, not the one that came since");
                check(w.syncs - before == 2 + 3, "ten in three syncs, one look before and one after");
            }
        }
        for (int k = 0; k < 2; k++) {
            way.setInt(null, -1);
            Watch w = new Watch();
            w.eatsPlace = k == 0;
            w.eatsRide = k == 1;
            w.courses.addAll(Arrays.asList("One", "Two"));
            Files f = new Files(w);
            f.hello();
            try {
                f.remove(f.courses(true).subList(0, 1));
                check(false, "must stop");
            } catch (IOException e) {
                check(("" + e.getMessage()).startsWith("STOP") && w.courses.size() == 1, "stops, " + e);
            }
        }
        Watch w = new Watch();
        Files f = new Files(w);
        f.hello();
        byte[] mine = TestCourse.make("Unfucked test", 1160000000L);
        check(Wire.fit(mine).type == 6 && Wire.crc(mine, 0, mine.length, 0) == 0, "test course");
        f.upload(mine);
        check(Arrays.equals(w.coming, mine) && "Unfucked test".equals(f.courses(true).get(0).name), "upload");
        System.out.println("FilesTest ok");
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
