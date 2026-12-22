package io.github.drucewihlis.edgephone;

import android.app.Activity;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.companion.AssociationRequest;
import android.companion.BluetoothDeviceFilter;
import android.companion.CompanionDeviceManager;
import android.content.Intent;
import android.content.IntentSender;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.PowerManager;
import android.provider.Settings;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.util.Set;

/** Set it up once: allow Bluetooth, choose the Edge, allow the background. Then never open it again. */
public final class MainActivity extends Activity {
    private static final String BT = "android.permission.BLUETOOTH_CONNECT";
    private static final int PAIR = 1;
    private LinearLayout box;
    private String choosing;       // address of the Edge in the system dialog
    private String choosingName;
    private final Handler h = new Handler();
    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            draw();
            h.postDelayed(this, 5000);
        }
    };

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        if (b != null) {
            choosing = b.getString("choosing");
            choosingName = b.getString("choosingName");
        }
        box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        int p = dp(20);
        box.setPadding(p, p, p, p);
        ScrollView s = new ScrollView(this);
        s.setFitsSystemWindows(true);
        s.setBackgroundColor(Color.BLACK);
        s.addView(box);
        setContentView(s);
        if (!has(BT)) {
            askPermissions();
        }
    }

    @Override
    protected void onSaveInstanceState(Bundle b) {
        super.onSaveInstanceState(b);
        b.putString("choosing", choosing);
        b.putString("choosingName", choosingName);
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (has(BT)) {
            EdgeService.start(this, "app opened", false);
        }
        h.post(tick);
    }

    @Override
    protected void onPause() {
        h.removeCallbacks(tick);
        super.onPause();
    }

    private boolean has(String perm) {
        return checkSelfPermission(perm) == PackageManager.PERMISSION_GRANTED;
    }

    private void askPermissions() {
        requestPermissions(new String[] {BT, "android.permission.POST_NOTIFICATIONS"}, 1);
    }

    private int dp(int v) {
        return Math.round(v * getResources().getDisplayMetrics().density);
    }

    private void text(String s, int sp, int color) {
        TextView t = new TextView(this);
        t.setText(s);
        t.setTextSize(sp);
        t.setTextColor(color);
        t.setPadding(0, dp(6), 0, dp(6));
        box.addView(t);
    }

    private void button(String s, View.OnClickListener l) {
        Button b = new Button(this);
        b.setText(s);
        b.setAllCaps(false);
        b.setOnClickListener(l);
        box.addView(b);
    }

    private void draw() {
        box.removeAllViews();
        text("Phone battery for the Edge", 24, Color.WHITE);
        if (!has(BT)) {
            text("1. Allow \"Nearby devices\": the app must see when the Edge connects.", 16, Color.LTGRAY);
            button("Allow", new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    if (shouldShowRequestPermissionRationale(BT)) {
                        askPermissions();
                    } else {       // refused before: Android asks no more, only its settings help
                        startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName())));
                    }
                }
            });
            return;
        }
        String address = Store.address(this);
        if (address == null) {
            text("2. Which one is your Edge?", 16, Color.LTGRAY);
            devices();
            return;
        }
        text("Edge: " + Store.prefs(this).getString("name", address), 16, Color.WHITE);
        long asked = Store.prefs(this).getLong("asked", 0);
        text(asked == 0 ? "The Edge has not asked yet."
                : "Last asked " + (System.currentTimeMillis() - asked) / 60000 + " min ago: " + Store.prefs(this).getInt("pct", 0) + "%", 16,
                asked == 0 ? Color.LTGRAY : Color.rgb(0x22, 0xe0, 0x6a));
        text(EdgeService.isRunning() ? "Answering now." : "Asleep until the Edge connects.", 16, Color.LTGRAY);
        PowerManager pm = (PowerManager) getSystemService(POWER_SERVICE);
        if (!pm.isIgnoringBatteryOptimizations(getPackageName())) {
            text("3. Let it run in the background, else Android may stop it during a ride.", 16, Color.LTGRAY);
            button("Allow background", new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    startActivity(new Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:" + getPackageName())));
                }
            });
        }
        button("Choose another Edge", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                Store.prefs(MainActivity.this).edit().remove("address").remove("name").apply();
                draw();
            }
        });
        text("Diary", 18, Color.WHITE);
        text(Store.prefs(this).getString("log", ""), 13, Color.LTGRAY);
    }

    private void devices() {
        BluetoothAdapter a = BluetoothAdapter.getDefaultAdapter();
        Set<BluetoothDevice> all = a != null ? a.getBondedDevices() : null;
        if (all == null || all.isEmpty()) {
            text("No paired devices. Turn Bluetooth on and pair the Edge in Garmin Connect first.", 16, Color.WHITE);
            return;
        }
        for (final BluetoothDevice d : all) {
            final String name = d.getName() != null ? d.getName() : d.getAddress();
            button(name, new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    associate(d.getAddress(), name);
                }
            });
        }
    }

    /** Asks Android to treat the Edge as our companion: this is what wakes the app later. */
    private void associate(String address, String name) {
        choosing = address;
        choosingName = name;
        AssociationRequest r = new AssociationRequest.Builder()
                .addDeviceFilter(new BluetoothDeviceFilter.Builder().setAddress(address).build())
                .setSingleDevice(true).build();
        try {
            cdm().associate(r, new CompanionDeviceManager.Callback() {
                @Override
                public void onDeviceFound(IntentSender chooser) {     // Android 13+ calls it through onAssociationPending
                    try {
                        startIntentSenderForResult(chooser, PAIR, null, 0, 0, 0);
                    } catch (IntentSender.SendIntentException e) {
                        failed(e.toString());
                    }
                }

                @Override
                public void onFailure(CharSequence error) {
                    failed(String.valueOf(error));
                }
            }, h);
        } catch (RuntimeException e) {
            failed(e.toString());
        }
    }

    private CompanionDeviceManager cdm() {
        return (CompanionDeviceManager) getSystemService("companiondevice");
    }

    @Override
    protected void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (request != PAIR || choosing == null) {
            return;
        }
        if (result != RESULT_OK) {
            Store.log(this, "pairing cancelled");
            return;
        }
        save();
        try {
            cdm().startObservingDevicePresence(choosing);
            Store.log(this, "chosen: " + choosingName);
        } catch (RuntimeException e) {
            Store.log(this, "ERROR, Android will not wake the app: " + e);
        }
        EdgeService.start(this, "app opened", false);
        draw();
    }

    private void save() {
        Store.prefs(this).edit().putString("address", choosing).putString("name", choosingName).apply();
    }

    /** Without the companion link the Bluetooth broadcast can still wake the app, so the choice is kept. */
    private void failed(String why) {
        save();
        Store.log(this, "ERROR, no companion link: " + why);
        EdgeService.start(this, "app opened", false);
        draw();
    }
}
