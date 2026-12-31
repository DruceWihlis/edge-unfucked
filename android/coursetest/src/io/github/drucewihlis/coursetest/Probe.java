package io.github.drucewihlis.coursetest;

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

/** Connects, asks on each channel for the file service, stays 5 s if it gets it, gives it back. Main thread only. */
final class Probe extends BluetoothGattCallback {
    enum Result { OPEN, IN_USE, NO }

    interface Listener {
        void say(String what);
        void done(Result r);
    }

    private static final String BASE = "-667b-11e3-949a-0800200c9a66";
    private static final UUID SERVICE = UUID.fromString("6a4e2800" + BASE), NOTIFY = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb");
    private static final long CONNECT_MS = 30000, REPLY_MS = 5000, STAY_MS = 5000, GOODBYE_MS = 1000;

    private final Listener listener;
    private final Handler main = new Handler(Looper.getMainLooper());
    private final List<BluetoothGattCharacteristic[]> doors = new ArrayList<BluetoothGattCharacteristic[]>();     // {answers, questions}
    private BluetoothGatt gatt;
    private int door, handle = -1, messages;
    private boolean inUse, over;
    private final Runnable tooLong = new Runnable() {
        @Override
        public void run() {
            if (doors.isEmpty()) {
                listener.say("no connection within 30 s");
                finish(Result.NO);
            } else {
                listener.say("channel " + name(doors.get(door)[0]) + ": no answer");
                next();
            }
        }
    };
    private final Runnable leave = new Runnable() {
        @Override
        public void run() {
            listener.say("stayed 5 s, " + messages + " messages came for me. Giving it back");
            finish(Result.OPEN);
        }
    };

    Probe(Listener listener) {
        this.listener = listener;
    }

    void start(Context c, BluetoothDevice d) {
        listener.say("---- " + d.getName());
        main.postDelayed(tooLong, CONNECT_MS);
        gatt = d.connectGatt(c, false, this, BluetoothDevice.TRANSPORT_LE);
        if (gatt == null) {
            finish(Result.NO);
        }
    }

    /** Also when the screen is closed in the middle: our own handle is given back, nothing else is touched. */
    void finish(final Result r) {
        if (over) {
            return;
        }
        over = true;
        main.removeCallbacks(tooLong);
        main.removeCallbacks(leave);
        final BluetoothGatt g = gatt;
        if (g != null && handle > 0) {
            boolean sent = write(g, doors.get(door)[1], Door.leave(handle));
            listener.say(sent ? "given back" : "ERROR: could not give it back, switch Bluetooth off and on");
        }
        main.postDelayed(new Runnable() {
            @Override
            public void run() {
                if (g != null) {
                    g.close();     // only our side. Notifications are not switched off: Garmin Connect may use the same channel
                }
                listener.done(r);
            }
        }, handle > 0 ? GOODBYE_MS : 0);
    }

    @Override
    public void onConnectionStateChange(final BluetoothGatt g, final int status, final int state) {
        main.post(new Runnable() {
            @Override
            public void run() {
                if (over) {
                    return;
                }
                if (state == BluetoothProfile.STATE_CONNECTED) {
                    listener.say("connected");
                    if (!g.discoverServices()) {
                        listener.say("ERROR: cannot look for services");
                        finish(Result.NO);
                    }
                } else if (state == BluetoothProfile.STATE_DISCONNECTED) {
                    listener.say("connection lost, status " + status);
                    handle = -1;
                    finish(Result.NO);
                }
            }
        });
    }

    @Override
    public void onServicesDiscovered(final BluetoothGatt g, final int status) {
        main.post(new Runnable() {
            @Override
            public void run() {
                if (over || !doors.isEmpty()) {
                    return;
                }
                BluetoothGattService s = g.getService(SERVICE);
                for (int i = 4; s != null && i >= 0; i--) {     // the last one first: Garmin Connect is likely to have the first
                    BluetoothGattCharacteristic in = s.getCharacteristic(UUID.fromString("6a4e281" + i + BASE));
                    BluetoothGattCharacteristic out = s.getCharacteristic(UUID.fromString("6a4e282" + i + BASE));
                    if (in != null && out != null) {
                        doors.add(new BluetoothGattCharacteristic[] {in, out});
                    }
                }
                listener.say(doors.size() + " channels, status " + status);
                if (doors.isEmpty()) {
                    finish(Result.NO);
                } else {
                    ask();
                }
            }
        });
    }

    private void ask() {
        BluetoothGattCharacteristic in = doors.get(door)[0];
        BluetoothGattDescriptor x = in.getDescriptor(NOTIFY);
        main.removeCallbacks(tooLong);
        main.postDelayed(tooLong, REPLY_MS);
        if (x == null || !gatt.setCharacteristicNotification(in, true)) {
            listener.say("channel " + name(in) + ": cannot listen");
            return;                                              // tooLong goes on with the next one
        }
        x.setValue(BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE);
        if (!gatt.writeDescriptor(x)) {
            listener.say("channel " + name(in) + ": busy");
        }
    }

    private void next() {
        main.removeCallbacks(tooLong);
        if (++door < doors.size()) {
            ask();
        } else {
            door = doors.size() - 1;
            finish(inUse ? Result.IN_USE : Result.NO);
        }
    }

    @Override
    public void onDescriptorWrite(final BluetoothGatt g, final BluetoothGattDescriptor x, final int status) {
        main.post(new Runnable() {
            @Override
            public void run() {
                if (over || handle > 0 || x.getCharacteristic() != doors.get(door)[0]) {
                    return;
                }
                if (status != BluetoothGatt.GATT_SUCCESS || !write(g, doors.get(door)[1], Door.ask())) {
                    listener.say("channel " + name(doors.get(door)[0]) + ": ERROR, status " + status);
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
    public void onCharacteristicChanged(BluetoothGatt g, final BluetoothGattCharacteristic c) {
        byte[] now = c.getValue();
        if (now == null) {
            return;
        }
        final byte[] b = now.clone();     // the next message overwrites it
        main.post(new Runnable() {
            @Override
            public void run() {
                if (!over) {
                    got(c, b);
                }
            }
        });
    }

    /** Contents are never written down: they may be Garmin Connect's, and the first one to us has the serial number of the device. */
    private void got(BluetoothGattCharacteristic from, byte[] b) {
        String other = Door.foreign(b);
        if (other != null) {
            listener.say(other);
            return;
        }
        int status = Door.status(b);
        if (status == Door.NO_REPLY) {
            if (handle > 0 && b.length > 0 && (b[0] & 0xff) == handle && from == doors.get(door)[0]) {
                messages++;
            }
            return;
        }
        if (handle > 0) {
            return;
        }
        if (status == Door.OK && Door.handle(b) > 0) {     // also a late one of the channel before: it must be given back where it came from
            for (int i = 0; i < doors.size(); i++) {
                door = doors.get(i)[0] == from ? i : door;
            }
            handle = Door.handle(b);
            main.removeCallbacks(tooLong);
            listener.say("channel " + name(from) + ": OPEN, the file service is mine for 5 s");
            main.postDelayed(leave, STAY_MS);
        } else if (from == doors.get(door)[0]) {
            inUse |= status == Door.IN_USE;
            listener.say("channel " + name(from) + (status == Door.IN_USE ? ": in use by another app" : ": no, status " + status));
            next();
        }
    }

    private static String name(BluetoothGattCharacteristic c) {
        return c.getUuid().toString().substring(4, 8);
    }
}
