package io.github.drucewihlis.edgephone;

import android.content.Context;
import android.content.SharedPreferences;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** The chosen Edge and a short diary: what woke the app and when the Edge asked. Stays on the phone. */
final class Store {
    private static final int LINES = 60;

    static SharedPreferences prefs(Context c) {
        return c.getSharedPreferences("edge", Context.MODE_PRIVATE);
    }

    static String address(Context c) {
        return prefs(c).getString("address", null);
    }

    static synchronized void log(Context c, String what) {
        String line = new SimpleDateFormat("dd.MM HH:mm:ss", Locale.US).format(new Date()) + "  " + what;
        String[] old = prefs(c).getString("log", "").split("\n");
        StringBuilder s = new StringBuilder(line);
        for (int i = 0; i < old.length && i < LINES - 1; i++) {
            s.append('\n').append(old[i]);
        }
        prefs(c).edit().putString("log", s.toString()).apply();
    }

    private Store() {
    }
}
