package io.github.drucewihlis.edgephone;

import java.util.Locale;

/**
 * Which screen the app shows and what it says. No Android classes here, so it is tested on a plain JVM (android/test).
 * Every screen is the same: a headline, at most one small grey line, at most one button. A text about something that is going on now
 * and ends by itself ends with the ellipsis character (not for states, not for things the user must do).
 */
final class Screens {
    enum Screen { START, PERMISSION, BLUETOOTH_OFF, NO_EDGE, PICK, BACKGROUND, HOME }

    // ---- every text of the screens
    static final String START = "Unf*cked";
    static final String START_LINE = "Routes and phone battery, on your Edge.";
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
    static final String EMPTY = "No routes\nyet.";
    static final String EMPTY_LINE = "Komoot, Strava, Garmin or any other GPX file. Open it with Unf*cked or pick it here.";
    static final String ADD = "Add GPX";
    static final String READING = "Reading the route\u2026";
    static final String ROUTES = "Routes";
    static final String ON_EDGE = "On your Edge. Go ride.";
    static final String GOING = "Goes to your Edge by itself.";
    static final String TOO_MANY = "Not on your Edge: you left it on the phone.";
    static final String PICK_ROUTES = "Pick what goes\nto your Edge.";
    static final String PICK_ROUTES_LINE = "Your Edge can't take all of them. The rest stay on your phone.";
    static final String SEND = "Send to Edge";
    static final String NO_ROOM = "No room next to the ones you picked";
    static final String TO_FRONT = "Send to Edge";
    static final String SURFACE_WAIT = "Looking up the surface\u2026";
    static final String SURFACE_FAILED = "No surface yet. It tries again when you are online.";
    static final String NO_CLIMBS = "No climbs worth a name.";
    static final String DELETE = "Delete route";
    static final String DELETE_ALL = "Delete all routes";
    static final String UNDO = "Undo";
    static final String NOT_A_ROUTE = "That's not\na route.";
    static final String NOT_A_ROUTE_LINE = "I need a GPX file, 5 MB at most.";
    static final String NO_ELEVATION = "No elevation\nin this GPX.";
    static final String NO_ELEVATION_LINE = "Export it again with elevation, or from another app.";
    static final String NOT_SAVED = "I couldn't\nsave it.";
    static final String NOT_SAVED_LINE = "Is the phone full?";
    static final String PICK_ANOTHER = "Pick another";
    static final String EDGE = "Edge";
    static final String DIARY = "Diary";
    static final String ANOTHER = "Change Edge";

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

    /** The problem in one line, on top of the routes: a rider with routes can always get to them. null = no problem. */
    static String shortly(Screen s) {
        switch (s) {
            case START: return "Connect your Edge";
            case PERMISSION: return "Nearby devices are not allowed";
            case BLUETOOTH_OFF: return "Bluetooth is off";
            case NO_EDGE: return "I can't see your Edge";
            case PICK: return "Which one is your Edge?";
            case BACKGROUND: return "Android may stop me mid ride";
            default: return null;
        }
    }

    /** What the screen of a route says about the way to the Edge. The number comes first, as everywhere. */
    static String onEdge(boolean taken, boolean fits) {
        return !fits ? TOO_MANY : taken ? ON_EDGE : GOING;
    }

    /** The chip of a route in the list: a check mark, or after the colon what is not done. */
    static String mark(boolean taken, boolean on) {
        return !on ? "Edge: off" : taken ? "Edge \u2713" : "Edge: sending\u2026";
    }

    /** The same for the watch: has = it is there now, course = there is a file for it, wanted = one of the newest. */
    static String watch(boolean has, boolean course, boolean wanted) {
        return !course ? "Watch: add again" : !wanted ? "Watch: full" : has ? "Watch \u2713" : "Watch: open app";
    }

    static final String WATCH = "Watch";
    static final String WATCH_OPEN = "Open Unf*cked on your watch to get this route.";

