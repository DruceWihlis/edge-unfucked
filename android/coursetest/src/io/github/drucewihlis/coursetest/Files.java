package io.github.drucewihlis.coursetest;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.LinkedList;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

/**
 * Lists the courses of the watch, deletes some, sends one. Blocking, for a worker thread. Own code, from public notes on the protocol.
 * List and delete are the talk the Garmin Explore app has with the watch (protobuf, field 22). The direct ways to delete a file (message 5006,
 * file rights, the file service) are all refused by the Epix, see README.md.
 */
final class Files {
    /** The way to the watch: pieces of at most 19 bytes out, any size in. */
    interface Link {
        void write(byte[] piece) throws IOException;
        /** null = nothing came in this time. */
        byte[] read(long ms) throws IOException;
        void say(String what);
        void progress(String what);
    }

    static final class Course {
        byte[] id;
        String name;
        private byte[] asListed;     // how the watch describes it: id, type, times of change

        boolean same(Course c) {
            return Arrays.equals(id, c.id);
        }
    }

    /** The watch answered no, or not at all: another way may still work. */
    static final class Refused extends IOException {
        Refused(String what) {
            super(what);
        }
    }

    private static final int REPLY = 5000, PUT = 5003, DATA = 5004, CREATE = 5005, INFO = 5024, EVENT = 5030, TYPES = 5031, REQUEST = 5043,
            RESPONSE = 5044, CONFIG = 5050, AUTH = 5101;
    private static final int FIT = 128, COURSE = 6, LINE_COURSE = 9, MAX = 8 << 20;
    private static final long WAIT = 15000;
    private static final byte[] ME = "Unfucked courses".getBytes(StandardCharsets.US_ASCII);     // 16 bytes, our name in this service

    /**
     * "What has changed on your side?" is answered with bits. 40 made the watch ask for our collections (test 6), it uses 73 itself, so one of
     * these must be the courses.
     */
    private static final int[] BITS = {0x02, 0x01, 0x10, 0x20};
    private static final int FORMS = 5, AT_ONCE = 4;
    private static int way = -1;     // what has worked: bit * 10 + form
    private static long lastChange;

    private final Link link;
    private final Wire.Unframer in = new Wire.Unframer();
    private final LinkedList<byte[]> waiting = new LinkedList<byte[]>();
    private boolean info, config, exploring, asked;     // asked: the watch has read our list
    private int maxPacket = 375, requests, places;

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

    /** The courses, with names if wanted (the watch cuts them at about 30 letters). Changes nothing. */
    List<Course> courses(boolean names) throws IOException {
        List<Course> out = new ArrayList<Course>();
        places = 0;
        talk(out, names, null, 0, 0);
        link.say(out.size() + " courses, " + places + " saved places");
        return out;
    }

    /**
     * Deletes for good. Tries until the first ones are gone, the rest goes the way that worked. Returns what is left on the watch, read again.
     * Stops if anything else is missing afterwards.
     */
    List<Course> remove(List<Course> victims) throws IOException {
        List<Course> left = courses(false);
        int placesBefore = places;
        Map<String, Integer> filesBefore = files();
        List<Course> todo = new ArrayList<Course>();
        for (Course v : victims) {
            for (Course c : left) {
                if (c.same(v)) {
                    c.name = v.name;
                    todo.add(c);
                }
            }
        }
        for (int from = 0; from < todo.size(); from += AT_ONCE) {
            List<Course> some = todo.subList(from, Math.min(todo.size(), from + AT_ONCE));
            link.progress("Deleting " + (from + some.size()) + " of " + todo.size());
            if (way >= 0) {
                talk(null, false, some, BITS[way / 10], way % 10);
            } else {
                left = search(some, placesBefore, filesBefore);
                if (way < 0) {
                    return left;
                }
            }
        }
        pause(2000);
        left = courses(false);
        check(placesBefore, filesBefore);
        return left;
    }

    private List<Course> search(List<Course> some, int placesBefore, Map<String, Integer> filesBefore) throws IOException {
        List<Course> left = null;
        for (int b = 0; b < BITS.length; b++) {
            for (int form = 0; form < FORMS; form++) {
                link.progress("Looking for the right words, " + (b * FORMS + form + 1) + " of up to " + BITS.length * FORMS);
                link.say("try bit " + Integer.toHexString(BITS[b]) + ", form " + form);
                asked = false;
                try {
                    talk(null, false, some, BITS[b], form);
                } catch (Refused e) {
                    link.say(e.getMessage());
                }
                if (!asked) {
                    break;                           // not the bit for the courses
                }
                pause(2000);
                left = courses(false);
                boolean there = false;
                for (Course c : left) {
                    for (Course v : some) {
                        there |= c.same(v);
                    }
                }
                check(placesBefore, filesBefore);
                link.say(there ? "still there" : "GONE");
                if (!there) {
                    way = b * 10 + form;
                    return left;
                }
            }
        }
        return left != null ? left : courses(false);
    }

