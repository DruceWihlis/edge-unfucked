package io.github.drucewihlis.coursetest;

import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;
import android.bluetooth.BluetoothGattCallback;
import android.bluetooth.BluetoothGattCharacteristic;
import android.bluetooth.BluetoothGattDescriptor;
import android.bluetooth.BluetoothGattService;
import android.bluetooth.BluetoothProfile;
import android.content.Context;
import java.io.IOException;
import java.util.UUID;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;

/** The connection, blocking, for one worker thread. The callbacks only put what came into queues. */
final class Ble extends BluetoothGattCallback implements Files.Link {
    interface Log {
        void say(String what);
        void progress(String what);
    }

    private static final class In {
        final BluetoothGattCharacteristic from;
        final byte[] b;

        In(BluetoothGattCharacteristic from, byte[] b) {
            this.from = from;
            this.b = b;
        }
    }

    private static final String BASE = "-667b-11e3-949a-0800200c9a66";
    private static final UUID SERVICE = UUID.fromString("6a4e2800" + BASE), NOTIFY = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb");

    private final Log log;
    private final BlockingQueue<Integer> done = new LinkedBlockingQueue<Integer>();     // status of the last connect, search or write
    private final BlockingQueue<In> came = new LinkedBlockingQueue<In>();
    private BluetoothGatt gatt;
    private BluetoothGattCharacteristic in, out;
    private int handle = -1;
    private volatile boolean lost;

    Ble(Log log) {
        this.log = log;
    }

    void open(Context c, BluetoothDevice d) throws IOException {
        gatt = d.connectGatt(c, false, this, BluetoothDevice.TRANSPORT_LE);
        if (gatt == null) {
            throw new IOException("Bluetooth is off");
        }
        wait(30000, "connect");
        started(gatt.discoverServices(), "look for services");
        wait(30000, "look for services");
        BluetoothGattService s = gatt.getService(SERVICE);
        boolean inUse = false;
        for (int i = 4; s != null && i >= 0 && handle < 0; i--) {     // the last one first: Garmin Connect is likely to have the first
            in = s.getCharacteristic(UUID.fromString("6a4e281" + i + BASE));
            out = s.getCharacteristic(UUID.fromString("6a4e282" + i + BASE));
            BluetoothGattDescriptor x = in != null ? in.getDescriptor(NOTIFY) : null;
            if (out == null || x == null || !gatt.setCharacteristicNotification(in, true)) {
                continue;
            }
            x.setValue(BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE);
            started(gatt.writeDescriptor(x), "listen");
            wait(10000, "listen");
            put(Door.ask());
            int status = Door.NO_REPLY;
            for (long end = System.nanoTime() + 5000000000L; status == Door.NO_REPLY && System.nanoTime() < end; ) {
                In m = take((end - System.nanoTime()) / 1000000);
                if (m != null && m.from == in) {
                    status = Door.status(m.b);
                    if (status == Door.OK) {
                        handle = Door.handle(m.b);
                        if (Door.reliable(m.b)) {
                            throw new IOException("the watch wants the reliable variant");
                        }
                    }
                }
            }
            inUse |= status == Door.IN_USE;
            say("channel 281" + i + ": " + (handle > 0 ? "open" : status == Door.IN_USE ? "in use by another app" : "no, " + status));
        }
        if (handle < 0) {
            throw new IOException(inUse ? "IN USE: Garmin Connect holds the files" : "no file service");
        }
    }

    /** Gives our own handle back. Notifications are not switched off: Garmin Connect may use the same channel. */
    void close() {
        if (gatt == null) {
            return;
        }
        try {
            if (handle > 0 && !lost) {
                put(Door.leave(handle));
                Thread.sleep(500);
                say("given back");
            }
        } catch (IOException e) {
            say("could not give it back: " + e.getMessage());
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
        gatt.close();
    }

    @Override
    public void write(byte[] piece) throws IOException {
        put(Wire.join(new byte[] {(byte) handle}, piece));
    }

    @Override
    public byte[] read(long ms) throws IOException {
        In m = take(ms);
        return m != null && m.from == in && m.b.length > 1 && (m.b[0] & 0xff) == handle ? java.util.Arrays.copyOfRange(m.b, 1, m.b.length) : null;
    }

    @Override
    public void say(String what) {
        log.say(what);
    }

    @Override
    public void progress(String what) {
        log.progress(what);
    }

    private In take(long ms) throws IOException {
        try {
            In m = came.poll(Math.max(1, Math.min(ms, 1000)), TimeUnit.MILLISECONDS);
            if (m == null && lost) {
                throw new IOException("connection lost");
            }
            String other = m != null ? Door.foreign(m.b) : null;
            if (other != null) {
                say(other);
            }
            if (m != null && m.from == in && handle > 0 && m.b.length >= 13 && m.b[0] == 0 && m.b[1] == 3 && (m.b[12] & 0xff) == handle && other == null) {
                handle = -1;
                throw new IOException("the watch closed the file service");
            }
            return m;
        } catch (InterruptedException e) {
            throw new IOException("stopped");
        }
    }

    private void put(byte[] what) throws IOException {
        out.setWriteType((out.getProperties() & BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE) != 0
                ? BluetoothGattCharacteristic.WRITE_TYPE_NO_RESPONSE : BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT);
        out.setValue(what);
        started(gatt.writeCharacteristic(out), "write");
        wait(10000, "write");
    }

    private void started(boolean ok, String what) throws IOException {
        if (!ok) {
            throw new IOException("cannot " + what);
        }
    }

    private void wait(long ms, String what) throws IOException {
        try {
            Integer status = done.poll(ms, TimeUnit.MILLISECONDS);
            if (status == null || status != 0 || lost) {
                throw new IOException(what + (status == null ? ": no answer" : ": failed, status " + status));
            }
        } catch (InterruptedException e) {
            throw new IOException("stopped");
        }
    }

    @Override
    public void onConnectionStateChange(BluetoothGatt g, int status, int state) {
        if (state == BluetoothProfile.STATE_CONNECTED) {
            done.add(status);
        } else if (state == BluetoothProfile.STATE_DISCONNECTED) {
            lost = true;
            done.add(status != 0 ? status : -1);
        }
    }

    @Override
    public void onServicesDiscovered(BluetoothGatt g, int status) {
        done.add(status);
    }

    @Override
    public void onDescriptorWrite(BluetoothGatt g, BluetoothGattDescriptor x, int status) {
        done.add(status);
    }

    @Override
    public void onCharacteristicWrite(BluetoothGatt g, BluetoothGattCharacteristic c, int status) {
        done.add(status);
    }

    @Override
    public void onCharacteristicChanged(BluetoothGatt g, BluetoothGattCharacteristic c) {
        byte[] b = c.getValue();
        if (b != null) {
            came.add(new In(c, b.clone()));     // the next message overwrites it
        }
    }
}
