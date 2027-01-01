package io.github.drucewihlis.edgephone;

import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;
import android.bluetooth.BluetoothGattCallback;
import android.bluetooth.BluetoothGattCharacteristic;
import android.bluetooth.BluetoothGattDescriptor;
import android.bluetooth.BluetoothGattService;
import android.bluetooth.BluetoothProfile;
import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/**
 * Asks a paired Garmin watch for its live heart rate, next to Garmin Connect on the same phone. Main thread only; the listener is called
 * there. It never closes or switches off anything it has not opened itself. How it was found out: docs/research/watch-heart-rate.md.
 */
final class WatchHeart extends BluetoothGattCallback {
    interface Listener {
        void watch(String what);     // one line for the diary
        void heart(int bpm);         // 0 = the watch is there but has none
    }

    private static final String BASE = "-667b-11e3-949a-0800200c9a66";
    private static final UUID SERVICE = UUID.fromString("6a4e2800" + BASE), NOTIFY = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb");
    private static final String[] WATCHES = {"epix", "fenix", "f\u0113nix", "forerunner", "venu", "v\u00edvoactive", "vivoactive", "instinct",
            "enduro", "marq", "tactix", "quatix", "descent"};     // tried with an Epix Gen 2 only
    private static final long REPLY_MS = 5000, AGAIN_MS = 30000, SILENT_MS = 60000;

    private final Context context;
    private final Listener listener;
    private final Handler main = new Handler(Looper.getMainLooper());
    private final List<BluetoothGattCharacteristic[]> doors = new ArrayList<BluetoothGattCharacteristic[]>();     // {answers, questions}
    private BluetoothGatt gatt;
    private int door, handle = -1;
    private UUID stream;          // where the readings of this handle come
    private BluetoothGattCharacteristic streamOut;     // and where to say that they are not wanted any more
    private boolean closing;
    private boolean quiet;        // the diary has seen one round of questions, the next ones say nothing new
    private final Runnable noReply = new Runnable() {
        @Override
        public void run() {
            say("channel " + name(doors.get(door)[0]) + ": no answer");
            nextDoor();
        }
    };
    /** Nothing came for a while (Garmin Connect may have closed the channel) or nobody gave it: ask again. */
    private final Runnable again = new Runnable() {
        @Override
        public void run() {
            if (gatt != null && !doors.isEmpty()) {
                door = 0;
                ask();
            }
        }
    };

    WatchHeart(Context context, Listener listener) {
        this.context = context;
        this.listener = listener;
    }

    /** The paired watch, null = none. An Edge speaks the same protocol, so only names of watches count. */
    static BluetoothDevice find() {
        BluetoothAdapter a = BluetoothAdapter.getDefaultAdapter();
        if (a != null && a.getBondedDevices() != null) {
            for (BluetoothDevice d : a.getBondedDevices()) {
                String n = d.getName() != null ? d.getName().toLowerCase(java.util.Locale.ROOT) : "";
                for (String w : WATCHES) {
                    if (n.startsWith(w)) {
                        return d;
                    }
                }
            }
        }
        return null;
    }

    boolean start() {
        BluetoothDevice d = find();
        if (d == null) {
            return false;
        }
        closing = false;
        quiet = false;
        // autoConnect: also waits for a watch that is out of reach and comes back to it
        gatt = d.connectGatt(context, true, this, BluetoothDevice.TRANSPORT_LE);
        return gatt != null;
    }

    void stop() {
        main.removeCallbacks(noReply);
        main.removeCallbacks(again);
        final BluetoothGatt g = gatt;
        gatt = null;
        if (g == null) {
            return;
        }
        closing = true;
        boolean asked = handle > 0 && write(g, streamOut, MultiLink.close(handle));
        handle = -1;
        doors.clear();
        main.postDelayed(new Runnable() {     // let the goodbye go out first
            @Override
            public void run() {
                g.close();                    // only our side: Garmin Connect keeps its connection
            }
        }, asked ? 500 : 0);
    }

    // ---- step by step: connect, look for the service, open a channel, ask

    @Override
    public void onConnectionStateChange(final BluetoothGatt g, final int status, final int state) {
        main.post(new Runnable() {
            @Override
            public void run() {
                if (g != gatt) {
                    return;
                }
                main.removeCallbacks(noReply);
                main.removeCallbacks(again);
                handle = -1;
                doors.clear();
                quiet = false;
                if (state == BluetoothProfile.STATE_CONNECTED) {
                    listener.watch("watch: connected");
                    if (!g.discoverServices()) {
                        listener.watch("ERROR: cannot look for services");
                    }
                } else {
                    listener.heart(0);     // at once, not when the last number gets old
                    listener.watch("watch: gone, status " + status);
                }
            }
        });
    }

