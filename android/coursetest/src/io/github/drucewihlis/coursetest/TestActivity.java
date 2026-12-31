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
    private Files.Course stubborn;     // the delete message did not remove this one
    private boolean works, byArchive;  // one course is gone, and which message did it
    private Thread worker;             // null = none is running

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        int pad = (int) (20 * getResources().getDisplayMetrics().density);
        LinearLayout box = column();
        box.setPadding(pad, pad, pad, pad);
        state = text(24, Color.WHITE);
        state.setText("Course test 5\nAt home, not on a ride. Garmin Connect stays on.");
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
                    run(d, null, false, false, false);
                }
            });
            x.setEnabled(worker == null);
            buttons.addView(x);
        }
        if (!all.isEmpty()) {
            Button x = button("Send a test course", new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    run(garmins().get(0), null, false, false, true);
                }
            });
            x.setEnabled(worker == null);
            buttons.addView(x);
        }
        for (final Files.Course c : courses) {
            final boolean archive = stubborn != null && stubborn.same(c);
            Button x = button((archive ? "Archive: " : "Delete: ") + label(c), new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    sure(c, archive);
                }
            });
            x.setEnabled(worker == null);
            buttons.addView(x);
        }
        if (works && !courses.isEmpty()) {     // only after one has gone the same way
            Button x = button("DELETE ALL " + courses.size(), new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    sure(null, byArchive);
                }
            });
            x.setTextColor(RED);
            x.setEnabled(worker == null);
            buttons.addView(x);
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
    private void sure(final Files.Course c, final boolean archive) {
        String what = archive ? "Archive" : "Delete";
        new AlertDialog.Builder(this).setTitle(c != null ? what + ": " + label(c) : what + " all " + courses.size() + " courses on the watch")
                .setMessage(c != null ? "For good, there is no copy. Tries " + Files.WAYS + " ways one after the other, 3 to 8 minutes. Keep the app open and the watch near." : "For good, there is no copy. Have you looked on the watch that the first one is really gone?")
                .setNegativeButton("Cancel", null)
                .setPositiveButton(what, new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface x, int which) {
                        run(watch, c, c == null, archive, false);
                    }
                }).show();
    }

    /** victim null and not all = only read. */
    private void run(final BluetoothDevice d, final Files.Course victim, final boolean all, final boolean archive, final boolean send) {
        if (worker != null) {
            return;
        }
        watch = d;
        show("Working\u2026 Keep the watch near.", Color.WHITE);
        final List<Files.Course> shown = new ArrayList<Files.Course>(courses);
        worker = new Thread(new Runnable() {
            @Override
            public void run() {
                work(d, victim, all ? shown : null, archive, send);
            }
        });
        list();
        worker.start();
    }

    /** all = the courses that were on the screen: one that came since then stays. */
    private void work(BluetoothDevice d, Files.Course victim, List<Files.Course> all, boolean archive, boolean send) {
        say("---- test 5, " + d.getName() + (send ? ", send" : victim == null && all == null ? ", read" : (archive ? ", archive" : ", delete") + (all != null ? " all" : "")));
        List<Files.Course> victims = all != null ? all : new ArrayList<Files.Course>();
        if (victim != null) {
            victims.add(victim);
        }
        Ble ble = new Ble(this);
        List<Files.Course> now = null;
        String verdict;
        int color = GREEN, gone = 0;
        Files.Course left = null;
        try {
            ble.open(getApplicationContext(), d);
            Files files = new Files(ble);
            files.hello();
            if (send) {
                files.upload(TestCourse.make("Unfucked test", System.currentTimeMillis() / 1000 - 631065600L));
                Thread.sleep(3000);     // it has to take it in
            }
            now = files.courses();
            say(now.size() + " courses");
            verdict = now.size() + " courses found" + (send ? "\nSent. Is \"Unfucked test\" on the watch?" : "");
            color = now.isEmpty() ? ORANGE : GREEN;
            for (Files.Course v : victims) {
                progress("Deleting " + (gone + 1) + " of " + victims.size());
                Files.Course c = find(now, v);
                if (c == null) {
                    throw new IOException("the list on the watch has changed, read it again");
                }
                c.name = v.name;
                boolean yes = files.remove(c, archive);
                if (gone == 0) {            // the first one is checked at once, the others at the end
                    List<Files.Course> after = files.courses();
                    yes = find(after, c) == null && after.size() == now.size() - 1;
                    say("after: " + after.size() + " courses, this one is " + (yes ? "gone" : "still there"));
                }
                if (!yes) {
                    left = archive || c.newer ? null : c;
                    verdict = "NOT DELETED: " + label(c) + (gone > 0 ? "\n" + gone + " before it are gone" : "");
                    if (c.newer && gone == 0) {
                        verdict += own(files, now) ? "\nBut our own test course could be deleted!" : "\nOur own test course neither.";
                    }
                    color = RED;
                    break;
                }
                gone++;
                verdict = gone + " deleted\nNow look on the watch: is it the same there?";
            }
            if (!victims.isEmpty()) {
                now = files.courses();
                say("at the end: " + now.size() + " courses");
                verdict += "\n" + now.size() + " left in the list";
            }
            int i = 0;
            for (Files.Course c : now) {
                progress("Reading the names, " + ++i + " of " + now.size());
                try {
                    files.name(c);
                } catch (IOException e) {
                    say("#" + c.index + ": " + e.getMessage());
                    if (!(e instanceof Files.Refused)) {
                        throw e;     // the connection, not this one file
                    }
                }
                say("#" + c.index + " " + label(c) + String.format(Locale.US, ", flags %02x", c.flags));
            }
        } catch (IOException | InterruptedException | RuntimeException e) {
            // RuntimeException: the permission was taken away, or a broken file
            say("ERROR: " + e);
            verdict = (gone > 0 ? gone + " gone, then: " : "Did not work: ") + e.getMessage() + (victims.isEmpty() ? "" : "\nRead the courses again.");
            color = RED;
            now = victims.isEmpty() ? now : null;     // what is left is not certain
        } finally {
            ble.close();
        }
        finished(now, left, gone > 0, archive, verdict, color);
    }

    /** Nothing has worked: does the watch let us delete what we have sent ourselves? */
    private boolean own(Files files, List<Files.Course> before) {
        try {
            progress("Sending a course of our own, to delete that");
            say("own course");
            files.upload(TestCourse.make("Unfucked test", System.currentTimeMillis() / 1000 - 631065600L));
            Thread.sleep(5000);     // it has to take it in
            for (Files.Course c : files.courses()) {
                if (find(before, c) == null) {
                    boolean yes = files.remove(c, false);
                    say("own course " + (yes ? "deleted" : "not deleted"));
                    return yes;
                }
            }
            say("own course does not show in the list");
        } catch (IOException | InterruptedException | RuntimeException e) {
            say("own course: " + e);
        }
        return false;
    }

    private static Files.Course find(List<Files.Course> in, Files.Course c) {
        for (Files.Course x : in) {
            if (x.same(c)) {
                return x;
            }
        }
        return null;
    }

    private static String label(Files.Course c) {
        return (c.name != null ? c.name : c.newer ? "Course" + (c.index > 0 ? " #" + c.index : "") : "no name, #" + c.index) + ", " + (c.size + 1023) / 1024 + " KB"
                + (c.time > 0 && c.time < 0xffffffffL ? ", " + new SimpleDateFormat("d MMM yyyy HH:mm", Locale.US).format(new Date((c.time + 631065600L) * 1000)) : "");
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

    private void finished(final List<Files.Course> now, final Files.Course left, final boolean gone, final boolean archive, final String verdict,
            final int color) {
        runOnUiThread(new Runnable() {
            @Override
            public void run() {
                worker = null;
                courses = now != null ? now : new ArrayList<Files.Course>();
                stubborn = left;
                if (gone) {
                    works = true;
                    byArchive = archive;
                }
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
