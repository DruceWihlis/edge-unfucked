package io.github.drucewihlis.edgephone;

import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;
import android.bluetooth.BluetoothGattCharacteristic;
import android.bluetooth.BluetoothGattDescriptor;
import android.bluetooth.BluetoothGattServer;
import android.bluetooth.BluetoothGattServerCallback;
import android.bluetooth.BluetoothGattService;
import android.bluetooth.BluetoothManager;
import android.bluetooth.BluetoothProfile;
import android.bluetooth.le.AdvertiseCallback;
import android.bluetooth.le.AdvertiseData;
import android.bluetooth.le.AdvertiseSettings;
import android.bluetooth.le.BluetoothLeAdvertiser;
import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.os.ParcelUuid;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Makes the phone a standard Bluetooth heart rate strap, so an Edge can pair it as a sensor and record it. Needs BLUETOOTH_CONNECT and
 * BLUETOOTH_ADVERTISE. Use it from the main thread; the listener is called there too.
 */
final class HeartStrap extends BluetoothGattServerCallback {
    interface Listener {
        void strap(String what);     // one line for the diary
        void changed();              // listeners() may be different now
    }

    private static final UUID HEART_RATE = uuid(0x180D), MEASUREMENT = uuid(0x2A37), LOCATION = uuid(0x2A38), NOTIFY = uuid(0x2902),
            INFO = uuid(0x180A), MAKER = uuid(0x2A29), MODEL = uuid(0x2A24), POWER = uuid(0x180F), LEVEL = uuid(0x2A19);

    private final Context context;
    private final Listener listener;
    private final Handler main = new Handler(Looper.getMainLooper());
    private final Map<String, BluetoothDevice> subscribed = new LinkedHashMap<String, BluetoothDevice>();     // main thread only
    private final Set<String> confirmed = new HashSet<String>();     // subscribed on this link, not only remembered; main thread only
    private final Set<String> reads = new HashSet<String>();         // what was read on this link, for the diary; main thread only
    private final LinkedList<BluetoothGattService> toAdd = new LinkedList<BluetoothGattService>();
    private volatile BluetoothGattServer server;
    private BluetoothLeAdvertiser advertiser;
    private BluetoothGattCharacteristic measurement;
    private boolean named;

    HeartStrap(Context context, Listener listener) {
        this.context = context;
        this.listener = listener;
    }

    private static UUID uuid(int n) {
        return UUID.fromString(String.format("0000%04x-0000-1000-8000-00805f9b34fb", n));
    }

    /** false = this phone cannot, or Bluetooth is off; the listener has got the reason. */
    boolean start() {
        BluetoothManager m = (BluetoothManager) context.getSystemService(Context.BLUETOOTH_SERVICE);
        BluetoothAdapter a = m != null ? m.getAdapter() : null;
        if (a == null || !a.isEnabled()) {
            listener.strap("ERROR: Bluetooth is off");
            return false;
        }
        advertiser = a.getBluetoothLeAdvertiser();
        server = advertiser != null ? m.openGattServer(context, this) : null;
        if (server == null) {
            advertiser = null;
            listener.strap("ERROR: this phone cannot act as a sensor");
            return false;
        }
        int read = BluetoothGattCharacteristic.PROPERTY_READ, mayRead = BluetoothGattCharacteristic.PERMISSION_READ;
        measurement = new BluetoothGattCharacteristic(MEASUREMENT, BluetoothGattCharacteristic.PROPERTY_NOTIFY, 0);
        measurement.addDescriptor(new BluetoothGattDescriptor(NOTIFY,
                BluetoothGattDescriptor.PERMISSION_READ | BluetoothGattDescriptor.PERMISSION_WRITE));
        BluetoothGattService heart = new BluetoothGattService(HEART_RATE, BluetoothGattService.SERVICE_TYPE_PRIMARY);
        heart.addCharacteristic(measurement);
        heart.addCharacteristic(new BluetoothGattCharacteristic(LOCATION, read, mayRead));
        BluetoothGattService info = new BluetoothGattService(INFO, BluetoothGattService.SERVICE_TYPE_PRIMARY);
        info.addCharacteristic(new BluetoothGattCharacteristic(MAKER, read, mayRead));
        info.addCharacteristic(new BluetoothGattCharacteristic(MODEL, read, mayRead));
        BluetoothGattService power = new BluetoothGattService(POWER, BluetoothGattService.SERVICE_TYPE_PRIMARY);
        power.addCharacteristic(new BluetoothGattCharacteristic(LEVEL, read, mayRead));
        toAdd.clear();
        toAdd.addAll(Arrays.asList(info, power, heart));
        next();
        return true;
    }

