package io.github.drucewihlis.coursetest;

import android.app.Activity;
import android.app.AlertDialog;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.content.DialogInterface;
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
import java.io.IOException;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Locale;

/** One screen: read the list of courses from the watch, delete one of them, the log and a button to share it. */
public final class TestActivity extends Activity implements Ble.Log {
    private static final String NEEDED = "android.permission.BLUETOOTH_CONNECT";
    private static final int ORANGE = 0xffff8f1f, GREEN = 0xff22e06a, RED = 0xffff5a4f;

    private TextView state, log;
    private LinearLayout buttons;
    private List<Files.Course> courses = new ArrayList<Files.Course>();
    private BluetoothDevice watch;
    private boolean works;             // one course is gone
    private Thread worker;             // null = none is running

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        int pad = (int) (20 * getResources().getDisplayMetrics().density);
        LinearLayout box = column();
        box.setPadding(pad, pad, pad, pad);
        state = text(24, Color.WHITE);
        state.setText("Course test 7\nAt home, not on a ride. Garmin Connect stays on.");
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
        if (worker != null) {
            worker.interrupt();     // it gives the file service back on its way out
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
            Button x = button("Read the courses of " + d.getName(), new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    run(d, null, false);
                }
            });
            x.setEnabled(worker == null);
            buttons.addView(x);
        }
        if (!all.isEmpty()) {
            Button x = button("Send a test course", new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    run(garmins().get(0), null, true);
                }
            });
            x.setEnabled(worker == null);
            buttons.addView(x);
        }
        for (final Files.Course c : courses) {
            Button x = button("Delete: " + c.name, new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    sure(c);
                }
            });
            x.setEnabled(worker == null);
            buttons.addView(x);
        }
        if (works && !courses.isEmpty()) {     // only after one has gone
            Button x = button("DELETE ALL " + courses.size(), new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    sure(null);
                }
            });
            x.setTextColor(RED);
            x.setEnabled(worker == null);
            buttons.addView(x, 1);
        }
        if (all.isEmpty()) {
            TextView t = text(16, ORANGE);
            t.setText("No paired epix found. Is Bluetooth on?");
            buttons.addView(t);
        }
    }

    private static List<BluetoothDevice> garmins() {
        List<BluetoothDevice> out = new ArrayList<BluetoothDevice>();
        BluetoothAdapter a = BluetoothAdapter.getDefaultAdapter();
        if (a != null && a.isEnabled() && a.getBondedDevices() != null) {
            for (BluetoothDevice d : a.getBondedDevices()) {
                String n = d.getName() != null ? d.getName().toLowerCase(Locale.ROOT) : "";
                if (n.startsWith("epix")) {     // the Edge only after the watch has passed: LiveTrack runs through it
                    out.add(d);
                }
            }
        }
        return out;
    }

    /** This is a test, so it asks. The real screen will have Undo instead. c null = all. */
    private void sure(final Files.Course c) {
        final List<Files.Course> victims = new ArrayList<Files.Course>(courses);
        if (c != null) {
            victims.clear();
            victims.add(c);
        }
        new AlertDialog.Builder(this).setTitle(c != null ? "Delete: " + c.name : "Delete all " + victims.size() + " courses on the watch")
                .setMessage("For good, there is no copy." + (works ? "" : " Takes up to 3 minutes."))
                .setNegativeButton("Cancel", null)
                .setPositiveButton("Delete", new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface x, int which) {
                        run(watch, victims, false);
                    }
                }).show();
    }

    /** victims null = only read. */
    private void run(final BluetoothDevice d, final List<Files.Course> victims, final boolean send) {
        if (worker != null) {
            return;
        }
        watch = d;
        log.setText("");     // the log is only about the last tap
        show("Working\u2026 Keep the watch near.", Color.WHITE);
        worker = new Thread(new Runnable() {
            @Override
            public void run() {
                work(d, victims, send);
            }
        });
        list();
        worker.start();
    }

    private void work(BluetoothDevice d, List<Files.Course> victims, boolean send) {
        say("test 7, " + d.getName() + (send ? ", send" : victims == null ? ", read" : ", delete " + victims.size()));
        Ble ble = new Ble(this);
        List<Files.Course> now = null;
        String verdict;
        int color = GREEN, gone = 0;
        try {
            ble.open(getApplicationContext(), d);
            Files files = new Files(ble);
            files.hello();
            if (victims != null) {
                List<Files.Course> left = files.remove(victims);
                now = new ArrayList<Files.Course>(courses);     // they have the names
                for (Files.Course v : victims) {
                    Files.Course there = find(left, v);
                    say((there == null ? "gone: " : "still there: ") + v.name);
                    if (there == null) {
                        gone++;
                        now.remove(v);
                    }
                }
                verdict = gone == 0 ? "NOT DELETED" : gone + " of " + victims.size() + " deleted, " + left.size() + " left\nNow look on the watch: gone there too?";
                color = gone == victims.size() ? GREEN : gone > 0 ? ORANGE : RED;
            } else {
                if (send) {
                    files.upload(TestCourse.make("Unfucked test", System.currentTimeMillis() / 1000 - 631065600L));
                    Thread.sleep(3000);     // it has to take it in
                }
                now = files.courses(true);
                for (Files.Course c : now) {
                    say(c.name);
                }
                verdict = now.size() + " courses on the watch";
            }
        } catch (IOException | InterruptedException | RuntimeException e) {     // RuntimeException: the permission was taken away
            say("ERROR: " + e);
            verdict = "Did not work: " + e.getMessage() + "\nRead the courses again.";
            color = RED;
        } finally {
            ble.close();
        }
        finished(now, gone > 0, verdict, color);
    }

    private static Files.Course find(List<Files.Course> in, Files.Course c) {
        for (Files.Course x : in) {
            if (x.same(c)) {
                return x;
            }
        }
        return null;
    }

    @Override
    public void progress(final String what) {
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                state.setText(what);
            }
        });
    }

    private void finished(final List<Files.Course> now, final boolean gone, final String verdict, final int color) {
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                worker = null;
                courses = now != null ? now : new ArrayList<Files.Course>();
                works |= gone;
                show(verdict, color);
                if (!isDestroyed()) {
                    list();
                }
            }
        });
    }

    @Override
    public void say(final String what) {
        final String line = new SimpleDateFormat("HH:mm:ss ", Locale.US).format(new Date()) + what + "\n";
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                String all = log.getText() + line;
                all = all.substring(Math.max(0, all.length() - 60000));
                log.setText(all);
                getPreferences(MODE_PRIVATE).edit().putString("log", all).apply();
            }
        });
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
