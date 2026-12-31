package io.github.drucewihlis.coursetest;

import java.util.Arrays;

/**
 * The two messages of Garmin's Multi-Link protocol this test sends: "may I use the file service?" and "I am done with it". There is no
 * message here that closes a handle of somebody else. From the public notes (gadgetbridge.org/internals/specifics/garmin-protocol), no
 * code taken. No Android classes: tested on a plain JVM.
 */
final class Door {
    static final int FILES = 1;                        // GFDI
    static final int OK = 0, IN_USE = 3, NO_REPLY = -1;
    private static final byte[] ME = {'U', 'n', 'f', 'C', 'r', 's', 'e', 1};     // not the id of the heart rate, not Garmin Connect's

    static byte[] ask() {
        return message(0, 0);                          // last byte 0 = the plain variant
    }

    static byte[] leave(int handle) {
        return message(2, handle);
    }

    private static byte[] message(int type, int last) {
        byte[] b = new byte[13];
        b[1] = (byte) type;
        System.arraycopy(ME, 0, b, 2, 8);
        b[10] = FILES;
        b[12] = (byte) last;
        return b;
    }

    /** The status in the answer to ask(); NO_REPLY = not an answer to us. */
    static int status(byte[] b) {
        boolean mine = b.length >= 13 && b[0] == 0 && b[1] == 1 && Arrays.equals(Arrays.copyOfRange(b, 2, 10), ME) && b[10] == FILES && b[11] == 0;
        return mine ? b[12] & 0xff : NO_REPLY;
    }

    /** Our handle, -1 = the answer has none. */
    static int handle(byte[] b) {
        return status(b) == OK && b.length >= 14 && b[13] != 0 ? b[13] & 0xff : -1;
    }

    /** The watch wants the variant that numbers each piece, which this test does not speak. */
    static boolean reliable(byte[] b) {
        return b.length >= 15 && b[14] != 0;
    }

    /** A control message that is not for us, for example Garmin Connect asking again because it lost its place. null = not one. */
    static String foreign(byte[] b) {
        if (b.length < 12 || b[0] != 0 || Arrays.equals(Arrays.copyOfRange(b, 2, 10), ME)) {
            return null;
        }
        return "another app: message " + (b[1] & 0xff) + ", service " + (b[10] & 0xff | (b[11] & 0xff) << 8) + (b.length > 12 ? ", " + (b[12] & 0xff) : "");
    }

    private Door() {
    }
}