    @Override
    public void onServicesDiscovered(final BluetoothGatt g, final int status) {
        main.post(new Runnable() {
            @Override
            public void run() {
                if (g != gatt) {
                    return;
                }
                doors.clear();
                BluetoothGattService s = g.getService(SERVICE);
                for (int i = 4; s != null && i >= 0; i--) {     // the last one first: Garmin Connect is likely to have the first
                    BluetoothGattCharacteristic in = s.getCharacteristic(UUID.fromString("6a4e281" + i + BASE));
                    BluetoothGattCharacteristic out = s.getCharacteristic(UUID.fromString("6a4e282" + i + BASE));
                    if (in != null && out != null) {
                        doors.add(new BluetoothGattCharacteristic[] {in, out});
                    }
                }
                if (doors.isEmpty()) {
                    listener.watch("ERROR: this watch does not offer its heart rate, status " + status);
                }
                door = 0;
                if (!doors.isEmpty()) {
                    ask();
                }
            }
        });
    }

    private void ask() {
        if (door >= doors.size()) {
            say("no heart rate from the watch, trying again");
            quiet = true;
            later(AGAIN_MS);
            return;
        }
        BluetoothGattCharacteristic in = doors.get(door)[0];
        BluetoothGattDescriptor x = in.getDescriptor(NOTIFY);
        main.removeCallbacks(noReply);
        main.postDelayed(noReply, REPLY_MS);
        if (!gatt.setCharacteristicNotification(in, true) || x == null) {
            say("channel " + name(in) + ": cannot listen");
            return;                                              // noReply goes on with the next one
        }
        x.setValue(BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE);
        if (!gatt.writeDescriptor(x)) {
            say("channel " + name(in) + ": busy");
        }
    }

    private void nextDoor() {
        main.removeCallbacks(noReply);
        door++;
        ask();
    }

    @Override
    public void onDescriptorWrite(final BluetoothGatt g, final BluetoothGattDescriptor x, final int status) {
        main.post(new Runnable() {
            @Override
            public void run() {
                if (g != gatt || door >= doors.size() || x.getCharacteristic() != doors.get(door)[0]) {
                    return;
                }
                boolean sent = status == BluetoothGatt.GATT_SUCCESS && write(g, doors.get(door)[1], MultiLink.register());
                if (!sent) {
                    say("channel " + name(doors.get(door)[0]) + ": ERROR, status " + status);
                }
            }
        });
    }

    private static boolean write(BluetoothGatt g, BluetoothGattCharacteristic c, byte[] what) {
        c.setWriteType((c.getProperties() & BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE) != 0
                ? BluetoothGattCharacteristic.WRITE_TYPE_NO_RESPONSE : BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT);
        c.setValue(what);
        return g.writeCharacteristic(c);
    }

    @Override
    public void onCharacteristicChanged(final BluetoothGatt g, final BluetoothGattCharacteristic c) {
        byte[] now = c.getValue();
        if (now == null || closing) {
            return;
        }
        final byte[] b = now.clone();     // the next message overwrites it
        main.post(new Runnable() {
            @Override
            public void run() {
                if (g == gatt && !closing) {
                    got(c.getUuid(), b);
                }
            }
        });
    }

    /** Messages for Garmin Connect may come by here as well: they have another id or handle and are neither used nor written down. */
    private void got(UUID from, byte[] b) {
        int status = MultiLink.status(b);
        if (status != MultiLink.NO_REPLY) {
            if (door >= doors.size() || !from.equals(doors.get(door)[0].getUuid())) {
                return;                                          // too late, another channel is asked by now
            }
            main.removeCallbacks(noReply);
            int h = MultiLink.handle(b);
            if (h > 0) {                                         // else an older handle may still be good
                handle = h;
                stream = from;
                streamOut = doors.get(door)[1];
                say("watch: heart rate on channel " + name(doors.get(door)[0]));
                later(SILENT_MS);
            } else {
                say("channel " + name(doors.get(door)[0]) + (status == MultiLink.IN_USE ? ": in use" : ": no, status " + status));
                nextDoor();
            }
            return;
        }
        int bpm = from.equals(stream) ? MultiLink.bpm(b, handle) : -1;
        if (bpm >= 0) {
            quiet = true;                                        // it works: asking again later is routine
            later(SILENT_MS);
            listener.heart(bpm);
        }
    }

    private void later(long ms) {
        main.removeCallbacks(again);
        main.postDelayed(again, ms);
    }

    private void say(String what) {
        if (!quiet) {
            listener.watch(what);
        }
    }

    private static String name(BluetoothGattCharacteristic c) {
        return c.getUuid().toString().substring(4, 8);
    }
}
