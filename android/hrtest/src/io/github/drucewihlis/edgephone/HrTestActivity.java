package io.github.drucewihlis.edgephone;

import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.provider.Settings;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

/** One screen: the heart rate and who gets it, start / stop, the log and a button to share it. */
public final class HrTestActivity extends Activity {
    private static final String[] NEEDED = {"android.permission.BLUETOOTH_CONNECT", "android.permission.BLUETOOTH_ADVERTISE"};

    static final String VERSION = "3";     // the same in the manifest: which one is on the phone must be plain to see

    private TextView state, log;
    private Button toggle, real;
    private boolean wantReal;     // which button is waiting for the permissions
    private final Handler h = new Handler();
    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            refresh();
            h.postDelayed(this, 1000);
        }
    };

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        int pad = (int) (20 * getResources().getDisplayMetrics().density);
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setPadding(pad, pad, pad, pad);
        state = text(26, Color.WHITE);
        box.addView(state);
        toggle = new Button(this);
        toggle.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                wantReal = false;
                toggle();
            }
        });
        real = new Button(this);
        real.setText("Start with my watch");
        real.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                wantReal = true;
                toggle();
            }
        });
        box.addView(real);
        box.addView(toggle);
        Button share = new Button(this);
        share.setText("Share the log");
        share.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                startActivity(Intent.createChooser(new Intent(Intent.ACTION_SEND).setType("text/plain")
                        .putExtra(Intent.EXTRA_TEXT, Store.prefs(HrTestActivity.this).getString("log", "")), null));
            }
        });
        box.addView(share);
        log = text(13, 0xffaaaaaa);
        log.setPadding(0, pad, 0, 0);
        box.addView(log);
        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(0xff07090c);
        scroll.setFitsSystemWindows(true);     // Android 15 draws behind the status bar
        scroll.addView(box);
        setContentView(scroll);
    }

    private TextView text(int sp, int color) {
        TextView t = new TextView(this);
        t.setTextSize(sp);
        t.setTextColor(color);
        return t;
    }

    @Override
    protected void onResume() {
        super.onResume();
        h.post(tick);
    }

    @Override
    protected void onPause() {
        h.removeCallbacks(tick);
        super.onPause();
    }

    private boolean allowed() {
        for (String p : NEEDED) {
            if (checkSelfPermission(p) != PackageManager.PERMISSION_GRANTED) {
                return false;
            }
        }
        return true;
    }

    private void toggle() {
        if (HrTestService.running != null) {
            stopService(new Intent(this, HrTestService.class));
        } else if (allowed()) {
            Api.startForegroundService(this, new Intent(this, HrTestService.class).putExtra(HrTestService.FROM_WATCH, wantReal));
        } else {
            requestPermissions(new String[] {NEEDED[0], NEEDED[1], "android.permission.POST_NOTIFICATIONS"}, 1);
        }
    }

    @Override
    public void onRequestPermissionsResult(int request, String[] permissions, int[] results) {
        if (permissions.length == 0) {     // interrupted, not answered
            return;
        }
        if (allowed()) {
            toggle();
        } else if (!shouldShowRequestPermissionRationale(NEEDED[0])) {     // Android asks no more
            startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName())));
        }
    }

    private void refresh() {
        HrTestService s = HrTestService.running;
        String who = s != null ? s.listeners() : "";
        int bpm = s != null ? s.current() : 0;
        String from = s == null ? "" : !s.real() ? "Fake " + bpm : bpm > 0 ? "Watch " + bpm : "Watch --";
        state.setText(s == null ? "HR test, version " + VERSION : from + "\n" + (who.length() == 0 ? "Edge does not listen" : "goes to " + who));
        state.setTextColor(s == null ? Color.WHITE : who.length() == 0 || bpm == 0 ? 0xffff8f1f : 0xff22e06a);
        real.setVisibility(s == null ? View.VISIBLE : View.GONE);
        toggle.setText(s == null ? "Start fake " + HrTestService.BPM + " bpm" : "Stop");
        log.setText(Store.prefs(this).getString("log", ""));
    }
}
