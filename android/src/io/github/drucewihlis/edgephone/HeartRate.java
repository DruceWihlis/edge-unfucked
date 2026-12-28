package io.github.drucewihlis.edgephone;

/** The bytes of the standard Bluetooth heart rate service. No Android classes here, so it is tested on a plain JVM (android/test). */
final class HeartRate {
    /** Heart Rate Measurement (0x2A37): flags, then the rate as one byte. Flags 0x06 = "skin contact can be told, and it is there". */
    static byte[] measurement(int bpm) {
        if (bpm < 1 || bpm > 255) {
            throw new IllegalArgumentException("bpm " + bpm);     // nothing to send is not a number: do not send
        }
        return new byte[] {0x06, (byte) bpm};
    }

    /** The part of a value that a read at this offset gets, null = the offset is behind the end. */
    static byte[] from(byte[] value, int offset) {
        return offset < 0 || offset > value.length ? null : java.util.Arrays.copyOfRange(value, offset, value.length);
    }

    private HeartRate() {
    }
}