    /** The watch tile: how many changes the watch has not taken. The phone cannot see whether the watch is connected. */
    static String watchState(int waiting) {
        return waiting == 0 ? "Up to date" : waiting + " waiting";
    }

    static String checked(long askedAt, long now) {
        long min = (now - askedAt) / 60000;
        String t = min < 1 ? "just now" : min < 60 ? min + " min ago" : min < 48 * 60 ? min / 60 + " h ago" : min / (24 * 60) + " days ago";
        return (askedAt <= 0 || min < 0 ? "" : "Checked " + t + " \u00b7 ") + "5 routes at most";
    }

    static String deleted(String first, int n) {
        return n == 1 ? first + " deleted" : n + " routes deleted";
    }

    static String km(int m) {
        return String.format(Locale.US, "%.1f km", m / 1000.0);
    }

    static String ago(long askedAt, long now) {
        long min = (now - askedAt) / 60000;
        if (askedAt <= 0 || min < 0) {
            return "Your Edge has not asked yet.";
        }
        String t = min < 1 ? "just now" : min < 60 ? min + " min ago" : min < 48 * 60 ? min / 60 + " h ago" : min / (24 * 60) + " days ago";
        return "Your Edge asked " + t + ".";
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

    static final String SHARING = "Sharing data while you ride";     // the silent notification: why the app is there

    static final String READY = "Ready when you ride";                // the same with the heart rate on: the app is always there
    static final String FOR_WATCH = "Ready";         // the watch app can ask at any time: always there
    static final String HEART = "Heart rate to Edge";

    static final String HEART_TITLE = "Heart rate.\nNo buttons.";
    static final String HEART_LINE = "Your Garmin watch sends it, your Edge saves it in the ride. The watch keeps its watch face.";
    static final String HEART_STAYS = "I stay on in the background, so your Edge finds me when you switch it on.";
    static final String HEART_ON = "Turn it on";
    static final String HEART_OFF = "Turn it off";
    static final String STEPS_TITLE = "Now once,\non your Edge.";
    static final String STEPS_HELP = "Not in the list? Switch your Edge off and on.";
    static final String WAIT_EDGE = "Waiting for your Edge\u2026";
    static final String WAIT_WATCH = "Waiting for your watch\u2026";
    static final String HEART_GOES = "On your Edge. Go ride.";
    static final String HEART_NEXT = "Next time it starts by itself.";
    static final String ADD_AGAIN = "Still nothing on your Edge? Add me there again: Sensors > Add Sensor > Heart Rate.";
    static final String NO_WATCH = "I can't see\nyour watch.";

    /** The screens behind HEART. */
    enum Heart { EXPLAIN, NO_WATCH, STEPS, RUNNING }

    /** tried = "Turn it on" was tapped; watch = a paired one; known = an Edge has taken the phone as its sensor once. */
    static Heart heart(boolean on, boolean tried, boolean watch, boolean known) {
        return !on && !tried ? Heart.EXPLAIN : !watch ? Heart.NO_WATCH : !on ? Heart.EXPLAIN : known ? Heart.RUNNING : Heart.STEPS;
    }

    static String[] steps(String phone) {
        return new String[] {"Menu, then Sensors", "Add Sensor, then Heart Rate", "Pick " + (phone != null && phone.length() > 0 ? phone : "this phone")};
    }

    /** What the line under the number says. */
    static String heartNow(boolean listening, int bpm) {
        return !listening ? WAIT_EDGE : bpm > 0 ? HEART_GOES : WAIT_WATCH;
    }

    /** The right end of the row on the Edge screen. */
    static String heartShort(boolean on, boolean listening, int bpm) {
        return !on ? "Off" : listening && bpm > 0 ? bpm + " bpm" : "On";
    }

    /** Under "Edge". askedAt = 0: never. */
    static String connection(boolean connected, long askedAt, long now) {
        return connected || askedAt > 0 && now - askedAt < LATELY_MS ? "Connected" : "Away";
    }

    private Screens() {
    }
}
