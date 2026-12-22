package io.github.drucewihlis.edgephone;

import android.app.Notification;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.os.BatteryManager;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import java.io.IOException;

/**
 * Runs the battery server while the Edge is connected. A foreground service, so Android does not stop it in the pocket. Started by
 * PresenceService (Android sees the Edge), LinkReceiver (Bluetooth connects) or by opening the app; the diary says which one it was.
 */
public final class EdgeService extends Service implements BatteryServer.Source {
    static final String WHY = "why";
    private static final String CHANNEL = "edge";
    private static final long GONE_MS = 6 * 60 * 1000;     // not connected and nobody asked for this long: stop (the Edge asks every 2 min)
    private static final long IDLE_MS = 15 * 60 * 1000;    // opened by hand, never seen connected and nobody asks: stop

    private static EdgeService running;       // main thread only
    private static boolean connected;

    private final Handler main = new Handler(Looper.getMainLooper());
    private BatteryServer server;
    private long lastLog;
    private final Runnable stop = new Runnable() {
        @Override
        public void run() {
            Store.log(EdgeService.this, "stopped");
            stopSelf();
        }
    };

    /** Main thread. seen = the Edge is really connected (not just the app opened by hand). */
    static void start(Context c, String why, boolean seen) {
        if (Store.address(c) == null) {
            return;
        }
        connected = connected || seen;
        if (running != null) {
            running.plan();
            return;
        }
        try {
            Api.startForegroundService(c, new Intent(c, EdgeService.class).putExtra(WHY, why));
        } catch (RuntimeException e) {     // Android 12+: not allowed from the background
            Store.log(c, "BLOCKED by Android (" + why + "): " + e.getClass().getSimpleName());
        }
    }

    /** Main thread: the Edge is gone. */
    static void gone() {
        connected = false;
        if (running != null) {
            running.plan();
        }
    }

    /** Main thread: Android or Bluetooth said the Edge is there and not yet that it left. */
    static boolean connected() {
        return connected;
    }

    private void plan() {
        main.removeCallbacks(stop);
        if (!connected) {
            main.postDelayed(stop, lastAsked > 0 || !byHand ? GONE_MS : IDLE_MS);
        }
    }

    private boolean byHand;
    private volatile long lastAsked;

    @Override
    public void onCreate() {
        super.onCreate();
        running = this;
        try {
            server = new BatteryServer(this);
        } catch (IOException e) {
            Store.log(this, "ERROR: port " + BatteryServer.PORT + " is taken");
        }
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int id) {
        String why = intent != null ? intent.getStringExtra(WHY) : "restarted by Android";
        byHand = "app opened".equals(why);
        Notification n = Api.quietNotification(this, CHANNEL, "Edge connected")
                .setSmallIcon(R.drawable.status)
                .setContentTitle(getString(R.string.app_name))
                .setContentIntent(PendingIntent.getActivity(this, 0, new Intent(this, MainActivity.class), PendingIntent.FLAG_IMMUTABLE))
                .setOngoing(true).build();
        try {
            startForeground(1, n);
        } catch (RuntimeException e) {
            Store.log(this, "ERROR: " + e.getClass().getSimpleName());
            stopSelf();
            return START_NOT_STICKY;
        }
        Store.log(this, "started: " + why);
        plan();
        return START_STICKY;
    }

    @Override
    public void onDestroy() {
        main.removeCallbacks(stop);
        if (server != null) {
            server.close();
        }
        running = null;
        super.onDestroy();
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    // ---- BatteryServer.Source, called on the server's thread
    private Intent battery() {
        return registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
    }

    @Override
    public int percent() {
        Intent b = battery();
        int level = b != null ? b.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) : -1;
        int scale = b != null ? b.getIntExtra(BatteryManager.EXTRA_SCALE, -1) : -1;
        return level >= 0 && scale > 0 ? Math.min(100, Math.round(level * 100f / scale)) : -1;
    }

    @Override
    public boolean charging() {
        Intent b = battery();
        int st = b != null ? b.getIntExtra(BatteryManager.EXTRA_STATUS, -1) : -1;
        return st == BatteryManager.BATTERY_STATUS_CHARGING || st == BatteryManager.BATTERY_STATUS_FULL;
    }

    @Override
    public void asked(int percent) {
        long now = System.currentTimeMillis();
        lastAsked = now;
        Store.prefs(this).edit().putLong("asked", now).putInt("pct", percent).apply();
        if (now - lastLog > 10 * 60 * 1000) {   // the diary: one line per 10 min is enough
            lastLog = now;
            Store.log(this, "Edge asked: " + percent + "%");
        }
        main.post(new Runnable() {
            @Override
            public void run() {
                plan();      // somebody asks: the time to stop starts again
            }
        });
    }
}
