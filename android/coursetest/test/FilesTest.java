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
    static class Watch implements Files.Link {
        final List<byte[]> files = new ArrayList<byte[]>();     // position + 1 = index, null = deleted
        final List<Integer> types = new ArrayList<Integer>(), asked = new ArrayList<Integer>();
        final LinkedList<byte[]> out = new LinkedList<byte[]>();
        final Wire.Unframer in = new Wire.Unframer();
        final List<Long> ids = new ArrayList<Long>();           // courses only the newer service knows
        boolean deletes = true, limits = true, breakOnce, lists = true, hasNewer = true, tail;     // tail: the ids end with the old number
        int wants = 1;                                          // the direction the delete of the newer service insists on
        byte[] coming;
        int needs, rights;                                      // delete only after these rights were set, 0 = always
        byte[] sending;
        int at, sum, end;

        Watch() {
            Files.forget();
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
                    sending = index == 0 ? directory() : index <= files.size() ? files.get(index - 1) : null;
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
                    check(b.length == (type == 5006 ? 2 : 3) && (type == 5006 || b[2] == 0x10 || (b[2] & 0x80) != 0), "delete layout");
                    rights = type == 5008 ? b[2] & 0xff : rights;
                    boolean goes = type == 5008 ? b[2] == 0x10 && needs == 0 : deletes && (needs == 0 || rights == needs);
                    if (goes) {
                        for (int k = ids.size() - 1; k >= 0; k--) {
                            if (tail && (ids.get(k) & 0xffff) == Wire.u16(b, 0)) {
                                ids.remove(k);
                            }
                        }
                        files.set(Wire.u16(b, 0) - 1, null);
                    }
                    send(5000, Wire.body(2, type, 1, goes || type == 5008 ? 0 : 2));
                } else if (type == 5043) {
                    newer(b);
                } else if (type == 5044) {
                    answered(b);
                } else if (type == 5005) {
                    check(b[4] == (byte) 128 && b[5] == 6 && b.length == 22, "create layout");
                    coming = new byte[(int) Wire.u32(b, 0)];
                    at = sum = 0;
                    send(5000, Wire.body(2, 5005, 1, 0, 1, 0, 2, files.size() + 1, 1, 128, 1, 6, 2, 9));
                } else if (type == 5003) {
                    check(Wire.u16(b, 0) == files.size() + 1 && Wire.u32(b, 2) == coming.length, "upload layout");
                    send(5000, Wire.body(2, 5003, 1, 0, 1, 0, 4, 0, 4, coming.length, 2, 0));
                } else if (type == 5004) {
                    sum = Wire.crc(b, 7, b.length, sum);
                    check(b.length + 6 <= 375 && Wire.u32(b, 3) == at && Wire.u16(b, 1) == sum, "upload piece");
                    System.arraycopy(b, 7, coming, at, b.length - 7);
                    at += b.length - 7;
                    send(5000, Wire.body(2, 5004, 1, 0, 1, 0, 4, at));
                    if (at == coming.length) {
                        files.add(coming);
                        types.add(6);
                    }
                } else if (type != 5000 && type != 5030) {
                    send(5000, Wire.body(2, type, 1, 0, 1, 0));
                }
            }
        }

        long length(long id) {
            int i = (int) id & 0xffff;
            return i > 0 && i <= files.size() && files.get(i - 1) != null ? files.get(i - 1).length : 40000;
        }

        int listens = -1;     // summary * 10 + digest it understands, -1 = none
        boolean full, eats;     // eats: a saved place goes with it
        int places = 3;

        void answered(byte[] b) {
            Proto e = new Proto(Arrays.copyOfRange(b, 14, b.length)).one(22);
            if (e.has(15)) {
                byte[] lines = new byte[0];
                for (long id : ids) {
                    lines = Wire.join(lines, Proto.bytes(1, Wire.join(Proto.bytes(1, uuid((int) (id & 0xffff) - 1)), Proto.whole(2, 9))));
                }
                tell(24, full ? Proto.bytes(1, lines) : new byte[0]);
            } else if (e.has(25) || e.has(29)) {                // names one by one, then: what has changed on your side?
                Proto op = e.has(25) ? e.one(25).one(2) : e.one(29).one(1);
                if (op.has(1)) {
                    int i = op.raw(1)[15];
                    tell(28, Wire.join(Proto.whole(1, 0), Proto.bytes(2, Wire.join(Proto.bytes(1, op.raw(1)), Proto.whole(2, 9),
                            Proto.bytes(4, Proto.bytes(2, ("Course " + i).getBytes()))))));
                } else {
                    tell(18, Proto.whole(3, 115));
                }
            } else if (e.has(19)) {
                Proto q = e.one(19);
                int kind = !q.has(1) ? -1 : q.has(3) ? 2 : q.number(2, -1) == 1 ? 1 : q.has(2) ? 3 : 0;
                check(full == (kind == -1), "changes only in a short sync");
                if (listens >= 0 && kind == listens / 10) {
                    tell(26, new byte[0]);
                } else {
                    tell(3, Proto.whole(1, 1));
                }
            } else if (e.has(27)) {
                Proto q = e.one(27);
                boolean turned = q.has(1) && q.raw(1).length > 0;
                Proto l = turned ? q.one(1) : q.has(3) ? q.one(3) : q.one(2);
                int kind = turned ? 3 : q.has(3) ? 2 : l.one(1).has(4) ? 0 : 1;
                if (kind == listens % 10) {
                    drop(l);
                }
                tell(3, Proto.whole(1, 1));
            }
        }

        void sync(Proto e) {
            full = e.one(1).number(1, 0) == 1;
            send(5044, wrap(2, Proto.whole(1, 1)));
            byte[] p = new byte[0];
            for (int i = 0; full && i < places; i++) {
                p = Wire.join(p, Proto.bytes(1, Proto.bytes(1, uuid(i))));
            }
            tell(14, Proto.bytes(1, p));
        }

        void drop(Proto digest) {
            Proto l = digest.one(1);
            check(l.number(2, 0) == 9 && l.number(3, 0) == 1 && digest.all(1).size() == 1, "deleted mark");
            places -= eats ? 1 : 0;
            int i = l.raw(1)[15];
            files.set(i, null);
            ids.remove(0x4547e08c00000000L + i + 1);
        }

        static byte[] uuid(int i) {
            byte[] u = new byte[16];
            u[15] = (byte) i;
            return u;
        }

        static byte[] wrap(int field, byte[] body) {
            byte[] m = Proto.bytes(22, Proto.bytes(field, body));
            return Wire.join(Wire.body(2, 78, 4, 0, 4, m.length, 4, m.length), m);
        }

        void tell(int field, byte[] body) {
            send(5043, wrap(field, body));
        }

        /** Two courses a page, the type name only on the first, the answer in two pieces. */
        void newer(byte[] b) {
            Proto e = new Proto(Arrays.copyOfRange(b, 14, b.length)).one(22);
            if (e.first() > 0) {
                sync(e);
                return;
            }
            check(Wire.u32(b, 2) == 0 && Wire.u32(b, 6) == b.length - 14 && Wire.u32(b, 10) == b.length - 14, "envelope");
            if (!hasNewer) {
                send(5000, Wire.body(2, 5043, 1, 0, 2, Wire.u16(b, 0), 4, 0, 1, 1, 1, 101));
                return;
            }
            send(5000, Wire.body(2, 5043, 1, 0, 2, Wire.u16(b, 0), 4, 0, 1, 0, 1, 0));
            Proto p = new Proto(Arrays.copyOfRange(b, 14, b.length)).one(43);
            byte[] r;
            if (p.has(9)) {
                int from = (int) p.one(9).number(1, 0);
                r = Proto.whole(1, 0);
                byte[] ride = Wire.join(Proto.bytes(1, Wire.join(Proto.fixed(1, 5), Proto.fixed(2, 6))),
                        Proto.bytes(2, Wire.join(Proto.bytes(2, "FIT_TYPE_4".getBytes()), Proto.whole(3, 8))));
                r = from == 0 ? Wire.join(r, Proto.bytes(4, ride)) : r;
                for (int i = from; i < Math.min(from + 2, ids.size()); i++) {
                    byte[] kind = i == from ? Wire.join(Proto.bytes(2, "FIT_TYPE_6".getBytes()), Proto.whole(3, 7)) : Proto.whole(3, 7);
                    r = Wire.join(r, Proto.bytes(4, Wire.join(Proto.bytes(1, Wire.join(Proto.fixed(1, ids.get(i)), Proto.fixed(2, -2))),
                            Proto.bytes(2, kind), Proto.whole(3, length(ids.get(i))))));
                }
                r = Proto.bytes(10, from + 2 < ids.size() ? Wire.join(r, Proto.whole(2, from + 2)) : r);
            } else {
                Proto d = p.one(13), id = d.one(1);
                check(id.number(2, 0) == -2, "id layout");
                boolean right = d.number(2, -1) == wants;
                r = Proto.bytes(14, Proto.whole(1, !right ? 5 : ids.remove((Long) id.number(1, 0)) ? 0 : 1));
            }
            r = Proto.bytes(43, r);
            int half = r.length / 2;
            send(5044, Wire.join(Wire.body(2, Wire.u16(b, 0), 4, 0, 4, r.length, 4, half), Arrays.copyOf(r, half)));
            send(5044, Wire.join(Wire.body(2, Wire.u16(b, 0), 4, half, 4, r.length, 4, r.length - half), Arrays.copyOfRange(r, half, r.length)));
        }

        byte[] directory() {
            byte[] d = new byte[0];
            if (!lists) {
                return d;
            }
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

        @Override
        public void progress(String what) {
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
        List<Files.Course> c = f.courses();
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
        c = f.courses();
        check(c.size() == 1 && c.get(0).index == 3 && w.files.get(0) != null, "only that one is gone");

        w.deletes = false;
        check(!f.remove(c.get(0), false) && f.courses().size() == 1, "refused");
        c.get(0).name = "Another";
        refuses(f, w, c.get(0));                 // the name on the screen is not the one on the watch
        c.get(0).name = "Short";
        check(f.remove(c.get(0), true) && f.courses().isEmpty(), "archive");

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
        newer();
        bySync();
        explore();
        hidden();
        System.out.println("FilesTest ok");
    }

    private static void newer() throws IOException {
        Watch w = new Watch();
        for (long i = 0; i < 5; i++) {
            w.ids.add(0x9000000000000000L + i);                  // the top bit set: read as unsigned
        }
        Files f = new Files(w);
        f.hello();
        List<Files.Course> c = f.courses();
        check(c.size() == 5 && c.get(4).newer && c.get(4).time == 0x90000000L && c.get(4).size == 40000, "newer list, " + c.size());
    }

    /** As the Epix answered: lists but does not delete, asks in the Explore sync what has changed. */
    private static void bySync() throws IOException {
        for (int listens : new int[] {0, 1, 2, 3, 10, 23, 31, -1}) {
            Watch w = new Watch();
            w.tail = true;
            w.lists = w.deletes = false;
            w.listens = listens;
            for (int i = 0; i < 6; i++) {
                w.files.add(fit(i == 0 ? 4 : 6, "Course " + i, 100 + 10 * i));
                w.types.add(i == 0 ? 4 : 6);
                w.ids.add(0x4547e08c00000000L + i + 1);
            }
            Files f = new Files(w);
            f.hello();
            List<Files.Course> c = f.courses();
            check(f.name(c.get(2)) && "Course 2".equals(c.get(2).name) && c.get(2).index == 3, "name by size, " + c.get(2).name);
            boolean yes = f.remove(c.get(2), false);
            check(yes == listens >= 0 && f.courses().size() == (yes ? 5 : 6) && (w.files.get(2) == null) == yes, "sync delete " + listens);
            check(!w.asked.contains(5006) && !w.asked.contains(5008) && w.files.get(0) != null && w.files.get(3) != null, "nothing else");
            if (!yes) {
                continue;
            }
            check(f.remove(c.get(3), false) && w.files.get(3) == null, "the second one");
            c.get(4).name = "Another";
            try {
                f.remove(c.get(4), false);
                check(false, "wrong name");
            } catch (IOException e) {
                check(w.files.get(4) != null, "wrong name, nothing deleted");
            }
        }
        Watch w = new Watch();
        w.tail = w.eats = true;
        w.listens = 0;
        w.files.add(fit(6, "Course 0", 100));
        w.types.add(6);
        w.ids.add(0x4547e08c00000001L);
        Files f = new Files(w);
        f.hello();
        try {
            f.remove(f.courses().get(0), false);
            check(false, "must stop");
        } catch (IOException e) {
            check(e.getMessage() != null && e.getMessage().contains("saved places"), "" + e);
        }
    }

    /** The watch asks, we answer: two courses and a track, then the end. */
    private static void explore() throws IOException {
        final List<String> said = new ArrayList<String>(), got = new ArrayList<String>();
        Watch w = new Watch() {
            int step;

            @Override
            void newer(byte[] b) {
                step(new Proto(Arrays.copyOfRange(b, 14, b.length)).one(22));
            }

            @Override
            void answered(byte[] b) {
                check(Wire.u16(b, 0) == 77, "the id of the question");
                step(new Proto(Arrays.copyOfRange(b, 14, b.length)).one(22));
            }

            void step(Proto p) {
                got.add(p.first() + "");
                byte[] u1 = "0123456789abcdef".getBytes(), u2 = "fedcba9876543210".getBytes();
                step++;
                if (step == 1) {
                    ask(2, Proto.whole(1, 2));                              // refused with courses
                } else if (step == 2) {
                    check(!p.one(1).has(4), "second try without");
                    ask(2, Proto.whole(1, 1));
                    ask(26, new byte[0]);
                } else if (step == 3) {
                    ask(24, Proto.bytes(1, Wire.join(line(u1, 9), line(u1, 0), line(u2, 9))));
                } else if (step == 4 || step == 5) {
                    Proto op = step == 4 ? p.one(25).one(2) : p.one(29).one(1);
                    check(Arrays.equals(op.raw(1), step == 4 ? u1 : u2) && op.number(2, 0) == 1, "asks for the name");
                    ask(28, Wire.join(Proto.whole(1, 0), Proto.bytes(2, Wire.join(line0(op.raw(1), 9), Proto.bytes(4, Proto.bytes(2, "Name".getBytes()))))));
                } else {
                    ask(3, Proto.whole(1, 1));
                }
            }

            byte[] line0(byte[] u, int type) {
                return Wire.join(Proto.bytes(1, u), Proto.whole(2, type));
            }

            byte[] line(byte[] u, int type) {
                return Proto.bytes(1, line0(u, type));
            }

            void ask(int field, byte[] body) {
                byte[] m = Proto.bytes(22, Proto.bytes(field, body));
                send(field == 2 ? 5044 : 5043, Wire.join(Wire.body(2, 77, 4, 0, 4, m.length, 4, m.length), m));
            }

            @Override
            public void say(String what) {
                said.add(what);
            }
        };
        Files f = new Files(w);
        f.hello();
        f.explore(null, 0, 0);
        check(got.equals(Arrays.asList("1", "1", "27", "25", "29", "29")), "answers " + got);
        check(said.contains("sync ended: 1, lines by type {0=1, 9=2}"), "log " + said);
    }

    private static void hidden() throws IOException {
        Watch w = new Watch();
        w.lists = w.hasNewer = false;
        w.files.add(fit(4, "a ride", 500));
        w.files.add(null);
        w.files.add(fit(6, "Hidden", 900));
        w.types.addAll(Arrays.asList(4, 6, 6));
        for (int i = 3; i < 400; i++) {
            w.files.add(null);
            w.types.add(6);
        }
        Files f = new Files(w);
        f.hello();
        byte[] mine = TestCourse.make("Unfucked test", 1160000000L);
        check(Wire.fit(mine).type == 6 && "Unfucked test".equals(Wire.fit(mine).name) && Wire.crc(mine, 0, mine.length, 0) == 0, "test course");
        List<Files.Course> c = f.courses();
        check(c.size() == 1 && c.get(0).index == 3 && f.name(c.get(0)) && "Hidden".equals(c.get(0).name), "found by number");
        check(f.remove(c.get(0), false) && w.files.get(2) == null && w.files.get(0) != null, "hidden delete");
        check(f.upload(mine) == 401 && Arrays.equals(w.files.get(400), mine), "upload");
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