    /** Nothing but courses may be missing. */
    private void check(int placesBefore, Map<String, Integer> filesBefore) throws IOException {
        if (places < placesBefore) {
            throw new IOException("STOP: " + (placesBefore - places) + " saved places are missing now");
        }
        Map<String, Integer> now = files();
        for (Map.Entry<String, Integer> k : filesBefore.entrySet()) {
            Integer n = now.get(k.getKey());
            if (!k.getKey().equals("FIT_TYPE_" + COURSE) && !k.getKey().equals("FIT_TYPE_32") && (n == null || n < k.getValue())) {
                throw new IOException("STOP: other files are missing now, " + k.getKey() + ": " + k.getValue() + " to " + n);
            }
        }
    }

    /** How many files of which type, from the file service. */
    private Map<String, Integer> files() throws IOException {
        Map<String, Integer> kinds = new TreeMap<String, Integer>();
        Long session = null;
        for (int page = 0; page < 200; page++) {
            Proto p = service(9, session == null ? new byte[0] : Proto.whole(1, session), 10);
            Map<Long, String> names = new HashMap<Long, String>();     // only the first of a type on a page has the name
            for (Proto item : p.all(4)) {
                Proto type = item.one(2);
                long key = type.number(3, -1);
                if (type.text(2) != null) {
                    names.put(key, type.text(2));
                }
                String name = names.get(key) + "";
                Integer n = kinds.get(name);
                kinds.put(name, n == null ? 1 : n + 1);
            }
            if (!p.has(2)) {
                break;
            }
            session = p.number(2, 0);
        }
        link.say("course files: " + kinds.get("FIT_TYPE_" + COURSE));
        return kinds;
    }

    /**
     * One sync. The watch asks, we answer. victims null: a full one, only to look, we take in what the watch shows and have nothing ourselves.
     * Else a sync of changes only: we say that courses have changed, and when the watch reads our list these are in it as deleted. Never in a
     * full sync, there an empty list of places could mean "delete all".
     */
    private void talk(List<Course> found, boolean names, List<Course> victims, int bit, int form) throws IOException {
        exploring = true;
        waiting.clear();
        LinkedList<Course> ask = new LinkedList<Course>();
        Map<Integer, byte[]> parts = new HashMap<Integer, byte[]>();
        try {
            byte[] m = Proto.bytes(22, Proto.bytes(1, Wire.join(Proto.whole(1, victims == null ? 1 : 2), Proto.whole(2, 2), Proto.bytes(3, ME),
                    Proto.whole(4, 8))));     // 8 = we know courses
            send(REQUEST, Wire.join(Wire.body(2, ++requests, 4, 0, 4, m.length, 4, m.length), m));
            while (true) {
                byte[] r = next(REQUEST, RESPONSE);
                if (r.length < 16) {
                    continue;
                }
                int type = Wire.u16(r, 0), id = Wire.u16(r, 2);
                long from = Wire.u32(r, 4), total = Wire.u32(r, 8);
                byte[] have = from == 0 || parts.get(id) == null ? new byte[0] : parts.get(id);
                answer(type, 0, Wire.body(2, id, 4, from, 1, 0, 1, 0));
                if (have.length != from || total > MAX) {
                    continue;
                }
                have = Wire.join(have, Arrays.copyOfRange(r, 16, r.length));
                parts.put(id, have);
                if (have.length < total) {
                    continue;
                }
                parts.remove(id);
                Proto p = new Proto(have).one(22);
                int what = p.first();
                Proto q = p.one(what);
                if (what == 0) {
                    continue;
                } else if (what == 2) {
                    if (q.number(1, 0) != 1) {
                        throw new Refused("the watch does not want to sync: " + hex(q.all()));
                    }
                    continue;
                } else if (what == 3) {
                    if (q.number(1, 0) != 1) {
                        link.say("sync ended with " + hex(q.all()));
                    }
                    return;
                } else if (type == RESPONSE) {
                    continue;
                }
                byte[] answer = Proto.whole(1, 0);
                if (what == 1) {                         // the watch starts one itself
                    answer = Wire.join(Proto.whole(1, 1), Proto.whole(3, 2), Proto.bytes(4, ME));
                } else if (what == 14 && victims == null) {
                    places += q.one(1).all(1).size();
                } else if (what == 24) {
                    for (Proto l : q.one(1).all(1)) {
                        if (found != null && l.number(2, -1) == LINE_COURSE && l.number(3, 0) == 0) {
                            Course c = new Course();
                            c.id = l.raw(1);
                            c.asListed = l.all();
                            found.add(c);
                            if (names) {
                                ask.add(c);
                            }
                        }
                    }
                    answer = ask.isEmpty() ? answer : Wire.join(answer, Proto.bytes(2, summary(ask.peek())));
                } else if (what == 28) {
                    Course c = ask.poll();
                    if (c != null && Arrays.equals(c.id, q.one(2).raw(1))) {
                        c.name = q.one(2).one(4).has(2) ? q.one(2).one(4).text(2) : "no name";
                        link.progress("Reading the names, " + (found.size() - ask.size()) + " of " + found.size());
                    }
                    answer = ask.isEmpty() ? new byte[0] : Proto.bytes(1, summary(ask.peek()));
                } else if (what == 18) {
                    answer = new byte[0];
                    if (victims != null) {
                        lastChange = Math.max(lastChange + 1, System.currentTimeMillis() / 1000 - 631065600L);     // the watch remembers it
                        answer = Wire.join(Proto.whole(1, lastChange), Proto.whole(2, 1), Proto.whole(3, bit));
                    }
                } else if (what == 26 && victims != null) {
                    asked = true;
                    byte[] list = new byte[0];
                    for (Course c : victims) {
                        link.say("on the watch: " + hex(c.asListed));
                        list = Wire.join(list, gone(c, form));
                    }
                    answer = form == 4 ? Wire.join(Proto.bytes(1, list), Proto.whole(2, 0)) : Wire.join(answer, Proto.bytes(form == 3 ? 3 : 2, list));
                    link.say("asked " + hex(q.all()) + ", we answer " + hex(answer));
                } else if (victims != null) {
                    boolean ours = false;
                    for (Course c : victims) {
                        ours |= Arrays.equals(c.id, q.one(1).raw(1));
                    }
                    if (what != 30 || ours) {            // 30: lines it wants from every app each time, not courses
                        link.say("asked " + what + ": " + hex(q.all()));
                    }
                }
                m = Proto.bytes(22, Proto.bytes(what + 1, answer));
                send(RESPONSE, Wire.join(Wire.body(2, id, 4, 0, 4, m.length, 4, m.length), m));
            }
        } finally {
            exploring = false;
        }
    }

