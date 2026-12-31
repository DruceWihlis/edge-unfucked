package io.github.drucewihlis.coursetest;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedList;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

/**
 * Lists the courses of the watch and removes one. Blocking, for a worker thread. Own code, from public notes on the protocol.
 * What changes something on the watch is only in remove().
 */
final class Files {
    /** The way to the watch: pieces of at most 19 bytes out, any size in. */
    interface Link {
        void write(byte[] piece) throws IOException;
        /** null = nothing came in this time. */
        byte[] read(long ms) throws IOException;
        void say(String what);
    }

    static final class Course {
        int index, number, flags;
        long size, time;
        String name;

        boolean same(Course c) {
            return index == c.index && number == c.number && size == c.size && time == c.time;
        }
    }

    private static final int REPLY = 5000, GET = 5002, DATA = 5004, DELETE = 5006, FILTER = 5007, FLAG = 5008, INFO = 5024, EVENT = 5030,
            TYPES = 5031, CONFIG = 5050, AUTH = 5101;
    private static final int FIT = 128, COURSE = 6, ARCHIVE = 0x10, HEAD = 512, MAX = 8 << 20;
    private static final long WAIT = 15000;

    private final Link link;
    private final Wire.Unframer in = new Wire.Unframer();
    private final LinkedList<byte[]> waiting = new LinkedList<byte[]>();
    private boolean info, config;

    Files(Link link) {
        this.link = link;
    }

    /** The watch speaks first: it tells what it is and what it can. We answer with as little as possible. */
    void hello() throws IOException {
        long end = System.nanoTime() + WAIT * 1000000;
        while (!info || !config) {
            pump(end, "the greeting");
        }
        ask(TYPES, new byte[0]);
        send(EVENT, Wire.body(1, 8, 1, 0));     // ready for files
    }

    List<Course> list() throws IOException {
        ask(FILTER, new byte[1]);               // 0 = all files
        ask(TYPES, new byte[0]);
        byte[] dir = get(0, 0);
        List<Course> out = new ArrayList<Course>();
        Map<String, Integer> kinds = new TreeMap<String, Integer>();
        for (int i = 0; i + 16 <= dir.length; i += 16) {
            int kind = dir[i + 2] & 0xff, sub = dir[i + 3] & 0xff;
            Integer n = kinds.get(kind + "/" + sub);
            kinds.put(kind + "/" + sub, n == null ? 1 : n + 1);
            if (kind == FIT && sub == COURSE && Wire.u16(dir, i) != 0) {
                Course c = new Course();
                c.index = Wire.u16(dir, i);
                c.number = Wire.u16(dir, i + 4);
                c.flags = dir[i + 7] & 0xff;
                c.size = Wire.u32(dir, i + 8);
                c.time = Wire.u32(dir, i + 12);
                out.add(c);
            }
        }
        link.say("files by type: " + kinds);
        return out;
    }

    /** Reads only the start of the file, whole ones would take minutes. False = this is not a course. */
    boolean name(Course c) throws IOException {
        Wire.Fit f = Wire.fit(get(c.index, c.size > HEAD ? HEAD : 0));
        c.name = f.type == COURSE ? f.name : null;
        return f.type == COURSE;
    }

    /**
     * For good, there is no copy. The file is looked at once more right before: only a course is ever deleted. archive false: the delete
     * message, whose layout is a guess (the index, as in the flag message). True: "archived", which is how other apps free the watch from
     * activities. Returns what the watch answered; whether it worked only the next list and the watch itself can tell.
     */
    boolean remove(Course c, boolean archive) throws IOException {
        String before = c.name;
        if (c.index <= 0 || !name(c) || before != null && !before.equals(c.name)) {
            throw new IOException("#" + c.index + " is not this course, nothing deleted");
        }
        int type = archive ? FLAG : DELETE;
        send(type, archive ? Wire.body(2, c.index, 1, ARCHIVE) : Wire.body(2, c.index));
        byte[] r = reply(type);
        link.say((archive ? "archive" : "delete") + " #" + c.index + ": answer " + hex(r));
        return r.length > 0 && r[0] == 0;
    }

