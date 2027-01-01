package io.github.drucewihlis.edgephone;

import android.bluetooth.BluetoothAdapter;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.os.Handler;
import android.os.Looper;
import android.os.PowerManager;
import android.os.SystemClock;

/**
 * Heart rate of the watch -> this phone -> the Edge. The strap is there all the time, as a real one: the Edge looks for its sensors only for a
 * while after it is switched on. The watch is asked only while the Edge listens. Main thread only. docs/phone-app.md.
 */
final class HeartLink implements HeartStrap.Listener, WatchHeart.Listener {
    static final String ADVERTISE = "android.permission.BLUETOOTH_ADVERTISE";
    /** The watch sends a number when it has a new one: gaps of 13 s were seen at rest. Older than this is not sent on. */
    private static final long FRESH_MS = 30000;
    private static final long LOOK_AGAIN_MS = 60000, LONGEST_RIDE_MS = 24 * 60 * 60 * 1000L;

    private final Context context;
    private final HeartStrap strap;
    private final Handler main = new Handler(Looper.getMainLooper());
    private final PowerManager.WakeLock awake;
    private WatchHeart watch;            // null = nobody listens
    private boolean found;               // a paired watch
    private int bpm, count;              // the last reading; readings since the Edge began to listen
    private long readAt, lookedAt, gap;
    private final Runnable beat = new Runnable() {
        @Override
        public void run() {
            if (!found && SystemClock.elapsedRealtime() - lookedAt >= LOOK_AGAIN_MS) {
                look();
            }
            int now = bpm();
            if (now > 0) {               // nothing fresh: nothing is sent, the Edge must not record an old number
                strap.send(now);
            }
            main.postDelayed(this, 1000);
        }
    };
    private final BroadcastReceiver bluetooth = new BroadcastReceiver() {
        @Override
        public void onReceive(Context c, Intent i) {
            int state = i.getIntExtra(BluetoothAdapter.EXTRA_STATE, 0);
            if (state == BluetoothAdapter.STATE_OFF) {
                strap.stop();
                follow();
            } else if (state == BluetoothAdapter.STATE_ON) {
                strap.stop();
                strap.start();
            }
        }
    };

    HeartLink(Context context) {
        this.context = context;
        strap = new HeartStrap(context, this);
        awake = ((PowerManager) context.getSystemService(Context.POWER_SERVICE)).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "unfucked:heart");
        awake.setReferenceCounted(false);
    }

    void start() {
        context.registerReceiver(bluetooth, new IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED));
        strap.start();                   // Bluetooth off: the receiver starts it later
    }

    void stop() {
        context.unregisterReceiver(bluetooth);
        strap.stop();
        follow();
    }

    boolean listening() {
        return watch != null;
    }

    /** false while listening: the Edge is only remembered, it may not take the heart rate. */
    boolean confirmed() {
        return strap.confirmed();
    }

    /** What goes to the Edge now, 0 = nothing. */
    int bpm() {
        return readAt > 0 && SystemClock.elapsedRealtime() - readAt <= FRESH_MS ? bpm : 0;
    }

    /** The watch works exactly as long as somebody listens. */
    private void follow() {
        boolean wanted = !strap.listeners().isEmpty();
        if (wanted && watch == null) {
            watch = new WatchHeart(context, this);
            bpm = count = 0;
            readAt = gap = 0;
            look();
            awake.acquire(LONGEST_RIDE_MS);
            main.post(beat);
        } else if (!wanted && watch != null) {
            main.removeCallbacks(beat);
            watch.stop();
            watch = null;
            readAt = 0;
            if (awake.isHeld()) {
                awake.release();
            }
            Store.log(context, "heart rate: " + count + " readings, longest gap " + gap / 1000 + " s");
        }
    }

    private void look() {
        boolean first = lookedAt == 0 || found;
        lookedAt = SystemClock.elapsedRealtime();
        found = watch.start();
        if (!found && first) {
            Store.log(context, "ERROR: no paired Garmin watch");
        }
    }

    @Override
    public void strap(String what) {
        Store.log(context, what);
        follow();
    }

    @Override
    public void changed() {
        follow();
    }

    @Override
    public void watch(String what) {
        Store.log(context, what);
    }

    @Override
    public void heart(int n) {
        long now = SystemClock.elapsedRealtime();
        bpm = n;
        if (n > 0) {
            gap = count > 0 ? Math.max(gap, now - readAt) : gap;
            count++;
            readAt = now;
        }
    }
}
