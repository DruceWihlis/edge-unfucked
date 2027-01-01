package io.github.drucewihlis.edgephone;

import io.github.drucewihlis.edgephone.Screens.Screen;

/** Runs on a plain JVM: java -cp <classes> io.github.drucewihlis.edgephone.ScreensTest */
public final class ScreensTest {
    private static void check(boolean ok, String what) {
        if (!ok) {
            throw new AssertionError(what);
        }
        System.out.println("PASS " + what);
    }

    /** A set-up phone with nothing wrong. */
    private static Screens.State fine() {
        Screens.State s = new Screens.State();
        s.chosen = s.permission = s.bluetooth = s.anyPaired = s.chosenPaired = s.edgePaired = s.background = true;
        return s;
    }

    public static void main(String[] a) {
        Screens.State s = fine();
        check(Screens.pick(s) == Screen.HOME, "all well: the everyday screen");
        s.background = false;
        check(Screens.pick(s) == Screen.BACKGROUND, "background not allowed");
        s.chosenPaired = s.edgePaired = false;
        check(Screens.pick(s) == Screen.NO_EDGE, "no paired Edge comes before the background");
        s.edgePaired = true;
        check(Screens.pick(s) == Screen.PICK, "another Edge is paired now: choose it");
        s.bluetooth = false;
        check(Screens.pick(s) == Screen.BLUETOOTH_OFF, "Bluetooth off comes before the Edge");
        s.permission = false;
        check(Screens.pick(s) == Screen.PERMISSION, "the permission comes first");

        s = new Screens.State();
        check(Screens.pick(s) == Screen.START, "first start, whatever else is wrong");
        s.connecting = true;
        check(Screens.pick(s) == Screen.PERMISSION, "refused permission");
        s.permission = true;
        check(Screens.pick(s) == Screen.BLUETOOTH_OFF, "Bluetooth off during setup");
        s.bluetooth = true;
        check(Screens.pick(s) == Screen.NO_EDGE, "nothing paired");
        s.anyPaired = true;
        check(Screens.pick(s) == Screen.PICK, "paired devices to choose from");

        check(Screens.onlyEdge(new String[] {"Buds", "Edge 1050"}) == 1, "the only Edge is taken");
        check(Screens.onlyEdge(new String[] {"Edge 530", "Edge 1050"}) == -1, "two Edges: ask");
        check(Screens.onlyEdge(new String[] {"Buds", null}) == -1, "no Edge: ask");

        check(Screens.watch(true, true, true).equals("On your watch") && Screens.watch(false, true, false).startsWith("Not on")
                && Screens.watch(false, false, false).endsWith("again") && Screens.watch(false, true, true).startsWith("Open"), "the watch");
        check(Screens.deleted("Hills", 1).equals("Hills deleted") && Screens.deleted("Hills", 3).equals("3 routes deleted"), "deleted");

        long now = 100000000L;
        check(Screens.connection("Edge 1050", true, 0, now).equals("Edge 1050 is connected"), "connected");
        check(Screens.connection("Edge 1050", false, now - 60000, now).equals("Edge 1050 is connected"), "asked lately");
        check(Screens.connection("Edge 1050", false, now - Screens.LATELY_MS, now).equals("Waiting for Edge 1050\u2026"), "asked long ago");
        check(Screens.connection("Edge 1050", false, 0, now).equals("Waiting for Edge 1050\u2026"), "never asked");

        check(Screens.heart(false, false, true, true) == Screens.Heart.EXPLAIN, "heart rate off: what it is");
        check(Screens.heart(false, true, false, false) == Screens.Heart.NO_WATCH, "heart rate: turned on without a watch");
        check(Screens.heart(false, true, true, false) == Screens.Heart.EXPLAIN, "heart rate: the watch is paired now, turn it on");
        check(Screens.heart(true, false, false, true) == Screens.Heart.NO_WATCH, "heart rate: the watch is not paired any more");
        check(Screens.heart(true, false, true, false) == Screens.Heart.STEPS, "heart rate: add the sensor");
        check(Screens.heart(true, false, true, true) == Screens.Heart.RUNNING, "heart rate: set up");
        check(Screens.steps("Pixel 9 XL")[2].equals("Pick Pixel 9 XL") && Screens.steps(null)[2].equals("Pick this phone"), "the name of the phone");
        check(Screens.heartNow(false, 0).equals(Screens.WAIT_EDGE), "heart rate: Edge not here");
        check(Screens.heartNow(true, 0).equals(Screens.WAIT_WATCH), "heart rate: no reading");
        check(Screens.heartNow(true, 72).equals(Screens.HEART_GOES), "heart rate works");
        check(Screens.heartShort(false, false, 0).equals("Off") && Screens.heartShort(true, false, 72).equals("On")
                && Screens.heartShort(true, true, 72).equals("72 bpm"), "heart rate in the row");
    }
}
