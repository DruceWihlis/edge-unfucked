package io.github.drucewihlis.edgephone;

import java.util.Arrays;

public final class HeartRateTest {
    private static void check(boolean ok, String what) {
        if (!ok) {
            throw new AssertionError(what);
        }
    }

    public static void main(String[] a) {
        check(Arrays.equals(HeartRate.measurement(111), new byte[] {6, 111}), "111");
        check((HeartRate.measurement(200)[1] & 0xff) == 200, "above 127");
        for (int bad : new int[] {-1, 0, 256}) {
            boolean thrown = false;
            try {
                HeartRate.measurement(bad);
            } catch (IllegalArgumentException e) {
                thrown = true;
            }
            check(thrown, "refuses " + bad);
        }
        byte[] v = {1, 2, 3};
        check(Arrays.equals(HeartRate.from(v, 0), v), "whole");
        check(Arrays.equals(HeartRate.from(v, 2), new byte[] {3}), "tail");
        check(HeartRate.from(v, 3).length == 0, "at the end");
        check(HeartRate.from(v, 4) == null, "behind the end");
        System.out.println("HeartRateTest ok");
    }
}