    void stop() {
        if (advertiser != null) {
            try {
                advertiser.stopAdvertising(advertising);
            } catch (RuntimeException e) {
                // Bluetooth was turned off
            }
        }
        if (server != null) {
            server.close();
        }
        advertiser = null;
        server = null;
        subscribed.clear();
        confirmed.clear();
        reads.clear();
    }

    /** Who gets the heart rate right now. */
    List<String> listeners() {
        List<String> names = new ArrayList<String>();
        for (BluetoothDevice d : subscribed.values()) {
            names.add(name(d));
        }
        return names;
    }

    /**
     * Did somebody subscribe on the link that is up now? false with listeners: they are only remembered. Android reports every link of a
     * paired Edge, also the one for Garmin Connect, so a remembered Edge may not take the heart rate at all.
     */
    boolean confirmed() {
        return !confirmed.isEmpty();
    }

    /** One reading to everybody who listens. Without a fresh reading do not call it: the Edge would record an old number as real. */
    void send(int bpm) {
        if (server == null) {
            return;
        }
        measurement.setValue(HeartRate.measurement(bpm));
        for (BluetoothDevice d : new ArrayList<BluetoothDevice>(subscribed.values())) {
            server.notifyCharacteristicChanged(d, measurement, false);
        }
    }

    // ---- setting up: Android adds one service at a time

    private void next() {
        BluetoothGattService s = toAdd.poll();
        if (s == null) {
            advertise(true);
        } else if (!server.addService(s)) {
            listener.strap("ERROR: service not added");
        }
    }

    @Override
    public void onServiceAdded(final int status, BluetoothGattService service) {
        main.post(new Runnable() {
            @Override
            public void run() {
                if (server != null) {
                    if (status != BluetoothGatt.GATT_SUCCESS) {
                        listener.strap("ERROR: service, status " + status);
                    }
                    next();
                }
            }
        });
    }

