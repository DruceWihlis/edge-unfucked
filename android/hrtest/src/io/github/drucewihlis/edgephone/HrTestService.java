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

/** Sends a made-up heart rate once a second. Stops by itself, so it cannot end up in a real ride days later. */
public final class HrTestService extends Service implements HeartStrap.Listener {
    static final int BPM = 111;
    private static final long LASTS_MS = 3 * 60 * 60 * 1000L;

    static HrTestService running;     // main thread only

    private final Handler main = new Handler(Looper.getMainLooper());
    private HeartStrap strap;
    private PowerManager.WakeLock awake;
    private final Runnable beat = new Runnable() {
        @Override
        public void run() {
            strap.send(BPM);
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
            } else if (state == BluetoothAdapter.STATE_ON) {
                strap("Bluetooth on");
                strap.stop();
                strap.start();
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
        Notification n = Api.quietNotification(this, "test", "Test is running")
                .setSmallIcon(android.R.drawable.stat_sys_data_bluetooth)
                .setContentTitle("Fake heart rate is ON")
                .setContentText("Tap to stop it before a real ride")
                .setContentIntent(PendingIntent.getActivity(this, 0, new Intent(this, HrTestActivity.class), PendingIntent.FLAG_IMMUTABLE))
                .setOngoing(true).build();
        try {
            startForeground(1, n);
            strap("---- started");
            if (!strap.start()) {
                stopSelf();
                return START_NOT_STICKY;
            }
        } catch (RuntimeException e) {     // a permission was taken away
            strap("ERROR: " + e);
            stopSelf();
            return START_NOT_STICKY;
        }
        running = this;
        registerReceiver(bluetooth, new IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED));
        awake = ((PowerManager) getSystemService(POWER_SERVICE)).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "hrtest:beat");
        awake.acquire(LASTS_MS);
        main.post(beat);
        main.postDelayed(end, LASTS_MS);
        return START_NOT_STICKY;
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
        strap.stop();
        strap("stopped");
        super.onDestroy();
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }
}