    /** limit 0 = the whole file. */
    private byte[] get(int index, int limit) throws IOException {
        send(GET, Wire.body(2, index, 4, 0, 1, 1, 2, 0, 4, limit, 1, 0));
        byte[] r = reply(GET);
        if (r.length < 6 || r[0] != 0 || r[1] != 0) {
            throw new IOException("file " + index + " refused: " + hex(r));
        }
        long size = Wire.u32(r, 2);
        if (size > MAX) {
            throw new IOException("file " + index + " is too big: " + size);
        }
        if (limit > 0 && size > limit) {
            size = limit;
        }
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        int sum = 0, bad = 0;
        while (o.size() < size) {
            byte[] d = next(DATA);
            boolean right = d.length > 7 && Wire.u32(d, 3) == o.size();
            int now = right ? Wire.crc(d, 7, d.length, sum) : 0;
            if (!right || now != Wire.u16(d, 1)) {
                if (++bad > 5) {
                    throw new IOException("file " + index + " arrives broken");
                }
                answer(DATA, 0, Wire.body(1, 1, 4, o.size()));      // once more from here
                continue;
            }
            sum = now;
            o.write(d, 7, d.length - 7);
            boolean more = limit > 0 && o.size() > size;            // it does not keep to the limit: stop it
            answer(DATA, 0, Wire.body(1, more ? 2 : 0, 4, o.size()));
        }
        return o.toByteArray();
    }

    private void ask(int type, byte[] body) throws IOException {
        send(type, body);
        byte[] r = reply(type);
        if (r.length > 0 && r[0] != 0) {
            link.say("message " + type + " answered with " + r[0]);     // older watches do not know all of them
        }
    }

    /** The answer to a message of ours, without the type it is for. */
    private byte[] reply(int type) throws IOException {
        while (true) {
            byte[] r = next(REPLY);
            if (r.length >= 2 && Wire.u16(r, 0) == type) {
                return Arrays.copyOfRange(r, 2, r.length);
            }
        }
    }

    private byte[] next(int type) throws IOException {
        long end = System.nanoTime() + WAIT * 1000000;
        while (true) {
            while (!waiting.isEmpty()) {
                byte[] m = waiting.removeFirst();
                if (Wire.u16(m, 0) == type) {
                    return Arrays.copyOfRange(m, 2, m.length);
                }
            }
            pump(end, "message " + type);
        }
    }

    private void pump(long end, String what) throws IOException {
        long ms = (end - System.nanoTime()) / 1000000;
        if (ms <= 0) {
            throw new IOException("the watch did not send " + what);
        }
        byte[] b = link.read(ms);
        if (b != null) {
            for (byte[] m : in.add(b, 0)) {
                got(m);
            }
        }
    }

    private void got(byte[] m) throws IOException {
        int type = Wire.u16(m, 0);
        byte[] b = Arrays.copyOfRange(m, 2, m.length);
        if (type == REPLY || type == DATA) {
            waiting.add(m);
        } else if (type == INFO && b.length >= 10) {
            link.say("product " + Wire.u16(b, 2) + ", software " + Wire.u16(b, 8));     // not the serial number
            int version = Wire.u16(b, 0);
            answer(INFO, 0, Wire.join(Wire.body(2, 150, 2, 0xffff, 4, -1, 2, 1, 2, 0xffff), text("CourseTest"), text("Unfucked"), text("Phone"),
                    Wire.body(1, version / 100 == 1 ? 1 : 0)));
            info = true;
        } else if (type == CONFIG) {
            answer(CONFIG, 0, new byte[0]);
            byte[] can = new byte[16];
            can[0] = 15;
            can[1] = 0x29;                      // files, sync, sync started by the phone: nothing the watch would then ask of us
            send(CONFIG, can);
            config = true;
        } else if (type == AUTH) {
            answer(AUTH, 0, Wire.join(new byte[1], b));
        } else {
            answer(type, type == 5009 || type == 5023 || type == 5037 ? 0 : 2, new byte[0]);     // 2 = I cannot do that
        }
    }

    private void answer(int type, int status, byte[] more) throws IOException {
        send(REPLY, Wire.join(Wire.body(2, type, 1, status), more));
    }

    private void send(int type, byte[] body) throws IOException {
        byte[] f = Wire.frame(type, body);
        for (int i = 0; i < f.length; i += 19) {
            link.write(Arrays.copyOfRange(f, i, Math.min(f.length, i + 19)));
        }
    }

    private static byte[] text(String s) {
        byte[] b = new byte[s.length() + 1];
        b[0] = (byte) s.length();
        for (int i = 0; i < s.length(); i++) {
            b[i + 1] = (byte) s.charAt(i);
        }
        return b;
    }

    static String hex(byte[] b) {
        StringBuilder s = new StringBuilder();
        for (int i = 0; i < Math.min(b.length, 16); i++) {
            s.append(String.format("%02x ", b[i]));
        }
        return s.toString().trim();
    }
}
