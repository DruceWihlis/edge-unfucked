package io.github.drucewihlis.edgephone;

/**
 * Which screen the app shows and what it says. No Android classes here, so it is tested on a plain JVM (android/test).
 * Every screen is the same: a headline, at most one small grey line, at most one button. A text about something that is going on now
 * and ends by itself ends with the ellipsis character (not for states, not for things the user must do).
 */
final class Screens {
    enum Screen { START, PERMISSION, BLUETOOTH_OFF, NO_EDGE, PICK, BACKGROUND, HOME }

    // ---- every text of the screens
    static final String START = "Unf*cked: Battery";
    static final String START_LINE = "Your phone's charge, on your Edge.";
    static final String CONNECT = "Connect Edge";
    static final String LOOKING = "Looking for your Edge\u2026";     // until Android's companion dialog opens
    static final String PERMISSION = "I need Nearby devices to see your Edge.";
    static final String ALLOW = "Allow";
    static final String PERMISSION_IN_SETTINGS = "Permissions > Nearby devices > Allow";
    static final String BLUETOOTH_OFF = "Bluetooth is off.";
    static final String TURN_ON = "Turn it on";
    static final String NO_EDGE = "I can't see your Edge.";
    static final String NO_EDGE_LINE = "Pair it in Garmin Connect first.";
    static final String OPEN_GARMIN = "Open Garmin Connect";
    static final String PICK = "Which one is your Edge?";
    static final String PICK_HINT = "Not listed? Pair it in Garmin Connect first.";
    static final String BACKGROUND = "Android may stop me mid ride.";
    static final String LET_ME_RUN = "Let me run";
    static final String HOME = "Nothing to do here.\nGo ride.";
    static final String DIARY = "Diary";
    static final String ANOTHER = "Choose another Edge";

    /** The Edge asks every 2 minutes while it rides: after this long without a question it is not "lately" any more. */
    static final long LATELY_MS = 6 * 60 * 1000;

    /** What the phone is like right now. */
    static final class State {
        boolean chosen;          // an Edge was chosen once
        boolean connecting;      // "Connect Edge" was tapped and the chain is not finished
        boolean permission;      // Nearby devices
        boolean bluetooth;       // on
        boolean anyPaired;
        boolean chosenPaired;    // the chosen one is still paired
        boolean edgePaired;      // some paired device looks like an Edge
        boolean background;      // not restricted by battery optimisation
    }

    /** One problem at a time, the most important first. */
    static Screen pick(State s) {
        if (!s.chosen && !s.connecting) {
            return Screen.START;
        }
        if (!s.permission) {
            return Screen.PERMISSION;
        }
        if (!s.bluetooth) {
            return Screen.BLUETOOTH_OFF;
        }
        if (!s.chosen) {
            return s.anyPaired ? Screen.PICK : Screen.NO_EDGE;
        }
        if (!s.chosenPaired) {
            return s.edgePaired ? Screen.PICK : Screen.NO_EDGE;
        }
        return s.background ? Screen.HOME : Screen.BACKGROUND;
    }

    static boolean looksLikeEdge(String name) {
        return name != null && name.startsWith("Edge");
    }

    /** The only paired device that looks like an Edge, or -1 if there is none or more than one. */
    static int onlyEdge(String[] names) {
        int found = -1;
        for (int i = 0; i < names.length; i++) {
            if (looksLikeEdge(names[i])) {
                if (found >= 0) {
                    return -1;
                }
                found = i;
            }
        }
        return found;
    }

    /** The small line of the everyday screen. askedAt = 0: never. */
    static String connection(String name, boolean connected, long askedAt, long now) {
        boolean here = connected || askedAt > 0 && now - askedAt < LATELY_MS;
        return here ? name + " is connected" : "Waiting for " + name + "\u2026";
    }

    private Screens() {
    }
}