    /** One course with the mark "deleted". Which form the watch wants is not public. */
    private static byte[] gone(Course c, int form) {
        byte[] line = Wire.join(Proto.bytes(1, c.id), Proto.whole(2, LINE_COURSE), Proto.whole(3, 1));
        Proto listed = new Proto(c.asListed);
        for (int part = 4; part <= 8; part++) {          // the times of change: the same ones as the watch has, all, or none
            if (form == 1 || form != 2 && listed.has(part)) {
                line = Wire.join(line, Proto.bytes(part, Proto.whole(1, lastChange)));
            }
        }
        return Proto.bytes(1, line);
    }

    /** Asks for the part of a line that has the name. */
    private static byte[] summary(Course c) {
        return Wire.join(Proto.bytes(1, c.id), Proto.whole(2, 1), Proto.whole(3, 0));
    }

    private static void pause(long ms) throws IOException {
        try {
            Thread.sleep(ms);
        } catch (InterruptedException e) {
            throw new IOException("stopped");
        }
    }

    /** A request to the newer service and its answer. */
    private Proto service(int field, byte[] body, int answer) throws IOException {
        byte[] m = Proto.bytes(43, Proto.bytes(field, body));
        int id = ++requests;
        waiting.clear();
        send(REQUEST, Wire.join(Wire.body(2, id, 4, 0, 4, m.length, 4, m.length), m));
        ByteArrayOutputStream all = new ByteArrayOutputStream();
        while (true) {
            byte[] r = next(RESPONSE, REPLY);
            if (Wire.u16(r, 0) == REPLY) {
                if (r.length >= 5 && Wire.u16(r, 2) == REQUEST && (r[4] != 0 || r.length >= 13 && (r[11] != 0 || r[12] != 0))) {
                    throw new Refused("message refused: " + hex(Arrays.copyOfRange(r, 4, r.length)));
                }
                continue;
            }
            if (r.length < 16 || Wire.u16(r, 2) != id) {
                continue;
            }
            long from = Wire.u32(r, 4), total = Wire.u32(r, 8);
            if (total > MAX) {
                throw new Refused("answer too big");
            }
            if (from == all.size()) {
                all.write(r, 16, r.length - 16);
            }
            answer(RESPONSE, 0, Wire.body(2, id, 4, from, 1, 0, 1, 0));
            if (all.size() >= total) {
                Proto p = new Proto(all.toByteArray()).one(43);
                if (!p.has(answer)) {
                    throw new Refused("another answer than asked for");
                }
                return p.one(answer);
            }
        }
    }

