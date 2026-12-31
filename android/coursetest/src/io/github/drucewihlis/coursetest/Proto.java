package io.github.drucewihlis.coursetest;

import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

/** As much protobuf as the file service needs: whole numbers, 8-byte numbers and nested messages. A broken message reads as far as it goes. */
final class Proto {
    private final List<Integer> fields = new ArrayList<Integer>();
    private final List<Object> values = new ArrayList<Object>();     // Long or byte[]
    private final byte[] b;
    private int at;

    Proto(byte[] b) {
        this.b = b;
        while (at < b.length) {
            long key = varint();
            int kind = (int) key & 7, n = kind == 1 ? 8 : kind == 5 ? 4 : 0;
            Object v;
            if (kind == 0) {
                v = varint();
            } else if (kind == 2) {
                long len = varint();
                if (len < 0 || len > b.length - at) {
                    return;
                }
                v = java.util.Arrays.copyOfRange(b, at, at + (int) len);
                at += (int) len;
            } else if (n > 0 && n <= b.length - at) {
                long x = 0;
                for (int i = 0; i < n; i++) {
                    x |= (b[at++] & 0xffL) << 8 * i;
                }
                v = x;
            } else {
                return;
            }
            fields.add((int) (key >>> 3));
            values.add(v);
        }
    }

    private long varint() {
        long x = 0;
        for (int shift = 0; at < b.length && shift < 64; shift += 7) {
            x |= (b[at] & 0x7fL) << shift;
            if (b[at++] >= 0) {
                return x;
            }
        }
        at = b.length;
        return x;
    }

    /** The number of the first field, 0 = empty. */
    int first() {
        return fields.isEmpty() ? 0 : fields.get(0);
    }

    byte[] all() {
        return b;
    }

    byte[] raw(int field) {
        int i = fields.indexOf(field);
        return i >= 0 && values.get(i) instanceof byte[] ? (byte[]) values.get(i) : new byte[0];
    }

    boolean has(int field) {
        return fields.contains(field);
    }

    long number(int field, long none) {
        int i = fields.indexOf(field);
        return i >= 0 && values.get(i) instanceof Long ? (Long) values.get(i) : none;
    }

    String text(int field) {
        int i = fields.indexOf(field);
        return i >= 0 && values.get(i) instanceof byte[] ? new String((byte[]) values.get(i), StandardCharsets.UTF_8) : null;
    }

    /** An empty one if it is missing. */
    Proto one(int field) {
        List<Proto> all = all(field);
        return all.isEmpty() ? new Proto(new byte[0]) : all.get(0);
    }

    List<Proto> all(int field) {
        List<Proto> out = new ArrayList<Proto>();
        for (int i = 0; i < fields.size(); i++) {
            if (fields.get(i) == field && values.get(i) instanceof byte[]) {
                out.add(new Proto((byte[]) values.get(i)));
            }
        }
        return out;
    }

    static byte[] whole(int field, long v) {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        put(o, (long) field << 3);
        put(o, v);
        return o.toByteArray();
    }

    static byte[] fixed(int field, long v) {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        put(o, (long) field << 3 | 1);
        return Wire.join(o.toByteArray(), Wire.body(8, v));
    }

    static byte[] bytes(int field, byte[] v) {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        put(o, (long) field << 3 | 2);
        put(o, v.length);
        return Wire.join(o.toByteArray(), v);
    }

    private static void put(ByteArrayOutputStream o, long v) {
        while ((v & ~0x7fL) != 0) {
            o.write((int) v & 0x7f | 0x80);
            v >>>= 7;
        }
        o.write((int) v);
    }
}
