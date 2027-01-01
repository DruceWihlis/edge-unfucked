package io.github.drucewihlis.edgephone;

import java.util.Arrays;

/**
 * The few messages of Garmin's Multi-Link protocol that are needed to ask a watch for its live heart rate. Written from the public notes
 * (gadgetbridge.org/internals/specifics/garmin-protocol), no code taken. No Android classes here: tested on a plain JVM.
 * There is a "close all handles" message too. It is left out on purpose: it could take Garmin Connect's away.
 */
final class MultiLink {
    static final int OK = 0, IN_USE = 3;
    static final int NO_REPLY = -1;                    // status(): not a reply to us
    private static final int HEART_RATE = 6;           // the service
    private static final byte[] ME = {'U', 'n', 'f', 'c', 'k', 'e', 'd', 1};     // Garmin Connect is 1,0,0,0,0,0,0,0

    static byte[] register() {
        return message(0, 1, 0);                       // last byte 0 = plain, not the "reliable" variant
    }

    static byte[] close(int handle) {
        return message(2, 1, handle);
    }

    private static byte[] message(int type, int extra, int last) {
        byte[] b = new byte[12 + extra];
        b[1] = (byte) type;
        System.arraycopy(ME, 0, b, 2, 8);
        b[10] = HEART_RATE;
        b[12] = (byte) last;
        return b;
    }

    /** The status of the reply to register(), NO_REPLY for anything else, also for the replies to Garmin Connect. */
    static int status(byte[] b) {
        boolean mine = b.length >= 13 && b[0] == 0 && b[1] == 1 && Arrays.equals(Arrays.copyOfRange(b, 2, 10), ME) && b[10] == HEART_RATE && b[11] == 0;
        return mine ? b[12] & 0xff : NO_REPLY;
    }

    /** The first byte of every reading from now on, or -1 if the reply has none. */
    static int handle(byte[] reply) {
        return status(reply) == OK && reply.length >= 14 && reply[13] != 0 ? reply[13] & 0xff : -1;
    }

    /** A reading: handle, kind, heart rate, resting heart rate, ff, ff. 0 = the watch has no heart rate right now, -1 = not a reading of this handle. */
    static int bpm(byte[] b, int handle) {
        if (b.length < 4 || handle <= 0 || (b[0] & 0xff) != handle) {
            return -1;
        }
        int n = b[2] & 0xff;
        return n >= 25 && n <= 240 ? n : 0;
    }

    static String hex(byte[] b) {
        StringBuilder s = new StringBuilder();
        for (byte x : b) {
            s.append(String.format("%02x", x & 0xff));
        }
        return s.toString();
    }

    private MultiLink() {
    }
}
