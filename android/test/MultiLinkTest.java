package io.github.drucewihlis.edgephone;

public final class MultiLinkTest {
    private static final String ME = "556e66636b656401";

    private static void same(Object got, Object want, String what) {
        if (!got.equals(want)) {
            throw new AssertionError(what + ": " + got + ", not " + want);
        }
    }

    private static byte[] b(String hex) {
        byte[] r = new byte[hex.length() / 2];
        for (int i = 0; i < r.length; i++) {
            r[i] = (byte) Integer.parseInt(hex.substring(2 * i, 2 * i + 2), 16);
        }
        return r;
    }

    public static void main(String[] a) {
        same(MultiLink.hex(MultiLink.register()), "0000" + ME + "060000", "register");
        same(MultiLink.hex(MultiLink.close(0x35)), "0002" + ME + "060035", "close");
        // the shapes of the replies are the examples of the public notes, with our id
        byte[] ok = b("0001" + ME + "060000350001"), used = b("0001" + ME + "0600031228");
        same(MultiLink.status(ok), 0, "accepted");
        same(MultiLink.handle(ok), 0x35, "handle");
        same(MultiLink.status(used), MultiLink.IN_USE, "in use");
        same(MultiLink.handle(used), -1, "in use has no handle");
        same(MultiLink.status(b("0001" + ME + "060001")), 1, "refused, short reply");
        same(MultiLink.handle(b("0001" + ME + "0600000900")), 9, "own characteristic");
        same(MultiLink.status(b("00010100000000000000060000350001")), MultiLink.NO_REPLY, "the reply to Garmin Connect");
        same(MultiLink.status(b("0001" + ME + "010000350001")), MultiLink.NO_REPLY, "another service");
        same(MultiLink.status(b("00")), MultiLink.NO_REPLY, "one byte");
        same(MultiLink.bpm(b("35004832ffff"), 0x35), 72, "72");
        same(MultiLink.bpm(b("3500be32ffff"), 0x35), 190, "above 127");
        same(MultiLink.bpm(b("3500ffffffff"), 0x35), 0, "ff = none");
        same(MultiLink.bpm(b("35000032ffff"), 0x35), 0, "zero = none");
        same(MultiLink.bpm(b("12004832ffff"), 0x35), -1, "another handle");
        same(MultiLink.bpm(b("3500"), 0x35), -1, "too short");
        System.out.println("MultiLinkTest ok");
    }
}