    /** A new course on the watch. Returns its number there. */
    int upload(byte[] fit) throws IOException {
        if (Wire.fit(fit).type != COURSE) {
            throw new IOException("not a course");
        }
        waiting.clear();
        send(CREATE, Wire.body(4, fit.length, 1, FIT, 1, COURSE, 2, 0, 1, 0, 1, 0, 2, 0xffff, 2, 0, 8, System.nanoTime()));
        byte[] r = reply(CREATE);
        if (r.length < 4 || r[0] != 0 || r[1] != 0 || Wire.u16(r, 2) == 0) {
            throw new Refused("new file refused: " + hex(r));
        }
        int index = Wire.u16(r, 2);
        send(PUT, Wire.body(2, index, 4, fit.length, 4, 0, 2, 0));
        r = reply(PUT);
        if (r.length < 6 || r[0] != 0 || r[1] != 0 || Wire.u32(r, 2) != 0) {
            throw new Refused("upload refused: " + hex(r));
        }
        int sum = 0;
        for (int at = 0; at < fit.length; ) {
            int to = Math.min(fit.length, at + Math.min(maxPacket, 375) - 13);
            sum = Wire.crc(fit, at, to, sum);
            send(DATA, Wire.join(Wire.body(1, 0, 2, sum, 4, at), Arrays.copyOfRange(fit, at, to)));
            r = reply(DATA);
            if (r.length < 6 || r[0] != 0 || r[1] != 0 || Wire.u32(r, 2) != to) {
                throw new Refused("upload stopped at " + at + ": " + hex(r));
            }
            at = to;
        }
        send(EVENT, new byte[2]);     // done: the watch may take it in now
        link.say("sent, number " + index);
        return index;
    }

    private byte[] ask(int type, byte[] body) throws IOException {
        send(type, body);
        byte[] r = reply(type);
        if (r.length > 0 && r[0] != 0) {
            link.say("message " + type + " answered with " + r[0]);     // older watches do not know all of them
        }
        return r;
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
        byte[] m = next(type, type);
        return Arrays.copyOfRange(m, 2, m.length);
    }

    /** With its type in front. */
    private byte[] next(int type, int or) throws IOException {
        long end = System.nanoTime() + WAIT * 1000000;
        while (true) {
            while (!waiting.isEmpty()) {
                byte[] m = waiting.removeFirst();
                if (Wire.u16(m, 0) == type || Wire.u16(m, 0) == or) {
                    return m;
                }
            }
            pump(end, "message " + type);
        }
    }

    private void pump(long end, String what) throws IOException {
        long ms = (end - System.nanoTime()) / 1000000;
        if (ms <= 0) {
            throw new Refused("the watch did not send " + what);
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
        if (type == REPLY || type == DATA || type == RESPONSE) {
            waiting.add(m);
        } else if (type == INFO && b.length >= 10) {
            link.say("product " + Wire.u16(b, 2) + ", software " + Wire.u16(b, 8));     // not the serial number
            int version = Wire.u16(b, 0);
            maxPacket = b.length >= 12 && Wire.u16(b, 10) > 50 ? Wire.u16(b, 10) : maxPacket;
            answer(INFO, 0, Wire.join(Wire.body(2, 150, 2, 0xffff, 4, -1, 2, 1, 2, 0xffff), text("CourseTest"), text("Unfucked"), text("Phone"),
                    Wire.body(1, version / 100 == 1 ? 1 : 0)));
            info = true;
        } else if (type == CONFIG) {
            answer(CONFIG, 0, new byte[0]);
            byte[] can = new byte[18];
            can[0] = 17;
            for (int bit : new int[] {0, 3, 5, 17, 76, 90}) {     // files, sync, sync started by the phone, courses, this link, the newer service
                can[1 + bit / 8] |= 1 << bit % 8;
            }
            send(CONFIG, can);
            config = true;
        } else if (type == AUTH) {
            answer(AUTH, 0, Wire.join(new byte[1], b));
        } else if (type == REQUEST && exploring) {
            waiting.add(m);
        } else if (type == REQUEST && b.length >= 6) {
            answer(REQUEST, 0, Wire.join(Arrays.copyOf(b, 6), Wire.body(1, 1, 1, 100)));     // the watch wants something from the phone: not from us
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
        for (int i = 0; i < Math.min(b.length, 80); i++) {
            s.append(String.format("%02x ", b[i]));
        }
        return s.toString().trim();
    }
}
