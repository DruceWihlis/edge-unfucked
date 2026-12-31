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
 * Lists the courses of the watch, removes one, sends one. Blocking, for a worker thread. Own code, from public notes on the protocol.
 * What changes something on the watch is only in remove() and upload(). Three ways to find courses: the old directory, the newer file
 * service (protobuf, field 43 "FileAccess", has a documented delete), and trying the numbers of the old way one by one.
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
        int index, number, flags;
        long size, time;
        long high, low;     // the id in the newer service
        boolean newer;
        String name;

        boolean same(Course c) {
            return newer || c.newer ? newer == c.newer && high == c.high && low == c.low : index == c.index && number == c.number && size == c.size && time == c.time;
        }
    }

    /** The watch answered no, or not at all: another way may still work. */
    static final class Refused extends IOException {
        Refused(String what) {
            super(what);
        }
    }

    private static final int REPLY = 5000, GET = 5002, PUT = 5003, DATA = 5004, CREATE = 5005, DELETE = 5006, FILTER = 5007, FLAG = 5008, INFO = 5024, EVENT = 5030,
            TYPES = 5031, REQUEST = 5043, RESPONSE = 5044, CONFIG = 5050, AUTH = 5101;
    private static final int FIT = 128, COURSE = 6, ARCHIVE = 0x10, HEAD = 512, MAX = 8 << 20;
    private static final long WAIT = 15000;

    private final Link link;
    private final Wire.Unframer in = new Wire.Unframer();
    private final LinkedList<byte[]> waiting = new LinkedList<byte[]>();
    private boolean info, config, scanned, listed;     // listed: the quick ways have found some, then empty means empty
    private int maxPacket = 375, requests, highest, sent, way = -1;
    static final int SUMMARIES = 4, DIGESTS = 4;
    private boolean asked;     // the watch has read our list
    private int places;
    private final Map<String, String> lines = new HashMap<String, String>();     // courses of the Explore service: id, name
    private final Map<String, byte[]> uuids = new HashMap<String, byte[]>();
    private long lastSize;
    private boolean exploring;
    private Map<String, Integer> kindsNow = new TreeMap<String, Integer>();
    private final List<Long> highs = new ArrayList<Long>();                      // of the courses in the newest list
    private static List<Course> byNumber;     // kept while the app runs: the search takes a minute
    private static final List<Long> seen = new ArrayList<Long>();                // the courses there were then

    Files(Link link) {
        this.link = link;
    }

    /** The watch speaks first: it tells what it is and what it can. We answer with as little as possible. */
    void hello() throws IOException {
        long end = System.nanoTime() + WAIT * 1000000;
        while (!info || !config) {
            pump(end, "the greeting");
        }
        byte[] t = ask(TYPES, new byte[0]);
        StringBuilder s = new StringBuilder();
        for (int i = 2; i + 3 <= t.length; i += 3 + (t[i + 2] & 0xff)) {
            s.append(' ').append(t[i] & 0xff).append('/').append(t[i + 1] & 0xff);
        }
        link.say("the watch takes types" + s);
        send(EVENT, Wire.body(1, 8, 1, 0));     // ready for files
    }

    static void forget() {
        byNumber = null;
        seen.clear();
    }

    /** From the newer service, else the directory. Trying numbers is slow: only where both found nothing. */
    List<Course> courses() throws IOException {
        List<Course> out = new ArrayList<Course>();
        if (!scanned) {
            try {
                out = directory();
            } catch (Refused e) {
                link.say("directory: " + e.getMessage());
            }
            try {
                List<Course> more = newer();
                out = more.isEmpty() ? out : more;     // not both: the same course could be in each
            } catch (Refused e) {
                link.say("newer service: " + e.getMessage());
            }
        }
        listed |= !scanned && !out.isEmpty();
        if (out.isEmpty() && !listed) {
            scanned = true;
            out = scan();
        }
        return out;
    }

    private List<Course> newer() throws IOException {
        List<Course> out = new ArrayList<Course>();
        Map<String, Integer> kinds = new TreeMap<String, Integer>();
        Long session = null;
        for (int page = 0; page < 200; page++) {
            Proto p = service(9, session == null ? new byte[0] : Proto.whole(1, session), 10);
            if (p.number(1, 0) != 0) {
                throw new Refused("list refused, " + p.number(1, 0) + ", error " + p.number(5, 0));
            }
            Map<Long, String> names = new HashMap<Long, String>();     // only the first of a type on a page has the name
            for (Proto item : p.all(4)) {
                Proto type = item.one(2), id = item.one(1);
                long key = type.number(3, -1);
                String name = type.text(2);
                if (name != null) {
                    names.put(key, name);
                }
                name = names.get(key);
                Integer n = kinds.get(name + "");
                kinds.put(name + "", n == null ? 1 : n + 1);
                if (("FIT_TYPE_" + COURSE).equals(name) && id.has(1) && id.has(2)) {
                    Course c = new Course();
                    c.newer = true;
                    c.high = id.number(1, 0);
                    c.low = id.number(2, 0);
                    c.size = item.number(3, 0);
                    c.time = item.number(7, 0) != 0 ? item.number(7, 0) : c.high >>> 32;     // the id starts with the time it was made
                    out.add(c);
                }
            }
            if (!p.has(2)) {
                break;
            }
            session = p.number(2, 0);
        }
        kindsNow = kinds;
        highs.clear();
        for (Course c : out) {
            highs.add(c.high);
        }
        link.say("newer service: " + kinds);
        return out;
    }

    /** Some watches keep files that they do not list. Reads the first bytes of each number. */
    private List<Course> scan() throws IOException {
        List<Course> out = new ArrayList<Course>();
        Map<Integer, Integer> kinds = new TreeMap<Integer, Integer>();
        int last = Math.min(1000, Math.max(400, highest + 50));
        for (int k = sent > last ? 0 : 1; k <= last; k++) {
            int i = k == 0 ? sent : k;
            if (i % 10 == 0) {
                link.progress("Looking for courses, " + i + " of " + last);
            }
            try {
                Wire.Fit f = Wire.fit(get(i, 128));
                Integer n = kinds.get(f.type);
                kinds.put(f.type, n == null ? 1 : n + 1);
                if (f.type == COURSE) {
                    Course c = new Course();
                    c.index = i;
                    c.size = lastSize;
                    c.time = f.made;
                    out.add(c);
                }
            } catch (Refused e) {
                if (!e.getMessage().startsWith("file ")) {
                    throw e;                     // silence: it would be the same for all the others
                }
            }
        }
        link.say("numbers 1 to " + last + " by type: " + kinds);
        return out;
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

    private List<Course> directory() throws IOException {
        ask(FILTER, new byte[1]);               // 0 = all files
        ask(TYPES, new byte[0]);
        byte[] dir = get(0, 0);
        List<Course> out = new ArrayList<Course>();
        Map<String, Integer> kinds = new TreeMap<String, Integer>();
        for (int i = 0; i + 16 <= dir.length; i += 16) {
            highest = dir[i + 2] == (byte) FIT ? Math.max(highest, Wire.u16(dir, i)) : highest;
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
        link.say("directory by type: " + kinds);
        return out;
    }

    /** Reads only the start of the file, whole ones would take minutes. False = this is not a course. */
    boolean name(Course c) throws IOException {
        if (c.newer) {
            return number(c);
        }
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
        if (c.newer) {
            return removeNewer(c);
        }
        String before = c.name;
        if (c.index <= 0 || !name(c) || before != null && !before.equals(c.name)) {
            throw new IOException("#" + c.index + " is not this course, nothing deleted");
        }
        return erase(c.index, archive);
    }

    /**
     * The newer service lists a course, the old way deletes by number, and nothing says which number belongs to which. So all numbers are
     * looked through once. Same size = the same course; two of a size are told apart by the time they were made, or not at all.
     */
    private boolean number(Course c) throws IOException {
        c.index = 0;
        c.name = null;
        for (boolean again = byNumber == null || !seen.contains(c.high); ; again = true) {
            if (again) {                     // also for a course that has come since the last time
                byNumber = scan();
                seen.clear();
                seen.addAll(highs);
                seen.add(c.high);
            }
            int n = 0;
            Course size = null, both = null;
            for (Course x : byNumber) {
                if (x.size == c.size) {
                    n++;
                    size = x;
                    both = x.time == c.high >>> 32 ? x : both;
                }
            }
            Course found = both != null ? both : n == 1 ? size : null;
            if (found != null && take(c, found.index)) {
                return true;
            }
            if (again || found == null) {
                return false;
            }
        }
    }

    private boolean take(Course c, int index) throws IOException {
        if (index <= 0) {
            return false;
        }
        try {
            Wire.Fit f = Wire.fit(get(index, 512));
            if (f.type != COURSE || lastSize != c.size) {
                link.say("#" + index + " has changed: type " + f.type + ", " + lastSize + " bytes, looked for " + c.size);
                return false;
            }
            c.index = index;
            c.name = f.name;
            return true;
        } catch (Refused e) {
            link.say(e.getMessage());
            return false;
        }
    }

    /**
     * The direct ways are refused by the Epix, also for a course we have sent (test 5), so only the Explore sync is left. There the watch asks
     * "what has changed on your side?" (18). With an empty answer it never reads our list, so the mark "deleted" was never seen. What a good
     * answer looks like is not public: some are tried until it reads the list, then some ways to write the list until the course is gone.
     */
    private boolean removeNewer(Course c) throws IOException {
        String before = c.name;
        if (number(c) && before != null && !before.equals(c.name)) {
            throw new IOException("#" + c.index + " is not this course, nothing deleted");
        }
        byte[] line;
        try {
            line = line(c);
        } catch (Refused e) {
            link.say(e.getMessage());
            return false;
        }
        for (int s = way >= 0 ? way / 10 : 0; s < SUMMARIES; s++) {
            for (int d = way >= 0 ? way % 10 : 0; d < DIGESTS; d++) {
                link.progress("Deleting " + label(c) + ", try " + (s * DIGESTS + d + 1) + " of up to " + SUMMARIES * DIGESTS);
                link.say("try " + s + d);
                asked = false;
                Map<String, Integer> others = new TreeMap<String, Integer>(kindsNow);
                try {
                    explore(line, s, d);
                } catch (Refused e) {
                    link.say(e.getMessage());
                }
                if (!asked) {
                    link.say("it did not read our list");
                    break;                       // another list does not help, another answer to 18 may
                }
                pause(3000);
                boolean there = false;
                for (Course x : newer()) {
                    there |= x.same(c);
                }
                for (Map.Entry<String, Integer> k : others.entrySet()) {
                    Integer n = kindsNow.get(k.getKey());
                    if (!k.getKey().equals("FIT_TYPE_" + COURSE) && !k.getKey().equals("FIT_TYPE_32") && (n == null || n < k.getValue())) {
                        throw new IOException("STOP: something else is missing now, " + k.getKey() + " " + k.getValue() + " to " + n);
                    }
                }
                link.say(there ? "still in the list" : "gone from the list");
                if (!there) {
                    if (way < 0) {
                        int places = this.places;
                        explore(null, 0, 0);     // the saved places go through the same sync: none may be missing
                        if (this.places < places) {
                            throw new IOException("STOP: the course is gone, but also " + (places - this.places) + " saved places");
                        }
                    }
                    way = s * 10 + d;
                    return true;
                }
                if (way >= 0) {
                    return false;
                }
            }
            if (way >= 0) {
                return false;
            }
        }
        return false;
    }

    /**
     * What the Garmin Explore app does with the watch, only to look: the watch shows its lines (tracks, routes, courses), we ask the courses
     * for their names and say to everything else "thank you" and "I have nothing". With a victim: a sync of changes only, we say that there is one, and
     * name this course as deleted when the watch reads our list. Never in a full sync: there an empty list of places could mean "delete all".
     */
    void explore(byte[] victim, int summary, int digest) throws IOException {
        exploring = true;
        byte[] me = "Unfucked courses".getBytes(StandardCharsets.US_ASCII);     // 16 bytes, our name in this service
        LinkedList<byte[]> ask = new LinkedList<byte[]>();
        Map<Long, Integer> types = new TreeMap<Long, Integer>();
        Map<Integer, byte[]> parts = new HashMap<Integer, byte[]>();
        boolean second = false;
        try {
            places = victim == null ? 0 : places;
            start(me, true, victim != null);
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
                Proto all = new Proto(have);
                if (!all.has(22)) {
                    continue;
                }
                Proto p = all.one(22);
                int what = p.first();
                Proto q = p.one(what);
                if (what == 2) {
                    link.say("sync answer " + q.number(1, 0) + ", version " + q.number(3, -1) + ", can " + q.number(5, -1) + ", " + q.number(7, -1));
                    if (q.number(1, 0) != 1) {
                        if (second) {
                            return;
                        }
                        second = true;
                        start(me, false, victim != null);
                    }
                    continue;
                } else if (what == 3) {
                    link.say("sync ended: " + q.number(1, 0) + ", lines by type " + types);
                    return;
                }
                if (type == RESPONSE) {
                    link.say("answer " + what + ": " + hex(q.all()));
                    continue;
                }
                byte[] answer = what == 18 ? new byte[0] : Proto.whole(1, 0);
                if (what == 14 && victim == null) {
                    places += q.one(1).all(1).size();
                } else if (what == 18 && victim != null) {
                    long now = System.currentTimeMillis() / 1000 - 631065600L;     // a number that only grows
                    answer = Proto.whole(1, now);
                    if (summary == 1) {
                        answer = Wire.join(answer, Proto.whole(2, 1));
                    } else if (summary == 2) {
                        answer = Wire.join(answer, Proto.whole(2, 1), Proto.whole(3, now));
                    } else if (summary == 3) {
                        answer = Wire.join(answer, Proto.whole(2, 0));
                    }
                    link.say("asked 18: " + hex(q.all()) + ", we answer " + hex(answer));
                } else if (what == 1) {
                    answer = Wire.join(Proto.whole(1, 1), Proto.whole(3, 2), Proto.bytes(4, me));
                } else if (what == 24) {
                    for (Proto l : q.one(1).all(1)) {
                        long kind = l.number(2, -1);
                        Integer n = types.get(kind);
                        types.put(kind, n == null ? 1 : n + 1);
                        if (kind == 9 && victim == null) {
                            link.say("course " + hex(l.raw(1)) + (l.number(3, 0) != 0 ? ", deleted" : ""));
                            if (l.number(3, 0) == 0 && victim == null) {
                                lines.put(hex(l.raw(1)), null);
                                uuids.put(hex(l.raw(1)), l.raw(1));
                                ask.add(l.raw(1));
                            }
                        }
                    }
                    answer = ask.isEmpty() ? answer : Wire.join(answer, Proto.bytes(2, summary(ask.removeFirst())));
                } else if (what == 28) {
                    Proto l = q.one(2);
                    link.say("line " + hex(l.raw(1)) + ": " + l.one(4).text(2));
                    lines.put(hex(l.raw(1)), l.one(4).text(2));
                    answer = ask.isEmpty() ? new byte[0] : Proto.bytes(1, summary(ask.removeFirst()));
                } else if (what == 26 && victim != null) {
                    asked = true;
                    answer = digest == 3 ? Wire.join(Proto.bytes(1, gone(victim, true)), Proto.whole(2, 0))
                            : Wire.join(answer, Proto.bytes(digest == 2 ? 3 : 2, gone(victim, digest != 1)));
                    link.say("asked for our list, we answer " + hex(answer));
                } else {
                    link.say("asked " + what + ": " + hex(q.all()));
                }
                byte[] m = Proto.bytes(22, Proto.bytes(what + 1, answer));
                send(RESPONSE, Wire.join(Wire.body(2, id, 4, 0, 4, m.length, 4, m.length), m));
            }
        } finally {
            link.say("lines by type " + types + ", saved places " + places);
            exploring = false;
        }
    }

    /** The id of the course in the Explore service: the same as in the file list, or the one line with this name. */
    private byte[] line(Course c) throws IOException {
        if (lines.isEmpty()) {
            explore(null, 0, 0);
        }
        byte[] id = new byte[16], turned = new byte[16];
        for (int i = 0; i < 16; i++) {
            long half = i < 8 ? c.high : c.low;
            id[i] = (byte) (half >>> 56 - 8 * (i % 8));
            turned[i] = (byte) (half >>> 8 * (i % 8));
        }
        byte[] found = uuids.containsKey(hex(id)) ? id : uuids.containsKey(hex(turned)) ? turned : null;
        for (Map.Entry<String, String> l : lines.entrySet()) {
            String n = l.getValue();
            if (uuids.containsKey(hex(id)) || uuids.containsKey(hex(turned))) {
                break;
            }
            if (c.name != null && n != null && !n.isEmpty() && (n.equals(c.name) || c.name.startsWith(n) || n.startsWith(c.name))) {
                if (found != null) {
                    throw new Refused("two courses with this name in the Explore service");
                }
                found = uuids.get(l.getKey());
            }
        }
        if (found == null) {
            throw new Refused("this course is not among the " + lines.size() + " of the Explore service");
        }
        link.say("in the Explore service: " + hex(found));
        return found;
    }

    /** One course with the mark "deleted", changed just now. */
    private byte[] gone(byte[] uuid, boolean stamps) {
        if (!stamps) {
            return Proto.bytes(1, Wire.join(Proto.bytes(1, uuid), Proto.whole(2, 9), Proto.whole(3, 1)));
        }
        byte[] now = Proto.whole(1, System.currentTimeMillis() / 1000 - 631065600L);
        return Proto.bytes(1, Wire.join(Proto.bytes(1, uuid), Proto.whole(2, 9), Proto.whole(3, 1), Proto.bytes(4, now), Proto.bytes(5, now),
                Proto.bytes(6, now), Proto.bytes(7, now), Proto.bytes(8, now)));
    }

    private static void pause(long ms) throws IOException {
        try {
            Thread.sleep(ms);
        } catch (InterruptedException e) {
            throw new IOException("stopped");
        }
    }

    private static String label(Course c) {
        return c.name != null ? c.name : c.size + " bytes";
    }

    private void start(byte[] me, boolean courses, boolean shortly) throws IOException {
        byte[] b = Wire.join(Proto.whole(1, shortly ? 2 : 1), Proto.whole(2, 2), Proto.bytes(3, me), courses ? Proto.whole(4, 8) : new byte[0]);
        byte[] m = Proto.bytes(22, Proto.bytes(1, b));
        link.say("sync, " + (courses ? "with" : "without") + " courses");
        send(REQUEST, Wire.join(Wire.body(2, ++requests, 4, 0, 4, m.length, 4, m.length), m));
    }

    private static byte[] summary(byte[] uuid) {
        return Wire.join(Proto.bytes(1, uuid), Proto.whole(2, 1), Proto.whole(3, 0));
    }

    private boolean erase(int index, boolean archive) throws IOException {
        int type = archive ? FLAG : DELETE;
        waiting.clear();
        send(type, archive ? Wire.body(2, index, 1, ARCHIVE) : Wire.body(2, index));
        byte[] r = reply(type);
        link.say((archive ? "archive" : "delete") + " #" + index + ": answer " + hex(r));
        return r.length > 0 && r[0] == 0;
    }

    /** A new course on the watch. Returns its number there. */
    int upload(byte[] fit) throws IOException {
        forget();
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
        sent = index;
        return index;
    }

    /** limit 0 = the whole file. */
    private byte[] get(int index, int limit) throws IOException {
        waiting.clear();
        send(GET, Wire.body(2, index, 4, 0, 1, 1, 2, 0, 4, limit, 1, 0));
        byte[] r = reply(GET);
        if (r.length < 6 || r[0] != 0 || r[1] != 0) {
            throw new Refused("file " + index + " refused: " + hex(r));
        }
        long size = Wire.u32(r, 2);
        if (size > MAX) {
            throw new IOException("file " + index + " is too big: " + size);
        }
        lastSize = size;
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
            link.say("the watch can " + hex(b));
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
        for (int i = 0; i < Math.min(b.length, 20); i++) {
            s.append(String.format("%02x ", b[i]));
        }
        return s.toString().trim();
    }
}
