package io.github.drucewihlis.coursetest;

import android.app.Activity;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.net.Uri;
import android.os.Bundle;
import android.provider.Settings;
import android.view.View;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Locale;

/** One screen: a button for each paired device, the answer in big letters, the log and a button to share it. */
public final class TestActivity extends Activity implements Probe.Listener {
    private static final String NEEDED = "android.permission.BLUETOOTH_CONNECT";
    private static final int ORANGE = 0xffff8f1f, GREEN = 0xff22e06a, RED = 0xffff5a4f;

    private TextView state, log;
    private LinearLayout buttons;
    private Probe probe;     // null = none is running

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        int pad = (int) (20 * getResources().getDisplayMetrics().density);
        LinearLayout box = column();
        box.setPadding(pad, pad, pad, pad);
        state = text(24, Color.WHITE);
        state.setText("Course test 1\nAt home, not on a ride. Garmin Connect stays on.");
        box.addView(state);
        buttons = column();
        box.addView(buttons);
        box.addView(button("Share the log", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                startActivity(Intent.createChooser(new Intent(Intent.ACTION_SEND).setType("text/plain")
                        .putExtra(Intent.EXTRA_TEXT, log.getText().toString()), null));
            }
        }));
        log = text(13, 0xffaaaaaa);
        log.setPadding(0, pad, 0, 0);
        log.setText(getPreferences(MODE_PRIVATE).getString("log", ""));
        box.addView(log);
        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(0xff07090c);
        scroll.setFitsSystemWindows(true);     // Android 15 draws behind the status bar
        scroll.addView(box);
        setContentView(scroll);
    }

    @Override
    protected void onResume() {
        super.onResume();
        list();
    }

    @Override
    protected void onDestroy() {
        if (probe != null) {
            probe.finish(Probe.Result.NO);
        }
        super.onDestroy();
    }

    private void list() {
        buttons.removeAllViews();
        if (checkSelfPermission(NEEDED) != PackageManager.PERMISSION_GRANTED) {
            buttons.addView(button("Allow Nearby devices", new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    requestPermissions(new String[] {NEEDED}, 1);
                }
            }));
            return;
        }
        List<BluetoothDevice> all = garmins();
        for (final BluetoothDevice d : all) {
            Button x = button("Ask " + d.getName(), new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    ask(d);
                }
            });
            x.setEnabled(probe == null);
            buttons.addView(x);
        }
        if (all.isEmpty()) {
            TextView t = text(16, ORANGE);
            t.setText("No paired Garmin found. Is Bluetooth on?");
            buttons.addView(t);
        }
    }

    private static List<BluetoothDevice> garmins() {
        List<BluetoothDevice> out = new ArrayList<BluetoothDevice>();
        BluetoothAdapter a = BluetoothAdapter.getDefaultAdapter();
        if (a != null && a.isEnabled() && a.getBondedDevices() != null) {
            for (BluetoothDevice d : a.getBondedDevices()) {
                String n = d.getName() != null ? d.getName().toLowerCase(Locale.ROOT) : "";
                if (n.startsWith("epix")) {
                    out.add(0, d);     // the watch first
                } else if (n.startsWith("edge")) {
                    out.add(d);
                }
            }
        }
        return out;
    }

    private void ask(BluetoothDevice d) {
        if (probe != null) {
            return;
        }
        show("Asking\u2026", Color.WHITE);
        probe = new Probe(this);
        list();
        try {
            probe.start(this, d);
        } catch (RuntimeException e) {     // the permission was taken away
            say("ERROR: " + e);
            probe.finish(Probe.Result.NO);
        }
    }

    @Override
    public void say(String what) {
        String all = log.getText() + new SimpleDateFormat("HH:mm:ss ", Locale.US).format(new Date()) + what + "\n";
        all = all.substring(Math.max(0, all.length() - 20000));
        log.setText(all);
        getPreferences(MODE_PRIVATE).edit().putString("log", all).apply();
    }

    @Override
    public void done(Probe.Result r) {
        probe = null;
        say("RESULT: " + r);
        switch (r) {
            case OPEN: show("OPEN\nNow check that Garmin Connect still syncs.", GREEN); break;
            case IN_USE: show("IN USE\nGarmin Connect holds the files.", RED); break;
            default: show("NO ANSWER\nIs it near and connected in Garmin Connect? Try once more.", ORANGE);
        }
        if (!isDestroyed()) {
            list();
        }
    }

    private void show(String what, int color) {
        state.setText(what);
        state.setTextColor(color);
    }

    @Override
    public void onRequestPermissionsResult(int request, String[] permissions, int[] results) {
        if (permissions.length > 0 && results[0] != PackageManager.PERMISSION_GRANTED && !shouldShowRequestPermissionRationale(NEEDED)) {
            startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName())));
        }
        list();
    }

    private LinearLayout column() {
        LinearLayout l = new LinearLayout(this);
        l.setOrientation(LinearLayout.VERTICAL);
        return l;
    }

    private Button button(String what, View.OnClickListener tap) {
        Button b = new Button(this);
        b.setText(what);
        b.setAllCaps(false);
        b.setOnClickListener(tap);
        return b;
    }

    private TextView text(int sp, int color) {
        TextView t = new TextView(this);
        t.setTextSize(sp);
        t.setTextColor(color);
        return t;
    }
}
