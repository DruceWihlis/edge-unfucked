package io.github.drucewihlis.edgephone;

import android.app.Notification;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.os.BatteryManager;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import java.io.IOException;

/**
 * Runs the server for the phone battery and the routes while the Edge is connected. A foreground service, so Android does not stop it in the pocket. Started by
 * PresenceService (Android sees the Edge), LinkReceiver (Bluetooth connects) or by opening the app; the diary says which one it was.
 */
public final class EdgeService extends Service implements BatteryServer.Source, BatteryServer.Courses {
    static final String WHY = "why";
    private static final String CHANNEL = "edge";
    private static final long GONE_MS = 6 * 60 * 1000;     // not connected and nobody asked for this long: stop (the Edge asks every 10-30 s)
    private static final long IDLE_MS = 15 * 60 * 1000;    // opened by hand, never seen connected and nobody asks: stop

    private static EdgeService running;       // main thread only
    private static boolean connected;

    private final Handler main = new Handler(Looper.getMainLooper());
    private BatteryServer server;
    private Cellular cellular;
    private HeartLink heart;                  // null = switched off
    private long lastLog, lastRoutesLog, lastClean, lastWatchLog;
    private final Runnable stop = new Runnable() {
        @Override
        public void run() {
            Store.log(EdgeService.this, "stopped");
            stopSelf();
        }
    };

    /** Main thread. seen = the Edge is really connected (not just the app opened by hand). */
    static void start(Context c, String why, boolean seen) {
        if (Store.address(c) == null && !heartWanted(c)) {     // the heart rate needs no chosen Edge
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

    // ---- the heart rate of the watch, switched on by the rider
    static boolean heartWanted(Context c) {
        return Store.prefs(c).getBoolean("heart", false) && c.checkSelfPermission(HeartLink.ADVERTISE) == PackageManager.PERMISSION_GRANTED;
    }

    static void setHeart(Context c, boolean on) {
        Store.prefs(c).edit().putBoolean("heart", on).apply();
        if (running != null) {
            running.followHeart();
            running.plan();
        } else if (on) {
            start(c, "heart rate switched on", false);
        }
    }

    /** null = off, or the service is not running. */
    static HeartLink heart() {
        return running != null ? running.heart : null;
    }

    private void followHeart() {
        boolean wanted = heartWanted(this);
        if (wanted && heart == null) {
            heart = new HeartLink(this);
            heart.start();
        } else if (!wanted && heart != null) {
            heart.stop();
            heart = null;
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

    /** The watch app has asked at least once. It can ask at any time, Edge or no Edge, so the server stays. */
    static boolean watchUsed(Context c) {
        return Store.prefs(c).getBoolean("watch", false);
    }

    private void plan() {
        main.removeCallbacks(stop);
        if (!connected && heart == null && !watchUsed(this)) {   // heart rate: the sensor must be there before the Edge
            main.postDelayed(stop, lastAsked > 0 || !byHand ? GONE_MS : IDLE_MS);
        }
    }

    private boolean byHand;
    private volatile long lastAsked;

    @Override
    public void onCreate() {
        super.onCreate();
        running = this;
        cellular = new Cellular(this);
        cellular.start(this);
        try {
            server = new BatteryServer(this, this);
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
                .setContentText(heartWanted(this) ? Screens.READY : watchUsed(this) ? Screens.FOR_WATCH : Screens.SHARING)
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
        Routes.surfaces(this);
        if (System.currentTimeMillis() - lastClean > 60 * 60 * 1000) {
            lastClean = System.currentTimeMillis();
            Routes.watch(this).clean();
        }
        followHeart();
        plan();
        return START_STICKY;
    }

    @Override
    public void onDestroy() {
        main.removeCallbacks(stop);
        if (server != null) {
            server.close();
        }
        cellular.stop();
        if (heart != null) {
            heart.stop();
            heart = null;
        }
        running = null;
        super.onDestroy();
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    // ---- BatteryServer.Source, called on the server's thread
    private static Intent battery(Context c) {
        return c.getApplicationContext().registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
    }

    @Override
    public int percent() {
        return percent(this);
    }

    /** 0..100, -1 = unknown. */
    static int percent(Context c) {
        Intent b = battery(c);
        int level = b != null ? b.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) : -1;
        int scale = b != null ? b.getIntExtra(BatteryManager.EXTRA_SCALE, -1) : -1;
        return level >= 0 && scale > 0 ? Math.min(100, Math.round(level * 100f / scale)) : -1;
    }

    @Override
    public boolean charging() {
        Intent b = battery(this);
        int st = b != null ? b.getIntExtra(BatteryManager.EXTRA_STATUS, -1) : -1;
        return st == BatteryManager.BATTERY_STATUS_CHARGING || st == BatteryManager.BATTERY_STATUS_FULL;
    }

    @Override
    public int signal() {
        return cellular.level();
    }

    @Override
    public String network() {
        return cellular.network();
    }

    @Override
    public int routesVersion() {
        return Routes.used(this) ? Routes.store(this).reply(RouteStore.LIMIT, true, Routes.now()).body.hashCode() & 0x7fffffff : -1;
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
        alive();
    }

    @Override
    public RouteStore.Reply routes(int limit) {
        return Routes.store(this).reply(limit, Routes.used(this), Routes.now());
    }

    @Override
    public void tookRoutes(RouteStore.Reply reply) {
        long now = System.currentTimeMillis();
        lastAsked = now;
        Store.prefs(this).edit().putLong("asked", now).apply();
        boolean news = false;
        for (RouteStore.Route r : reply.routes) {
            news |= !r.taken;
        }
        Routes.store(this).taken(reply);
        if (news || now - lastRoutesLog > 10 * 60 * 1000) {
            lastRoutesLog = now;
            Store.log(this, "Edge took " + reply.routes.size() + (reply.routes.size() == 1 ? " route" : " routes"));
        }
        Routes.surfaces(this);       // the phone may be online again
        alive();
    }

    // ---- BatteryServer.Courses, the same thread
    @Override
    public String list(String have) {
        SharedPreferences.Editor e = Store.prefs(this).edit().putBoolean("watch", true).putLong("watchAsked", System.currentTimeMillis());
        if (have != null) {
            e.putString("watchHas", have);
            Store.log(this, "Watch has " + (have.length() == 0 ? 0 : have.split(",").length) + " courses");
        } else if (System.currentTimeMillis() - lastWatchLog > 60 * 60 * 1000) {   // it looks every 5 min: not a line each time
            lastWatchLog = System.currentTimeMillis();
            Store.log(this, "Watch asked for the courses");
        }
        e.apply();
        lastAsked = System.currentTimeMillis();
        alive();
        return Routes.watch(this).list(Routes.used(this));
    }

    @Override
    public byte[] file(String key) {
        byte[] fit = Routes.watch(this).file(key);
        Store.log(this, fit != null ? "Watch loads a course, " + (fit.length + 512) / 1024 + " KB" : "Watch asked for a course that is gone");
        return fit;
    }

    /** Somebody asks: the time to stop starts again. */
    private void alive() {
        main.post(new Runnable() {
            @Override
            public void run() {
                plan();
            }
        });
    }
}
