package io.github.drucewihlis.edgephone;

import android.app.Notification;
import android.app.PendingIntent;
import android.app.Service;
import android.bluetooth.BluetoothAdapter;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.os.PowerManager;

/** Sends the heart rate of the watch, or a made-up one, to the Edge once a second. Stops by itself, so it cannot end up in a real ride days later. */
public final class HrTestService extends Service implements HeartStrap.Listener, WatchHeart.Listener {
    static final String FROM_WATCH = "watch";
    static final int BPM = 111;
    private static final long LASTS_MS = 3 * 60 * 60 * 1000L, FRESH_MS = 10000, REPORT_MS = 60000;

    static HrTestService running;     // main thread only

    private final Handler main = new Handler(Looper.getMainLooper());
    private HeartStrap strap;
    private PowerManager.WakeLock awake;
    private WatchHeart watch;            // null = made-up
    private int bpm, count, low, high;   // the last reading; since the last report: how many, from, to
    private long readAt, reportAt, gap;
    private final Runnable beat = new Runnable() {
        @Override
        public void run() {
            int now = current();
            if (now > 0) {                // nothing fresh: nothing is sent, the Edge must not record an old number
                strap.send(now);
            }
            report();
            main.postDelayed(this, 1000);
        }
    };
    private final Runnable end = new Runnable() {
        @Override
        public void run() {
            strap("3 hours are over");
            stopSelf();
        }
    };
    private final BroadcastReceiver bluetooth = new BroadcastReceiver() {
        @Override
        public void onReceive(Context c, Intent i) {
            int state = i.getIntExtra(BluetoothAdapter.EXTRA_STATE, 0);
            if (state == BluetoothAdapter.STATE_OFF) {
                strap("Bluetooth off");
                strap.stop();
                if (watch != null) {
                    watch.stop();
                }
            } else if (state == BluetoothAdapter.STATE_ON) {
                strap("Bluetooth on");
                strap.stop();
                strap.start();
                if (watch != null) {
                    watch.stop();
                    watch.start();
                }
            }
        }
    };

    @Override
    public void onCreate() {
        super.onCreate();
        strap = new HeartStrap(this, this);
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int id) {
        if (running != null) {
            return START_NOT_STICKY;
        }
        boolean real = intent != null && intent.getBooleanExtra(FROM_WATCH, false);
        Notification n = Api.quietNotification(this, "test", "Test is running")
                .setSmallIcon(android.R.drawable.stat_sys_data_bluetooth)
                .setContentTitle(real ? "Heart rate from the watch" : "Fake heart rate is ON")
                .setContentText(real ? "Test, stops after 3 hours" : "Tap to stop it before a real ride")
                .setContentIntent(PendingIntent.getActivity(this, 0, new Intent(this, HrTestActivity.class), PendingIntent.FLAG_IMMUTABLE))
                .setOngoing(true).build();
        try {
            startForeground(1, n);
            strap("---- version " + HrTestActivity.VERSION + " started, " + (real ? "watch" : "fake " + BPM));
            if (!strap.start()) {
                stopSelf();
                return START_NOT_STICKY;
            }
            if (real) {
                watch = new WatchHeart(this, this);
                if (!watch.start()) {
                    stopSelf();
                    return START_NOT_STICKY;
                }
            }
        } catch (RuntimeException e) {     // a permission was taken away
            strap("ERROR: " + e);
            stopSelf();
            return START_NOT_STICKY;
        }
        running = this;
        reportAt = android.os.SystemClock.elapsedRealtime();
        registerReceiver(bluetooth, new IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED));
        awake = ((PowerManager) getSystemService(POWER_SERVICE)).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "hrtest:beat");
        awake.acquire(LASTS_MS);
        main.post(beat);
        main.postDelayed(end, LASTS_MS);
        return START_NOT_STICKY;
    }

    /** What goes to the Edge now, 0 = nothing. */
    int current() {
        return watch == null ? BPM : android.os.SystemClock.elapsedRealtime() - readAt <= FRESH_MS ? bpm : 0;
    }

    boolean real() {
        return watch != null;
    }

    @Override
    public void heart(int n) {
        long now = android.os.SystemClock.elapsedRealtime();
        gap = readAt > 0 ? Math.max(gap, now - readAt) : gap;
        readAt = now;
        bpm = n;
        if (n > 0) {
            low = count == 0 ? n : Math.min(low, n);
            high = count == 0 ? n : Math.max(high, n);
            count++;
        }
    }

    @Override
    public void watch(String what) {
        Store.log(this, what);
    }

    /** One line a minute: does the watch keep sending? */
    private void report() {
        long now = android.os.SystemClock.elapsedRealtime();
        if (watch != null && now - reportAt >= REPORT_MS) {
            strap("last minute: " + count + " readings" + (count > 0 ? ", " + low + "-" + high + " bpm" : "")
                    + ", longest gap " + Math.max(gap, readAt > 0 ? now - readAt : 0) / 1000 + " s, Edge " + (listeners().length() > 0 ? "listens" : "does not listen"));
            reportAt = now;
            count = 0;
            gap = 0;
        }
    }

    String listeners() {
        StringBuilder s = new StringBuilder();
        for (String name : strap.listeners()) {
            s.append(s.length() > 0 ? ", " : "").append(name);
        }
        return s.toString();
    }

    @Override
    public void strap(String what) {
        Store.log(this, what);
    }

    @Override
    public void onDestroy() {
        main.removeCallbacks(beat);
        main.removeCallbacks(end);
        if (running == this) {
            unregisterReceiver(bluetooth);
            running = null;
        }
        if (awake != null && awake.isHeld()) {
            awake.release();
        }
        if (watch != null) {
            watch.stop();
        }
        strap.stop();
        strap("stopped");
        super.onDestroy();
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }
}
