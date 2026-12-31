package io.github.drucewihlis.coursetest;

import java.nio.charset.StandardCharsets;
import java.util.Arrays;

/** A small course as a FIT file: 1 km straight north, in the sea off Bilbao so that nobody rides it by mistake. */
final class TestCourse {
    private static final int U8 = 2, ENUM = 0, STRING = 7, U16 = 0x84, S32 = 0x85, U32 = 0x86, U32Z = 0x8c;

    /** time = seconds since 1989-12-31, as in all FIT files. */
    static byte[] make(String name, long time) {
        int points = 21;
        double lat = 43.50, lon = -3.00, step = 50 / 111195.0;     // 50 m
        byte[] title = Arrays.copyOf(name.getBytes(StandardCharsets.UTF_8), 16);
        title[15] = 0;
        byte[] d = Wire.join(
                def(0, 0, 0, 1, ENUM, 1, 2, U16, 2, 2, U16, 3, 4, U32Z, 4, 4, U32),
                Wire.body(1, 0, 1, 6, 2, 255, 2, 1, 4, time | 1, 4, time),
                def(1, 31, 4, 1, ENUM, 5, 16, STRING), Wire.body(1, 1, 1, 2), title,          // sport 2 = cycling
                def(2, 19, 253, 4, U32, 2, 4, U32, 3, 4, S32, 4, 4, S32, 5, 4, S32, 6, 4, S32, 7, 4, U32, 8, 4, U32, 9, 4, U32),
                Wire.body(1, 2, 4, time, 4, time, 4, semi(lat), 4, semi(lon), 4, semi(lat + step * (points - 1)), 4, semi(lon),
                        4, 10000L * (points - 1), 4, 10000L * (points - 1), 4, 5000L * (points - 1)),
                def(3, 21, 253, 4, U32, 0, 1, ENUM, 1, 1, ENUM), Wire.body(1, 3, 4, time, 1, 0, 1, 0),
                def(4, 20, 253, 4, U32, 0, 4, S32, 1, 4, S32, 2, 2, U16, 5, 4, U32));
        for (int i = 0; i < points; i++) {
            d = Wire.join(d, Wire.body(1, 4, 4, time + 10 * i, 4, semi(lat + step * i), 4, semi(lon), 2, 2500, 4, 5000L * i));     // height 0
        }
        d = Wire.join(d, Wire.body(1, 3, 4, time + 10 * (points - 1), 1, 0, 1, 9));             // timer, stop all
        byte[] h = Wire.join(Wire.body(1, 14, 1, 16, 2, 2100, 4, d.length), new byte[] {'.', 'F', 'I', 'T'});
        byte[] f = Wire.join(h, Wire.body(2, Wire.crc(h, 0, h.length, 0)), d);
        return Wire.join(f, Wire.body(2, Wire.crc(f, 0, f.length, 0)));
    }

    private static long semi(double degrees) {
        return Math.round(degrees * (1L << 31) / 180);
    }

    /** fields = {number, bytes, type, ...} */
    private static byte[] def(int local, int message, int... fields) {
        byte[] b = Wire.body(1, 0x40 | local, 1, 0, 1, 0, 2, message, 1, fields.length / 3);
        for (int f : fields) {
            b = Wire.join(b, Wire.body(1, f));
        }
        return b;
    }

    private TestCourse() {
    }
}
