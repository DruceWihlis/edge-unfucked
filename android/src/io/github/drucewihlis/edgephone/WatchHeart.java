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
 * there. It never closes or switches off anything it has not opened itself. Only the test app uses it so far: docs/research/watch-heart-rate.md.
 */
final class WatchHeart extends BluetoothGattCallback {
    interface Listener {
        void watch(String what);     // one line for the diary
        void heart(int bpm);         // 0 = the watch is there but has none
    }

    private static final String BASE = "-667b-11e3-949a-0800200c9a66";
    private static final UUID SERVICE = UUID.fromString("6a4e2800" + BASE), NOTIFY = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb");
    private static final long REPLY_MS = 5000, AGAIN_MS = 30000;

    private final Context context;
    private final Listener listener;
    private final Handler main = new Handler(Looper.getMainLooper());
    private final List<BluetoothGattCharacteristic[]> doors = new ArrayList<BluetoothGattCharacteristic[]>();     // {answers, questions}
    private BluetoothGatt gatt;
    private int door, handle = -1, shown;
    private boolean closing;
    private final Runnable noReply = new Runnable() {
        @Override
        public void run() {
            listener.watch("channel " + door + ": no answer");
            nextDoor();
        }
    };
    private final Runnable again = new Runnable() {
        @Override
        public void run() {
            if (gatt != null) {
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
                if (n.startsWith("epix") || n.startsWith("fenix") || n.startsWith("f\u0113nix") || n.startsWith("forerunner")) {
                    return d;
                }
            }
        }
        return null;
    }

    boolean start() {
        BluetoothDevice d = find();
        if (d == null) {
            listener.watch("ERROR: no paired watch");
            return false;
        }
        closing = false;
        shown = 0;
        listener.watch("watch: " + d.getName() + ", connecting");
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
        boolean asked = handle > 0 && door < doors.size() && write(g, doors.get(door)[1], MultiLink.close(handle));
        handle = -1;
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
                if (state == BluetoothProfile.STATE_CONNECTED) {
                    listener.watch("watch: connected");
                    if (!g.discoverServices()) {
                        listener.watch("ERROR: cannot look for services");
                    }
                } else {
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
                listener.watch(s == null ? "ERROR: the watch does not offer Multi-Link, status " + status : "Multi-Link found, channels: " + doors.size());
                door = 0;
                if (!doors.isEmpty()) {
                    ask();
                }
            }
        });
    }

    private void ask() {
        if (door >= doors.size()) {
            listener.watch("no channel gave the heart rate, trying again in 30 s");
            main.removeCallbacks(again);
            main.postDelayed(again, AGAIN_MS);
            return;
        }
        BluetoothGattCharacteristic in = doors.get(door)[0];
        BluetoothGattDescriptor x = in.getDescriptor(NOTIFY);
        main.removeCallbacks(noReply);
        main.postDelayed(noReply, REPLY_MS);
        if (!gatt.setCharacteristicNotification(in, true) || x == null) {
            listener.watch("channel " + name(in) + ": cannot listen");
            return;                                              // noReply goes on with the next one
        }
        x.setValue(BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE);
        if (!gatt.writeDescriptor(x)) {
            listener.watch("channel " + name(in) + ": busy");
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
                listener.watch("channel " + name(doors.get(door)[0]) + (sent ? ": asked for the heart rate" : ": ERROR, status " + status));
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
                if (g == gatt && door < doors.size() && c.getUuid().equals(doors.get(door)[0].getUuid())) {
                    got(b);
                }
            }
        });
    }

    /** Messages for Garmin Connect may come by here as well: they have another id or handle and are neither used nor written down. */
    private void got(byte[] b) {
        int status = MultiLink.status(b);
        if (status != MultiLink.NO_REPLY) {
            main.removeCallbacks(noReply);
            handle = MultiLink.handle(b);
            listener.watch("answer " + MultiLink.hex(b) + (handle > 0 ? ": YES" : status == MultiLink.IN_USE ? ": in use by another channel" : ": no"));
            if (handle <= 0) {
                nextDoor();
            }
            return;
        }
        int bpm = MultiLink.bpm(b, handle);
        if (bpm >= 0) {
            if (shown++ < 3) {
                listener.watch("reading " + MultiLink.hex(b));
            }
            listener.heart(bpm);
        }
    }

    private static String name(BluetoothGattCharacteristic c) {
        return c.getUuid().toString().substring(4, 8);
    }
}
