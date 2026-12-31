package io.github.drucewihlis.coursetest;

/** Run by tools/build_coursetest.sh. */
public final class DoorTest {
    public static void main(String[] a) {
        byte[] ask = Door.ask(), leave = Door.leave(0x6b);
        check(ask.length == 13 && ask[0] == 0 && ask[1] == 0 && ask[10] == 1 && ask[11] == 0 && ask[12] == 0, "ask");
        check(leave.length == 13 && leave[1] == 2 && leave[10] == 1 && leave[12] == 0x6b, "leave");
        byte[] ok = reply(ask, 0, 0x6b), used = reply(ask, 3, 0);
        check(Door.status(ok) == Door.OK && Door.handle(ok) == 0x6b && Door.foreign(ok) == null, "ok");
        check(Door.status(used) == Door.IN_USE && Door.handle(used) == -1, "in use");
        byte[] garmin = ok.clone();
        java.util.Arrays.fill(garmin, 2, 10, (byte) 0);
        garmin[2] = 1;
        check(Door.status(garmin) == Door.NO_REPLY && Door.handle(garmin) == -1, "an answer to Garmin Connect is not ours");
        check("another app: message 1, service 1, 0".equals(Door.foreign(garmin)), "foreign");
        byte[] heart = ok.clone();
        heart[10] = 6;
        check(Door.status(heart) == Door.NO_REPLY, "another service");
        check(Door.status(new byte[0]) == Door.NO_REPLY && Door.foreign(new byte[3]) == null, "short");
        check(Door.foreign(new byte[] {0x6b, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12}) == null, "data is not a control message");
        System.out.println("DoorTest ok");
    }

    private static byte[] reply(byte[] ask, int status, int handle) {
        byte[] b = java.util.Arrays.copyOf(ask, 15);
        b[1] = 1;
        b[12] = (byte) status;
        b[13] = (byte) handle;
        return b;
    }

    private static void check(boolean ok, String what) {
        if (!ok) {
            throw new AssertionError(what);
        }
    }
}