    /** The name of the phone helps to find it in the list of the Edge, but a long one does not fit. */
    private void advertise(boolean withName) {
        named = withName;
        AdvertiseSettings how = new AdvertiseSettings.Builder().setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_BALANCED)
                .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_HIGH).setConnectable(true).setTimeout(0).build();
        AdvertiseData what = new AdvertiseData.Builder().addServiceUuid(new ParcelUuid(HEART_RATE)).build();
        AdvertiseData more = new AdvertiseData.Builder().setIncludeDeviceName(withName).build();
        advertiser.startAdvertising(how, what, more, advertising);
    }

    private final AdvertiseCallback advertising = new AdvertiseCallback() {
        @Override
        public void onStartSuccess(AdvertiseSettings s) {
            say("heart rate sensor is on" + (named ? "" : ", without a name"));
        }

        @Override
        public void onStartFailure(final int error) {
            main.post(new Runnable() {
                @Override
                public void run() {
                    if (error == ADVERTISE_FAILED_DATA_TOO_LARGE && named && advertiser != null) {
                        advertise(false);
                    } else {
                        listener.strap("ERROR: not visible, code " + error);
                    }
                }
            });
        }
    };

    // ---- the other side; Android calls these on its own threads

    @Override
    public void onConnectionStateChange(final BluetoothDevice d, int status, final int state) {
        main.post(new Runnable() {
            @Override
            public void run() {
                if (server == null) {
                    return;
                }
                // also comes for devices linked to the phone for something else: only a subscription means "it listens"
                boolean here = state == BluetoothProfile.STATE_CONNECTED;
                if (!here) {
                    subscribed.remove(d.getAddress());
                    confirmed.remove(d.getAddress());
                    forget(d);
                    listener.changed();
                } else if (d.getBondState() == BluetoothDevice.BOND_BONDED && Store.prefs(context).getBoolean(key(d), false)) {
                    // a paired device subscribes once and expects us to remember it, also after a restart of the app
                    subscribed.put(d.getAddress(), d);
                    listener.strap("heart rate goes to " + name(d) + ", as before");
                }
            }
        });
    }

    @Override
    public void onCharacteristicReadRequest(BluetoothDevice d, int id, int offset, BluetoothGattCharacteristic c) {
        UUID u = c.getUuid();
        byte[] v = u.equals(LOCATION) ? new byte[] {2}     // the wrist
                : u.equals(LEVEL) ? new byte[] {100}
                : u.equals(MAKER) ? "Unf*cked".getBytes() : u.equals(MODEL) ? "Heart".getBytes() : null;
        answer(d, id, offset, v);
        read(d, u);
    }

    /** One line in the diary per link and value: it may show what a real sensor connection of the Edge looks like. */
    private void read(final BluetoothDevice d, final UUID what) {
        main.post(new Runnable() {
            @Override
            public void run() {
                if (server != null && reads.add(d.getAddress() + " " + what)) {
                    listener.strap(name(d) + " read " + what.toString().substring(4, 8));
                }
            }
        });
    }

    private void forget(BluetoothDevice d) {
        for (String r : new ArrayList<String>(reads)) {
            if (r.startsWith(d.getAddress())) {
                reads.remove(r);
            }
        }
    }

    @Override
    public void onDescriptorReadRequest(final BluetoothDevice d, final int id, final int offset, BluetoothGattDescriptor x) {
        main.post(new Runnable() {
            @Override
            public void run() {
                answer(d, id, offset, subscribed.containsKey(d.getAddress()) ? BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
                        : BluetoothGattDescriptor.DISABLE_NOTIFICATION_VALUE);
            }
        });
        read(d, x.getUuid());
    }

    @Override
    public void onDescriptorWriteRequest(final BluetoothDevice d, final int id, final BluetoothGattDescriptor x, boolean prepared,
            final boolean reply, final int offset, final byte[] value) {
        main.post(new Runnable() {
            @Override
            public void run() {
                if (server == null) {
                    return;
                }
                boolean on = value != null && value.length > 0 && (value[0] & 1) != 0;
                if (reply) {
                    server.sendResponse(d, id, BluetoothGatt.GATT_SUCCESS, offset, value);
                }
                if (on) {
                    subscribed.put(d.getAddress(), d);
                    confirmed.add(d.getAddress());
                } else {
                    subscribed.remove(d.getAddress());
                    confirmed.remove(d.getAddress());
                }
                Store.prefs(context).edit().putBoolean(key(d), on).apply();
                listener.strap((on ? "heart rate goes to " : "no more heart rate for ") + name(d));
            }
        });
    }

    private void answer(BluetoothDevice d, int id, int offset, byte[] value) {
        BluetoothGattServer s = server;
        if (s == null) {
            return;
        }
        byte[] part = value != null ? HeartRate.from(value, offset) : null;
        s.sendResponse(d, id, part != null ? BluetoothGatt.GATT_SUCCESS : value == null ? BluetoothGatt.GATT_READ_NOT_PERMITTED
                : BluetoothGatt.GATT_INVALID_OFFSET, offset, part);
    }

    private void say(final String what) {
        main.post(new Runnable() {
            @Override
            public void run() {
                if (server != null) {
                    listener.strap(what);
                }
            }
        });
    }

    /** Has an Edge ever taken this phone as its sensor? */
    static boolean known(Context c) {
        for (Map.Entry<String, ?> e : Store.prefs(c).getAll().entrySet()) {
            if (e.getKey().startsWith("listens ") && Boolean.TRUE.equals(e.getValue())) {
                return true;
            }
        }
        return false;
    }

    private static String key(BluetoothDevice d) {
        return "listens " + d.getAddress();
    }

    private static String name(BluetoothDevice d) {
        String n = d.getName();
        return n != null ? n : "device .." + d.getAddress().substring(12);
    }
}
