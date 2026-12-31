package io.github.drucewihlis.coursetest;

import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

/** Bytes: checksum, framing (COBS) and the little we read from a FIT file. Own code, written from public notes. No Android classes. */
final class Wire {
    static int crc(byte[] b, int from, int to, int seed) {
        for (int i = from; i < to; i++) {
            seed ^= b[i] & 0xff;
            for (int k = 0; k < 8; k++) {
                seed = (seed & 1) != 0 ? seed >>> 1 ^ 0xa001 : seed >>> 1;
            }
        }
        return seed;
    }

    static int u16(byte[] b, int i) {
        return b[i] & 0xff | (b[i + 1] & 0xff) << 8;
    }

    static long u32(byte[] b, int i) {
        return u16(b, i) | (long) u16(b, i + 2) << 16;
    }

    /** A little-endian body: each pair is {bytes, value}. */
    static byte[] body(long... sizeValue) {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        for (int i = 0; i < sizeValue.length; i += 2) {
            for (int k = 0; k < sizeValue[i]; k++) {
                o.write((int) (sizeValue[i + 1] >>> 8 * k));
            }
        }
        return o.toByteArray();
    }

    static byte[] join(byte[]... parts) {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        for (byte[] p : parts) {
            o.write(p, 0, p.length);
        }
        return o.toByteArray();
    }

    /** length, type, body, checksum; then COBS between two zeros. */
    static byte[] frame(int type, byte[] body) {
        byte[] m = join(body(2, body.length + 6, 2, type), body);
        m = join(m, body(2, crc(m, 0, m.length, 0)));
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        o.write(0);
        int start = 0;
        for (int i = 0; i <= m.length; i++) {
            if (i - start == 254) {              // a full block: no zero follows from it
                o.write(255);
                o.write(m, start, 254);
                start = i;
            }
            if (i == m.length || m[i] == 0) {
                o.write(i - start + 1);
                o.write(m, start, i - start);
                start = i + 1;
            }
        }
        o.write(0);
        return o.toByteArray();
    }

    /** Collects pieces until a message is complete. */
    static final class Unframer {
        private final ByteArrayOutputStream part = new ByteArrayOutputStream();

        /** Messages {type u16, body}, without length and checksum. Broken ones are left out: the watch sends again or we time out. */
        List<byte[]> add(byte[] b, int from) {
            List<byte[]> out = new ArrayList<byte[]>();
            for (int i = from; i < b.length; i++) {
                if (b[i] != 0) {
                    part.write(b[i]);
                } else if (part.size() > 0) {
                    byte[] m = decode(part.toByteArray());
                    part.reset();
                    if (m != null && m.length >= 6 && u16(m, 0) == m.length && crc(m, 0, m.length - 2, 0) == u16(m, m.length - 2)) {
                        int type = u16(m, 2);
                        type = (type & 0x8000) != 0 ? 5000 + (type & 0xff) : type;
                        byte[] x = new byte[m.length - 4];
                        System.arraycopy(m, 2, x, 0, x.length);
                        x[0] = (byte) type;
                        x[1] = (byte) (type >> 8);
                        out.add(x);
                    }
                }
            }
            return out;
        }

        private static byte[] decode(byte[] b) {
            ByteArrayOutputStream o = new ByteArrayOutputStream();
            for (int i = 0; i < b.length; ) {
                int n = (b[i] & 0xff) - 1;
                if (i + 1 + n > b.length) {
                    return null;
                }
                o.write(b, i + 1, n);
                i += n + 1;
                if (n < 254 && i < b.length) {
                    o.write(0);
                }
            }
            return o.toByteArray();
        }
    }

    /** What the start of a FIT file tells: its type (6 = course) and the name of the course. */
    static final class Fit {
        int type = -1;
        long made;     // seconds since 1989-12-31, 0 = not there
        String name;
    }

    /** Also for the first part of a file: reads as far as it goes. */
    static Fit fit(byte[] b) {
        Fit f = new Fit();
        if (b.length < 12 || b[8] != '.' || b[9] != 'F' || b[10] != 'I' || b[11] != 'T') {
            return f;
        }
        int[][] defs = new int[16][];     // {message, bytes, big endian, field, size, ...}
        int i = b[0] & 0xff;
        long end = Math.min(b.length, i + u32(b, 4));
        while (i < end) {
            int tag = b[i++] & 0xff, local = (tag & 0x80) != 0 ? tag >> 5 & 3 : tag & 15;
            if ((tag & 0xc0) == 0x40) {
                if (i + 5 > end) {
                    return f;
                }
                int n = b[i + 4] & 0xff, own = (tag & 0x20) != 0 && i + 5 + 3 * n < end ? b[i + 5 + 3 * n] & 0xff : 0;
                int after = i + 5 + 3 * n + ((tag & 0x20) != 0 ? 1 + 3 * own : 0);
                if (after > end) {
                    return f;
                }
                int[] d = new int[3 + 2 * n];
                d[2] = b[i + 1];
                d[0] = d[2] == 0 ? u16(b, i + 2) : (b[i + 2] & 0xff) << 8 | b[i + 3] & 0xff;
                for (int k = 0; k < n; k++) {
                    d[3 + 2 * k] = b[i + 5 + 3 * k] & 0xff;
                    d[4 + 2 * k] = b[i + 6 + 3 * k] & 0xff;
                    d[1] += d[4 + 2 * k];
                }
                for (int k = 0; k < own; k++) {
                    d[1] += b[i + 7 + 3 * n + 3 * k] & 0xff;
                }
                defs[local] = d;
                i = after;
            } else {
                int[] d = defs[local];
                if (d == null || i + d[1] > end) {
                    return f;
                }
                for (int k = 3, at = i; k < d.length; at += d[k + 1], k += 2) {
                    if (d[0] == 0 && d[k] == 0 && f.type < 0) {
                        f.type = b[at] & 0xff;
                    } else if (d[0] == 0 && d[k] == 4 && d[k + 1] == 4 && d[2] == 0) {
                        f.made = u32(b, at);
                    } else if (d[0] == 31 && d[k] == 5) {
                        int n = 0;
                        while (n < d[k + 1] && b[at + n] != 0) {
                            n++;
                        }
                        f.name = new String(b, at, n, StandardCharsets.UTF_8);
                        return f;
                    }
                }
                i += d[1];
            }
        }
        return f;
    }

    private Wire() {
    }
}
