package io.github.drucewihlis.edgephone;

import android.app.Activity;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.companion.AssociationRequest;
import android.companion.BluetoothDeviceFilter;
import android.companion.CompanionDeviceManager;
import android.content.BroadcastReceiver;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.IntentSender;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.PowerManager;
import android.provider.OpenableColumns;
import android.provider.Settings;
import android.text.SpannableString;
import android.text.TextUtils;
import android.text.style.ForegroundColorSpan;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewConfiguration;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * One tap on "Connect Edge" runs the whole setup (permissions, the Edge, Android's companion dialog, background). After that it is the list
 * of routes: a GPX opened with, shared to or picked in the app goes to the Edge by itself. If something breaks, it shows that one problem
 * and one button; a rider with routes sees the problem as the line on top of them. The line on top opens the Edge screen (diary, another Edge).
 */
public final class MainActivity extends Activity {
    private static final String BT = "android.permission.BLUETOOTH_CONNECT";
    private static final String GARMIN = "com.garmin.android.apps.connectmobile";
    private static final int PERMISSIONS = 1, PAIR = 2, ENABLE_BT = 3, FILE = 4, HEART = 5;
    private static final int MAX_GPX = 5 * 1024 * 1024;
    private static final long UNDO_MS = 6000;
    private static final int ORANGE = 0xffff8f1f, INK = 0xff07090c, GREY = 0xff9a9a9a, ROW = 0xff1c1e22,
            LINE = 0xff262626, AMBER = 0xffffb020, GREEN = 0xff22e06a, RED = 0xffff3b30, SIDE = 28, ROW_HIGH = 64;

    private boolean connecting;      // the setup chain is running
    private boolean picking;         // "Choose another Edge"
    private boolean diary;
    private boolean associating;     // waiting for Android's companion dialog
    private boolean allowTapped;
    private String openId;           // the route on the screen
    private final Set<String> picked = new HashSet<String>();   // ticked on the "pick what goes" screen
    private String wanted;           // the route the rider has just added or put on the Edge: ticked from the start
    private boolean edgePage;        // heart rate, diary, another Edge
    private boolean watchPage;       // the tile "Watch" was tapped
    private boolean heartPage;       // on top of the Edge or the watch page
    private boolean heartTried;      // "Turn it on" was tapped
    private boolean problemPage;     // the line on top of the routes was tapped
    private boolean reading;         // a GPX is being read
    private String trouble, troubleLine;     // what was wrong with that GPX
    private final List<RouteStore.Route> deleted = new ArrayList<RouteStore.Route>();     // for Undo
    private long deletedAt;
    private Uri next;                // another GPX that came while one was being read
    private ScrollView scroll;
    private String page = "";        // which page is on the screen, and how far it is scrolled; the list keeps its place when you come back
    private int pageScroll, homeScroll;
    private String choosing;         // address of the Edge in the system dialog
    private String choosingName;
    private Screens.Screen shown;
    private String drawn;            // what is on the screen, so the tick does not rebuild it for nothing
    private Typeface headline, text;
    private final Handler h = new Handler();
    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            refresh();
            h.postDelayed(this, 5000);
        }
    };
    private final BroadcastReceiver bluetooth = new BroadcastReceiver() {
        @Override
        public void onReceive(Context c, Intent i) {
            refresh();
        }
    };

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        headline = Typeface.createFromAsset(getAssets(), "BarlowCondensed-Bold.ttf");
        text = Typeface.createFromAsset(getAssets(), "Barlow-Bold.ttf");
        if (b != null) {
            connecting = b.getBoolean("connecting");
            picking = b.getBoolean("picking");
            diary = b.getBoolean("diary");
            associating = b.getBoolean("associating");
            choosing = b.getString("choosing");
            choosingName = b.getString("choosingName");
            openId = b.getString("openId");
            edgePage = b.getBoolean("edgePage");
            watchPage = b.getBoolean("watchPage");
            heartPage = b.getBoolean("heartPage");
            heartTried = b.getBoolean("heartTried");
        } else {
            receive(getIntent());
        }
    }

    @Override
    protected void onNewIntent(Intent i) {
        super.onNewIntent(i);
        receive(i);
    }

    /** A GPX from another app: "Open with" or "Share". */
    private void receive(Intent i) {
        if (i == null || (i.getFlags() & Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) {
            return;
        }
        if (Intent.ACTION_VIEW.equals(i.getAction())) {
            read(i.getData());
        } else if (Intent.ACTION_SEND.equals(i.getAction())) {
            read((Uri) i.getParcelableExtra(Intent.EXTRA_STREAM));
        }
    }

    private void read(final Uri uri) {
        if (uri == null) {
            return;
        }
        if (reading) {
            next = uri;
            return;
        }
        reading = true;
        trouble = null;
        openId = null;
        diary = edgePage = watchPage = heartPage = problemPage = picking = false;
        new Thread("gpx") {
            @Override
            public void run() {
                String id = null, bad = null, line = null;
                try {
                    Gpx.Track track = Gpx.parse(new ByteArrayInputStream(Routes.all(getContentResolver().openInputStream(uri), MAX_GPX)));
                    String name = RouteStore.nameOf(track.name, fileName(uri));
                    try {
                        RouteStore.Route r = Routes.store(MainActivity.this).add(track.pts, name, Routes.now());
                        id = r.id;
                        Routes.watch(MainActivity.this).save(r.id, r.name, track.pts);
                    } catch (IOException e) {
                        bad = Screens.NOT_SAVED;
                        line = Screens.NOT_SAVED_LINE;
                    }
                } catch (Gpx.BadGpx e) {
                    bad = e.noElevation ? Screens.NO_ELEVATION : Screens.NOT_A_ROUTE;
                    line = e.noElevation ? Screens.NO_ELEVATION_LINE : Screens.NOT_A_ROUTE_LINE;
                } catch (IOException e) {
                    bad = Screens.NOT_A_ROUTE;
                } catch (RuntimeException e) {     // no access to the file, or numbers that make no sense
                    bad = Screens.NOT_A_ROUTE;
                }
                if (id != null) {
                    Store.prefs(MainActivity.this).edit().putBoolean("routes", true).apply();
                    Routes.surfaces(MainActivity.this);
                }
                final String newId = id, title = bad, small = line != null ? line : Screens.NOT_A_ROUTE_LINE;
                h.post(new Runnable() {
                    @Override
                    public void run() {
                        reading = false;
                        openId = newId;
                        wanted = newId;
                        trouble = title;
                        troubleLine = small;
                        homeScroll = 0;
                        if (!isDestroyed()) {
                            Uri more = next;
                            next = null;
                            read(more);
                            refresh();
                        }
                    }
                });
            }
        }.start();
    }

    private String fileName(Uri uri) {
        try {
            Cursor c = getContentResolver().query(uri, new String[] {OpenableColumns.DISPLAY_NAME}, null, null, null);
            if (c != null) {
                try {
                    if (c.moveToFirst()) {
                        return c.getString(0);
                    }
                } finally {
                    c.close();
                }
            }
        } catch (RuntimeException e) {
            // no name: the route is just called Route
        }
        return null;
    }

    private void pickFile() {
        Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*");     // few apps know the type of a GPX
        try {
            startActivityForResult(i, FILE);
        } catch (RuntimeException e) {
            Store.log(this, "ERROR, no file picker: " + e.getClass().getSimpleName());
        }
    }

    @Override
    protected void onSaveInstanceState(Bundle b) {
        super.onSaveInstanceState(b);
        b.putBoolean("connecting", connecting);
        b.putBoolean("picking", picking);
        b.putBoolean("diary", diary);
        b.putBoolean("associating", associating);
        b.putString("choosing", choosing);
        b.putString("choosingName", choosingName);
        b.putString("openId", openId);
        b.putBoolean("edgePage", edgePage);
        b.putBoolean("watchPage", watchPage);
        b.putBoolean("heartPage", heartPage);
        b.putBoolean("heartTried", heartTried);
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (has(BT)) {
            EdgeService.start(this, "app opened", false);
        }
        Routes.surfaces(this);
        registerReceiver(bluetooth, new IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED));
        h.post(tick);
    }

    @Override
    protected void onPause() {
        unregisterReceiver(bluetooth);
        h.removeCallbacks(tick);
        super.onPause();
    }

    @Override
    public void onBackPressed() {
        if (trouble != null) {
            trouble = null;
        } else if (openId != null) {
            openId = null;
        } else if (diary) {
            diary = false;
        } else if (picking) {
            picking = false;
        } else if (connecting) {
            connecting = false;
        } else if (heartPage) {
            heartPage = false;
        } else if (edgePage) {
            edgePage = false;
        } else if (watchPage) {
            watchPage = false;
        } else if (problemPage) {
            problemPage = false;
        } else {
            super.onBackPressed();
            return;
        }
        refresh();
    }

    // ---- what the phone is like

    private boolean has(String perm) {
        return checkSelfPermission(perm) == PackageManager.PERMISSION_GRANTED;
    }

    private boolean backgroundAllowed() {
        return ((PowerManager) getSystemService(POWER_SERVICE)).isIgnoringBatteryOptimizations(getPackageName());
    }

    /** Paired devices, the ones that look like an Edge first. Empty without the permission or with Bluetooth off. */
    private List<BluetoothDevice> paired() {
        List<BluetoothDevice> list = new ArrayList<BluetoothDevice>();
        BluetoothAdapter a = BluetoothAdapter.getDefaultAdapter();
        Set<BluetoothDevice> all = has(BT) && a != null ? a.getBondedDevices() : null;
        if (all != null) {
            int edges = 0;
            for (BluetoothDevice d : all) {
                if (Screens.looksLikeEdge(d.getName())) {
                    list.add(edges++, d);
                } else {
                    list.add(d);
                }
            }
        }
        return list;
    }

    private static String name(BluetoothDevice d) {
        return d.getName() != null ? d.getName() : d.getAddress();
    }

    private Screens.State state() {
        Screens.State s = new Screens.State();
        String mine = Store.address(this);
        BluetoothAdapter a = BluetoothAdapter.getDefaultAdapter();
        s.chosen = mine != null;
        s.connecting = connecting;
        s.permission = has(BT);
        s.bluetooth = a != null && a.isEnabled();
        for (BluetoothDevice d : paired()) {
            s.anyPaired = true;
            s.edgePaired |= Screens.looksLikeEdge(d.getName());
            s.chosenPaired |= d.getAddress().equalsIgnoreCase(mine);
        }
        s.background = backgroundAllowed();
        return s;
    }

    // ---- the setup chain

    private void connect() {
        connecting = true;
        step();
    }

    /** The next thing of the chain that needs no tap. */
    private void step() {
        Screens.State s = state();
        if (!s.permission) {
            askPermissions();
            return;      // no redraw: the screen behind Android's question stays as it was
        } else if (!s.bluetooth) {
            enableBluetooth();
        } else if (!s.chosen) {
            List<BluetoothDevice> all = paired();
            String[] names = new String[all.size()];
            for (int i = 0; i < names.length; i++) {
                names[i] = name(all.get(i));
            }
            int only = Screens.onlyEdge(names);
            if (only >= 0) {
                associate(all.get(only).getAddress(), names[only]);
            }
        }
        refresh();
    }

    private void askPermissions() {
        requestPermissions(new String[] {BT, "android.permission.POST_NOTIFICATIONS"}, PERMISSIONS);
    }

    @Override
    public void onRequestPermissionsResult(int request, String[] permissions, int[] results) {
        if (request == HEART) {
            if (has(HeartLink.ADVERTISE)) {
                EdgeService.setHeart(this, true);
                allowBackground();
            } else if (permissions.length > 0 && !shouldShowRequestPermissionRationale(HeartLink.ADVERTISE)) {     // Android asks no more
                startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName())));
            }
            refresh();
            return;
        }
        boolean tapped = allowTapped;
        allowTapped = false;
        if (request != PERMISSIONS || permissions.length == 0) {     // empty: interrupted, not answered
            return;
        }
        if (has(BT)) {
            EdgeService.start(this, "app opened", false);
            if (connecting) {
                step();
                return;
            }
        } else if (tapped && !shouldShowRequestPermissionRationale(BT)) {     // Android asks no more, only its settings help
            startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName())));
        }
        refresh();
    }

    private void enableBluetooth() {
        try {
            startActivityForResult(new Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE), ENABLE_BT);
        } catch (RuntimeException e) {
            startActivity(new Intent(Settings.ACTION_BLUETOOTH_SETTINGS));
        }
    }

    private void openGarmin() {
        Intent i = getPackageManager().getLaunchIntentForPackage(GARMIN);
        startActivity(i != null ? i : new Intent(Settings.ACTION_BLUETOOTH_SETTINGS));
    }

    private void askBackground() {
        try {
            startActivity(new Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:" + getPackageName())));
        } catch (RuntimeException e) {
            startActivity(new Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS));
        }
    }

    /** Asks Android to treat the Edge as our companion: this is what wakes the app later. */
    private void associate(String address, String name) {
        choosing = address;
        choosingName = name;
        associating = true;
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
                    String why = String.valueOf(error);
                    if (why.contains("user_rejected") || why.contains("cancel")) {
                        cancelled();
                    } else {
                        failed(why);
                    }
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
        if (request == ENABLE_BT) {
            if (result == RESULT_OK && connecting) {
                step();
            }
        } else if (request == FILE) {
            if (result == RESULT_OK && data != null) {
                read(data.getData());
                refresh();
            }
        } else if (request == PAIR && choosing != null) {
            if (result != RESULT_OK) {
                cancelled();
                return;
            }
            String address = choosing;
            save();
            try {
                cdm().startObservingDevicePresence(address);
                Store.log(this, "chosen: " + choosingName);
            } catch (RuntimeException e) {
                Store.log(this, "ERROR, Android will not wake the app: " + e);
            }
            chosen();
        }
    }

    private void cancelled() {
        if (choosing == null) {
            return;
        }
        Store.log(this, "pairing cancelled");
        choosing = null;
        associating = false;
        connecting = false;
        refresh();
    }

    /** Without the companion link the Bluetooth broadcast can still wake the app, so the choice is kept. */
    private void failed(String why) {
        if (choosing == null) {
            return;
        }
        save();
        Store.log(this, "ERROR, no companion link: " + why);
        chosen();
    }

    private void save() {
        SharedPreferences.Editor e = Store.prefs(this).edit();
        if (!choosing.equalsIgnoreCase(Store.address(this))) {
            e.remove("asked").remove("pct");     // those were the other Edge's
        }
        e.putString("address", choosing).putString("name", choosingName).apply();
    }

    /** The end of the chain: the background permission, unless it is there already. */
    private void chosen() {
        choosing = null;
        associating = false;
        connecting = false;
        picking = false;
        edgePage = false;
        watchPage = false;
        heartPage = false;
        problemPage = false;
        EdgeService.start(this, "app opened", false);
        if (!backgroundAllowed()) {
            askBackground();
        }
        refresh();
    }

    // ---- the screens

    /** Shows what fits the state now. Also goes on with the chain when the user has just fixed what stopped it. */
    private void refresh() {
        Screens.Screen screen = Screens.pick(state());
        if (scroll != null) {
            pageScroll = scroll.getScrollY();
            homeScroll = page.equals("home") ? pageScroll : homeScroll;
        }
        if (reading) {
            single(Screens.READING, null, null, null);
            return;
        }
        if (trouble != null) {
            single(trouble, troubleLine, Screens.PICK_ANOTHER, new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    pickFile();
                }
            });
            return;
        }
        if (Routes.store(this).crowded(Routes.now())) {
            drawPick();
            return;
        }
        picked.clear();
        wanted = null;
        RouteStore.Route open = openId != null ? Routes.store(this).get(openId) : null;
        if (open != null) {
            drawRoute(open);
            return;
        }
        openId = null;
        if (diary) {
            drawDiary();
            return;
        }
        boolean setup = connecting || associating || picking;
        if ((edgePage || watchPage) && !setup && screen == Screens.Screen.HOME) {
            if (heartPage) {
                drawHeart();
                return;
            }
            if (watchPage) {
                drawWatch();
            } else {
                drawEdge();
            }
            return;
        }
        if (heartPage && !associating && noEdge(screen)) {
            shown = screen;
            drawHeart();
            return;
        }
        if (screen == Screens.Screen.HOME) {
            problemPage = false;
        } else if (!setup && !problemPage && (!Routes.store(this).list().isEmpty() || undo())) {
            shown = Screens.Screen.HOME;
            drawHome(Screens.shortly(screen));
            return;
        }
        if (picking && (screen == Screens.Screen.HOME || screen == Screens.Screen.BACKGROUND)) {
            screen = Screens.Screen.PICK;
        }
        if (associating && Store.address(this) == null) {
            screen = Screens.Screen.START;     // behind Android's dialog
        }
        boolean fixed = shown == Screens.Screen.PERMISSION || shown == Screens.Screen.BLUETOOTH_OFF || shown == Screens.Screen.NO_EDGE;
        shown = screen;
        if (fixed && screen == Screens.Screen.PICK && connecting && !associating) {
            step();
            return;
        }
        draw(screen);
    }

    private void draw(Screens.Screen screen) {
        if (screen == Screens.Screen.HOME) {
            drawHome(null);
            return;
        }
        String line = null;
        if (screen == Screens.Screen.PERMISSION && !shouldShowRequestPermissionRationale(BT)) {
            line = Screens.PERMISSION_IN_SETTINGS;
        } else if (screen == Screens.Screen.PICK) {
            line = associating ? Screens.LOOKING : Screens.PICK_HINT;
        } else if (screen == Screens.Screen.START) {
            line = associating ? Screens.LOOKING : Screens.START_LINE;
        } else if (screen == Screens.Screen.NO_EDGE) {
            line = Screens.NO_EDGE_LINE;
        }
        List<BluetoothDevice> devices = screen == Screens.Screen.PICK ? paired() : new ArrayList<BluetoothDevice>();
        String beat = noEdge(screen) ? beat() : "";
        String key = screen + "|" + line + "|" + devices + "|" + associating + "|" + beat + unsure();
        if (!fresh(key)) {
            return;
        }
        switch (screen) {
            case START:
                page(Screens.START, line, devices, Screens.CONNECT, new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        if (!associating) {
                            connect();
                        }
                    }
                });
                break;
            case PERMISSION:
                page(Screens.PERMISSION, line, devices, Screens.ALLOW, new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        allowTapped = true;
                        askPermissions();
                    }
                });
                break;
            case BLUETOOTH_OFF:
                page(Screens.BLUETOOTH_OFF, line, devices, Screens.TURN_ON, new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        enableBluetooth();
                    }
                });
                break;
            case NO_EDGE:
                page(Screens.NO_EDGE, line, devices, Screens.OPEN_GARMIN, new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        openGarmin();
                    }
                });
                break;
            case PICK:
                page(Screens.PICK, line, devices, null, null);
                break;
            case BACKGROUND:
                page(Screens.BACKGROUND, line, devices, Screens.LET_ME_RUN, new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        askBackground();
                    }
                });
                break;
            default:
                break;
        }
    }

    /** Is this something else than what is on the screen? Then it is about to be drawn. */
    private boolean fresh(String key) {
        if (key.equals(drawn)) {
            return false;
        }
        drawn = key;
        String now = key.substring(0, Math.max(0, key.indexOf('|')));
        pageScroll = now.equals("home") ? homeScroll : now.equals(page) ? pageScroll : 0;
        page = now;
        return true;
    }

    private void single(String title, String line, String action, View.OnClickListener click) {
        if (fresh(title + "|" + line)) {
            page(title, line, new ArrayList<BluetoothDevice>(), action, click);
        }
    }

    private boolean undo() {
        return !deleted.isEmpty() && System.currentTimeMillis() - deletedAt < UNDO_MS;
    }

    /** Off the list at once; the bar with Undo is the only question. One more within its time joins the ones before. */
    private void delete(List<RouteStore.Route> routes) {
        if (!undo()) {
            deleted.clear();
        }
        for (RouteStore.Route r : routes) {
            picked.remove(r.id);
            RouteStore.Route gone = Routes.store(this).delete(r.id);
            if (gone != null) {
                deleted.add(gone);
            }
        }
        deletedAt = System.currentTimeMillis();
        openId = null;
        refresh();
    }

    private String connection() {
        SharedPreferences p = Store.prefs(this);
        return Screens.connection(EdgeService.connected(), p.getLong("asked", 0), System.currentTimeMillis());
    }

    /** problem = null: the way to the Edge is fine. */
    private void drawHome(final String problem) {
        List<RouteStore.Route> routes = Routes.store(this).list();
        String line = problem != null ? problem : connection();
        boolean undo = undo();
        final SharedPreferences prefs = Store.prefs(this);
        String has = prefs.getBoolean("watch", false) ? prefs.getString("watchHas", "") : null;      // null = no watch app here
        List<WatchCourses.Item> wanted = has != null ? Routes.watch(this).wanted() : new ArrayList<WatchCourses.Item>();
        int waiting = has != null ? Routes.watch(this).waiting(has) : 0;
        StringBuilder key = new StringBuilder("home|" + line + "|" + undo + has + waiting + deleted.size());
        for (RouteStore.Route r : routes) {
            key.append('|').append(r.id).append(r.name).append(r.off).append(r.taken);
        }
        if (!fresh(key.toString())) {
            return;
        }
        LinearLayout box = column();
        LinearLayout top = row();
        top.setPadding(dp(14), dp(10), dp(14), dp(6));
        boolean here = problem == null && "Connected".equals(line);
        top.addView(tile(Screens.EDGE, line, problem != null ? ORANGE : here ? GREEN : GREY, new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                edgePage = problem == null;
                problemPage = problem != null;
                refresh();
            }
        }), new LinearLayout.LayoutParams(0, -1, 1));
        if (has != null) {
            LinearLayout.LayoutParams second = new LinearLayout.LayoutParams(0, -1, 1);
            second.leftMargin = dp(10);
            top.addView(tile(Screens.WATCH, Screens.watchState(waiting), waiting == 0 ? GREEN : AMBER, new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    watchPage = true;
                    refresh();
                }
            }), second);
        }
        box.addView(top);
        if (routes.isEmpty()) {
            TextView t = label(Screens.EMPTY, headline, 58, Color.WHITE);
            t.setLineSpacing(0, 0.9f);
            box.addView(t, at(SIDE, 36));
            box.addView(label(Screens.EMPTY_LINE, text, 17, GREY), at(SIDE, 16));
        }
        for (final RouteStore.Route r : routes) {
            LinearLayout item = column();
            item.setPadding(0, dp(14), 0, dp(18));
            item.addView(new ProfileView(this, r, false), new LinearLayout.LayoutParams(-1, dp(80)));
            TextView name = label(r.name, text, 22, Color.WHITE);
            name.setSingleLine(true);
            name.setEllipsize(TextUtils.TruncateAt.END);
            item.addView(name, at(SIDE, 8));
            int n = r.climbs().size();
            item.addView(label(numbers(r) + (n > 0 ? "    " + n + (n == 1 ? " climb" : " climbs") : ""), text, 16, GREY), at(SIDE, 2));
            item.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    openId = r.id;
                    refresh();
                }
            });
            item.addView(chips(r, has, wanted), at(SIDE, 8));
            box.addView(swipeToDelete(item, r));
        }
        if (routes.size() > 1) {
            final List<RouteStore.Route> all = routes;
            TextView del = label(Screens.DELETE_ALL, text, 16, RED);
            del.setGravity(Gravity.CENTER_VERTICAL);
            del.setMinHeight(dp(52));
            del.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    delete(all);
                }
            });
            box.addView(del, at(SIDE, 8));
        }
        View add = button(Screens.ADD, new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                pickFile();
            }
        });
        if (undo) {                               // above the button, never in its place
            LinearLayout both = column();
            both.addView(undoBar());
            both.addView(add, at(0, 12));
            add = both;
        }
        show(box, add);
    }

    private static String numbers(RouteStore.Route r) {
        return Screens.km(r.len) + "    " + r.asc + " m up";
    }

    private View undoBar() {
        LinearLayout bar = row();
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setBackground(rounded(LINE));
        bar.setMinimumHeight(dp(64));
        TextView t = label(Screens.deleted(deleted.get(0).name, deleted.size()), text, 17, Color.WHITE);
        t.setSingleLine(true);
        t.setEllipsize(TextUtils.TruncateAt.MIDDLE);
        t.setPadding(dp(18), 0, 0, 0);
        bar.addView(t, new LinearLayout.LayoutParams(0, -2, 1));
        TextView u = label(Screens.UNDO, text, 17, ORANGE);
        u.setGravity(Gravity.CENTER);
        u.setPadding(dp(18), 0, dp(18), 0);
        u.setMinHeight(dp(64));
        u.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                try {
                    for (RouteStore.Route r : deleted) {
                        r.taken = false;
                        Routes.store(MainActivity.this).put(r);
                    }
                } catch (IOException e) {
                    trouble = Screens.NOT_SAVED;
                    troubleLine = Screens.NOT_SAVED_LINE;
                }
                deleted.clear();
                Routes.surfaces(MainActivity.this);
                refresh();
            }
        });
        bar.addView(u);
        swipeAway(bar);
        h.postDelayed(new Runnable() {
            @Override
            public void run() {
                refresh();
            }
        }, Math.max(0, UNDO_MS - (System.currentTimeMillis() - deletedAt)) + 50);
        return bar;
    }

    /** A swipe to either side puts the bar away (and gives the Undo up); less than a third of its width slides back. */
    private void swipeAway(final View bar) {
        bar.setOnTouchListener(new View.OnTouchListener() {
            private float from;

            @Override
            public boolean onTouch(View v, MotionEvent e) {
                float dx = e.getRawX() - from;
                if (e.getActionMasked() == MotionEvent.ACTION_DOWN) {
                    from = e.getRawX();
                    v.getParent().requestDisallowInterceptTouchEvent(true);
                } else if (e.getActionMasked() == MotionEvent.ACTION_MOVE) {
                    v.setTranslationX(dx);
                    v.setAlpha(Math.max(0, 1 - Math.abs(dx) / v.getWidth()));
                } else if (e.getActionMasked() == MotionEvent.ACTION_UP && Math.abs(dx) > v.getWidth() / 3f) {
                    deleted.clear();
                    refresh();
                } else {
                    v.animate().translationX(0).alpha(1);
                }
                return true;
            }
        });
    }

    /** A swipe to the left uncovers a red bin; let go past a third of the width and the route is gone, less slides back. */
    private View swipeToDelete(final View item, final RouteStore.Route r) {
        FrameLayout both = new FrameLayout(this);
        final View red = new View(this) {
            @Override
            protected void onDraw(Canvas c) {
                c.drawColor(RED);
                Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
                p.setColor(Color.WHITE);
                float x = getWidth() - dp(52), y = getHeight() / 2f - dp(14);
                c.drawRect(x + dp(8), y, x + dp(16), y + dp(3), p);                   // handle, lid, can
                c.drawRect(x, y + dp(3), x + dp(24), y + dp(6), p);
                c.drawRect(x + dp(3), y + dp(8), x + dp(21), y + dp(28), p);
                p.setColor(RED);
                for (int i = 0; i < 3; i++) {
                    c.drawRect(x + dp(7 + 4 * i), y + dp(11), x + dp(9 + 4 * i), y + dp(25), p);
                }
            }
        };
        red.setVisibility(View.INVISIBLE);
        both.addView(red, new FrameLayout.LayoutParams(-1, -1));
        item.setBackgroundColor(Color.BLACK);
        both.addView(item, new FrameLayout.LayoutParams(-1, -2));
        final int slop = ViewConfiguration.get(this).getScaledTouchSlop();
        item.setOnTouchListener(new View.OnTouchListener() {
            private float x, y;
            private boolean swiping;

            @Override
            public boolean onTouch(View v, MotionEvent e) {
                float dx = Math.min(0, e.getRawX() - x);
                switch (e.getActionMasked()) {
                    case MotionEvent.ACTION_DOWN:
                        x = e.getRawX();
                        y = e.getRawY();
                        swiping = false;
                        return false;                  // still a tap or a scroll
                    case MotionEvent.ACTION_MOVE:
                        if (!swiping && -dx > slop && -dx > 2 * Math.abs(e.getRawY() - y)) {
                            swiping = true;
                            red.setVisibility(View.VISIBLE);
                            v.getParent().requestDisallowInterceptTouchEvent(true);
                            v.setPressed(false);
                            v.cancelLongPress();
                        }
                        if (swiping) {
                            v.setTranslationX(dx);
                        }
                        return swiping;
                    default:
                        if (!swiping) {
                            return false;
                        }
                        swiping = false;
                        v.setPressed(false);
                        if (e.getActionMasked() == MotionEvent.ACTION_UP && -dx > v.getWidth() / 3f) {
                            delete(java.util.Collections.singletonList(r));
                        } else {
                            v.animate().translationX(0);
                        }
                        return true;
                }
            }
        });
        return both;
    }

    private void drawRoute(final RouteStore.Route r) {
        SharedPreferences prefs = Store.prefs(this);
        String has = prefs.getBoolean("watch", false) ? prefs.getString("watchHas", "") : null;
        List<WatchCourses.Item> wantedCourses = has != null ? Routes.watch(this).wanted() : new ArrayList<WatchCourses.Item>();
        if (!fresh("route-" + r.id + "|" + r.name + r.surface + r.taken + r.off + has)) {
            return;
        }
        LinearLayout box = column();
        box.addView(back(Screens.ROUTES), at(SIDE, 0));
        TextView name = label(r.name, headline, 42, Color.WHITE);
        name.setLineSpacing(0, 0.92f);
        box.addView(name, at(SIDE, 0));
        box.addView(label(numbers(r), text, 19, GREY), at(SIDE, 4));
        LinearLayout.LayoutParams big = new LinearLayout.LayoutParams(-1, dp(210));
        big.topMargin = dp(20);
        box.addView(new ProfileView(this, r, true), big);
        box.addView(label("\u25b2 " + r.hi + " m    \u25bc " + r.lo + " m", text, 16, GREY), at(SIDE, 8));
        box.addView(chips(r, has, wantedCourses), at(SIDE, 20));
        box.addView(label(Screens.onEdge(r.taken, !r.off), text, 17, GREY), at(SIDE, 12));
        if (Screens.watch(false, true, true).equals(watchMark(r, has, wantedCourses))) {
            box.addView(label(Screens.WATCH_OPEN, text, 17, GREY), at(SIDE, 6));
        }
        if (r.s == null) {
            box.addView(label(RouteStore.FAILED.equals(r.surface) ? Screens.SURFACE_FAILED : Screens.SURFACE_WAIT, text, 17, GREY), at(SIDE, 10));
        } else {
            box.addView(label("SURFACE", text, 15, 0xffe2e2e2), at(SIDE, 28));
            surface(box, r);
        }
        List<Profile.Climb> climbs = r.climbs();
        if (climbs.isEmpty()) {
            box.addView(label(Screens.NO_CLIMBS, text, 17, GREY), at(SIDE, 24));
        } else {
            box.addView(label(climbs.size() + (climbs.size() == 1 ? " CLIMB" : " CLIMBS"), text, 15, 0xffe2e2e2), at(SIDE, 28));
            for (int i = 0; i < climbs.size(); i++) {
                climb(box, i + 1, climbs.get(i));
            }
        }
        TextView del = label(Screens.DELETE, text, 16, RED);
        del.setGravity(Gravity.CENTER_VERTICAL);
        del.setMinHeight(dp(52));
        del.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                delete(java.util.Collections.singletonList(r));
            }
        });
        box.addView(del, at(SIDE, 18));
        show(box, !r.off ? null : button(Screens.TO_FRONT, new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                try {
                    Routes.store(MainActivity.this).toFront(r.id, Routes.now());
                    wanted = r.id;
                } catch (IOException e) {
                    trouble = Screens.NOT_SAVED;
                    troubleLine = Screens.NOT_SAVED_LINE;
                }
                refresh();
            }
        }));
    }

    /** The state of a device, the same everywhere: a dot and the word, both in the colour of the state. */
    private View status(String s, int color, int size) {
        return label("\u25cf " + s, text, size, color);
    }

    private View tile(String name, String state, int color, View.OnClickListener click) {
        LinearLayout t = row();
        t.setGravity(Gravity.CENTER_VERTICAL);
        t.setBackground(rounded(ROW));
        t.setPadding(dp(14), dp(10), dp(12), dp(10));
        t.setMinimumHeight(dp(68));
        LinearLayout words = new LinearLayout(this);
        words.setOrientation(LinearLayout.VERTICAL);
        words.addView(label(name, text, 20, Color.WHITE));
        words.addView(status(state, color, 14));
        t.addView(words, new LinearLayout.LayoutParams(0, -2, 1));
        t.addView(label("\u203a", text, 24, GREY));
        t.setOnClickListener(click);
        return t;
    }

    /** null = the rider has no watch app. */
    private String watchMark(RouteStore.Route r, String has, List<WatchCourses.Item> wanted) {
        if (has == null) {
            return null;
        }
        boolean want = false, there = false;
        for (WatchCourses.Item w : wanted) {
            if (w.id.equals(r.id)) {
                want = true;
                there = ("," + has + ",").contains("," + w.key + ",");
            }
        }
        return Screens.watch(there, Routes.watch(this).has(r.id), want);
    }

    private View chips(RouteStore.Route r, String has, List<WatchCourses.Item> wanted) {
        LinearLayout line = row();
        String watch = watchMark(r, has, wanted);
        line.addView(chip(Screens.mark(r.taken, !r.off)));
        if (watch != null) {
            LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(-2, -2);
            p.leftMargin = dp(8);
            line.addView(chip(watch), p);
        }
        return line;
    }

    /** The device in white; the check mark green, "off" grey, anything else not done yet in amber. */
    private View chip(String s) {
        int at = s.indexOf(' ');
        SpannableString t = new SpannableString(s);
        t.setSpan(new ForegroundColorSpan(s.endsWith("\u2713") ? GREEN : s.endsWith(": off") ? GREY : AMBER), at + 1, s.length(), 0);
        TextView v = label("", text, 14, Color.WHITE);
        v.setText(t);
        v.setPadding(dp(9), dp(3), dp(9), dp(4));
        GradientDrawable g = new GradientDrawable();
        g.setCornerRadius(dp(8));
        g.setStroke(dp(1), 0xff3a3d44);
        v.setBackground(g);
        return v;
    }

    private void drawWatch() {
        SharedPreferences p = Store.prefs(this);
        BluetoothDevice watch = has(BT) ? WatchHeart.find() : null;
        String name = watch != null && watch.getName() != null ? watch.getName() : Screens.WATCH;
        int waiting = Routes.watch(this).waiting(p.getString("watchHas", ""));
        String state = Screens.watchState(waiting), checked = Screens.checked(p.getLong("watchAsked", 0), System.currentTimeMillis());
        HeartLink heart = EdgeService.heart();
        String beat = Screens.heartShort(EdgeService.heartWanted(this), heart != null && heart.listening(), heart != null ? heart.bpm() : 0);
        if (!fresh("watch|" + name + state + checked + beat + unsure())) {
            return;
        }
        LinearLayout box = column();
        box.addView(back(Screens.ROUTES), at(SIDE, 0));
        box.addView(label(name, headline, 42, Color.WHITE), at(SIDE, 0));
        box.addView(status(state, waiting == 0 ? GREEN : AMBER, 17), at(SIDE, 4));
        box.addView(label(checked, text, 17, GREY), at(SIDE, 4));
        box.addView(rule(), ruled(34));
        box.addView(heartRow(beat), at(SIDE, 0));
        show(box, logRow());
    }

    private View state(String s, boolean there, int size) {
        LinearLayout line = row();
        line.setGravity(Gravity.CENTER_VERTICAL);
        line.addView(dot(there ? GREEN : 0xff5a5a5a), new LinearLayout.LayoutParams(dp(10), dp(10)));
        TextView t = label(s, text, size, there ? Color.WHITE : GREY);
        t.setPadding(dp(10), 0, 0, 0);
        line.addView(t);
        return line;
    }

    /** More routes than the Edge can take: nothing else until the rider has picked some or deleted the rest. */
    private void drawPick() {
        final RouteStore store = Routes.store(this);
        final long now = Routes.now();
        List<RouteStore.Route> routes = store.chosen();
        final List<RouteStore.Route> ticked = new ArrayList<RouteStore.Route>();
        for (RouteStore.Route r : routes) {
            if (r.id.equals(wanted) && !picked.contains(r.id)) {
                picked.add(r.id);
                wanted = null;
            }
            if (picked.contains(r.id)) {
                ticked.add(r);
            }
        }
        StringBuilder key = new StringBuilder("pick|" + picked + undo() + deleted.size());
        for (RouteStore.Route r : store.list()) {
            key.append('|').append(r.id).append(r.off);
        }
        if (!fresh(key.toString())) {
            return;
        }
        LinearLayout box = column();
        TextView title = label(Screens.PICK_ROUTES, headline, 42, Color.WHITE);
        title.setLineSpacing(0, 0.92f);
        box.addView(title, at(SIDE, 36));
        box.addView(label(Screens.PICK_ROUTES_LINE, text, 17, GREY), at(SIDE, 8));
        for (final RouteStore.Route r : store.list()) {
            final boolean on = picked.contains(r.id);
            List<RouteStore.Route> with = new ArrayList<RouteStore.Route>(ticked);
            with.add(r);
            final boolean room = on || store.whole(with, now);
            LinearLayout item = row();
            item.setGravity(Gravity.CENTER_VERTICAL);
            item.setPadding(dp(SIDE), dp(14), dp(SIDE), dp(14));
            TextView tick = label(on ? "\u2713" : "", text, 18, INK);
            tick.setGravity(Gravity.CENTER);
            tick.setBackground(rounded(on ? GREEN : LINE));
            item.addView(tick, new LinearLayout.LayoutParams(dp(32), dp(32)));
            LinearLayout about = column();
            about.setPadding(dp(14), 0, dp(10), 0);
            about.addView(label(r.name, text, 19, room ? Color.WHITE : GREY));
            about.addView(label(room ? numbers(r) : Screens.NO_ROOM, text, 15, GREY));
            item.addView(about, new LinearLayout.LayoutParams(0, -2, 1));
            TextView del = label(Screens.DELETE.split(" ")[0], text, 15, RED);
            del.setGravity(Gravity.CENTER);
            del.setMinWidth(dp(56));
            del.setMinHeight(dp(52));
            del.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    delete(java.util.Collections.singletonList(r));
                }
            });
            item.addView(del);
            item.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    if (on) {
                        picked.remove(r.id);
                    } else if (room) {
                        picked.add(r.id);
                    }
                    refresh();
                }
            });
            box.addView(item);
        }
        View send = picked.isEmpty() ? null : button(Screens.SEND, new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                try {
                    store.choose(picked);
                    openId = null;
                } catch (IOException e) {
                    trouble = Screens.NOT_SAVED;
                    troubleLine = Screens.NOT_SAVED_LINE;
                }
                refresh();
            }
        });
        if (undo()) {
            LinearLayout both = column();
            both.addView(undoBar());
            if (send != null) {
                both.addView(send, at(0, 12));
            }
            send = both;
        }
        show(box, send);
    }

    /** How much of each surface, the longest first, two in a row. */
    private void surface(LinearLayout box, RouteStore.Route r) {
        String cats = "ARGTU";
        String[] names = {"asphalt", "cobbles", "gravel", "trail", "unknown"};
        int[] sum = new int[cats.length()];
        for (int[] run : Surface.decode(r.s)) {
            sum[Math.max(0, cats.indexOf(run[0]))] += run[1];
        }
        LinearLayout pair = null;
        for (int n = 0; n < sum.length; n++) {
            int best = 0;
            for (int i = 1; i < sum.length; i++) {
                best = sum[i] > sum[best] ? i : best;
            }
            if (sum[best] <= 0) {
                break;
            }
            if (n % 2 == 0) {
                pair = row();
                box.addView(pair, at(SIDE, 8));
            }
            LinearLayout one = row();
            one.setGravity(Gravity.CENTER_VERTICAL);
            View chip = new View(this);
            GradientDrawable g = rounded(ProfileView.color(cats.charAt(best)));
            g.setCornerRadius(dp(3));
            chip.setBackground(g);
            one.addView(chip, new LinearLayout.LayoutParams(dp(12), dp(12)));
            TextView t = label(Screens.km(sum[best] * 10) + " " + names[best], text, 16, Color.WHITE);
            t.setPadding(dp(8), 0, 0, 0);
            one.addView(t);
            pair.addView(one, new LinearLayout.LayoutParams(0, -2, 1));
            sum[best] = 0;
        }
        if (pair != null && pair.getChildCount() == 1) {
            pair.addView(new View(this), new LinearLayout.LayoutParams(0, 1, 1));
        }
    }

    private void climb(LinearLayout box, int n, Profile.Climb c) {
        View line = new View(this);
        line.setBackgroundColor(LINE);
        LinearLayout.LayoutParams p = at(SIDE, n == 1 ? 8 : 12);
        p.height = dp(1);
        box.addView(line, p);
        LinearLayout all = row();
        TextView number = label("#" + n, text, 15, GREY);
        number.setMinWidth(dp(40));
        all.addView(number);
        LinearLayout left = column(), right = column();
        left.addView(label(Screens.km(c.len) + " \u00b7 " + c.gain + " m up", text, 18, Color.WHITE));
        left.addView(label(Screens.km(c.start) + " from start", text, 15, GREY));
        TextView avg = label(String.format(Locale.US, "%.1f%%", c.gain * 100.0 / Math.max(1, c.len)), text, 18, Color.WHITE);
        TextView max = label(c.max + "% max", text, 15, GREY);
        avg.setGravity(Gravity.END);
        max.setGravity(Gravity.END);
        right.addView(avg, new LinearLayout.LayoutParams(-1, -2));
        right.addView(max, new LinearLayout.LayoutParams(-1, -2));
        all.addView(left, new LinearLayout.LayoutParams(0, -2, 1));
        all.addView(right);
        box.addView(all, at(SIDE, 10));
    }

    private void drawEdge() {
        SharedPreferences p = Store.prefs(this);
        String line = connection(), asked = Screens.ago(p.getLong("asked", 0), System.currentTimeMillis());
        boolean on = EdgeService.heartWanted(this);
        HeartLink heart = EdgeService.heart();
        boolean listening = heart != null && heart.listening();
        String beat = Screens.heartShort(on, listening, heart != null ? heart.bpm() : 0);
        if (!fresh("edge|" + line + asked + beat + unsure())) {
            return;
        }
        LinearLayout box = column();
        box.addView(back(Screens.ROUTES), at(SIDE, 0));
        box.addView(label(p.getString("name", Screens.EDGE), headline, 42, Color.WHITE), at(SIDE, 0));
        box.addView(status(line, "Connected".equals(line) ? GREEN : GREY, 17), at(SIDE, 4));
        box.addView(label(asked, text, 17, GREY), at(SIDE, 4));
        boolean heartHere = !p.getBoolean("watch", false);
        if (heartHere) {
            box.addView(rule(), ruled(34));
            box.addView(heartRow(beat), at(SIDE, 0));
        }
        nav(box, Screens.ANOTHER, heartHere ? 0 : 34, new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                picking = true;
                refresh();
            }
        });
        show(box, logRow());
    }

    private View heartRow(String beat) {
        LinearLayout entry = row();
        entry.setGravity(Gravity.CENTER_VERTICAL);
        entry.setMinimumHeight(dp(ROW_HIGH));
        entry.addView(label(Screens.HEART, text, 19, Color.WHITE), new LinearLayout.LayoutParams(0, -2, 1));
        if (beat.endsWith("bpm")) {
            LinearLayout.LayoutParams d = new LinearLayout.LayoutParams(dp(10), dp(10));
            d.rightMargin = dp(8);
            entry.addView(dot(unsure() ? AMBER : GREEN), d);
        }
        entry.addView(label(beat + " \u203a", text, 19, !"Off".equals(beat) ? Color.WHITE : GREY));
        entry.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                heartPage = true;
                heartTried = false;
                refresh();
            }
        });
        return entry;
    }

    // ---- heart rate from the watch: what it is, no watch, the step on the Edge, the number

    private void drawHeart() {
        final boolean on = EdgeService.heartWanted(this);
        boolean watch = WatchHeart.find() != null;
        HeartLink heart = EdgeService.heart();
        boolean listening = heart != null && heart.listening();
        int bpm = listening ? heart.bpm() : 0;
        boolean sure = listening && heart.confirmed();
        Screens.Heart which = Screens.heart(on, heartTried, watch, HeartStrap.known(this));
        if (!fresh("heart|" + which + on + listening + sure + bpm)) {
            return;
        }
        LinearLayout box = column();
        box.addView(back(watchPage ? Screens.WATCH : edgePage ? Store.prefs(this).getString("name", Screens.EDGE) : Screens.BACK), at(SIDE, 0));
        box.addView(label(Screens.HEART_TITLE, headline, 42, Color.WHITE), at(SIDE, 0));
        boolean running = on && which != Screens.Heart.NO_WATCH;
        String state = which == Screens.Heart.NO_WATCH ? Screens.NO_WATCH_STATE : !running ? Screens.OFF : Screens.heartNow(listening, sure, bpm);
        box.addView(status(state, which == Screens.Heart.EXPLAIN ? GREY : running && bpm > 0 && sure ? GREEN : AMBER, 17), at(SIDE, 4));
        box.addView(chain(), at(SIDE, 22));
        box.addView(label(Screens.HEART_LINE, text, 17, GREY), at(SIDE, 14));
        View bottom;
        if (which == Screens.Heart.NO_WATCH) {
            box.addView(label(Screens.NO_WATCH, text, 19, Color.WHITE), at(SIDE, 30));
            if (on) {
                link(box, Screens.HEART_OFF, 34, heartOff());
            }
            bottom = button(Screens.OPEN_GARMIN, new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    openGarmin();
                }
            });
        } else if (which == Screens.Heart.EXPLAIN) {
            bottom = button(Screens.HEART_ON, new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    heartOn();
                }
            });
        } else {
            if (which == Screens.Heart.STEPS) {
                box.addView(label(Screens.STEPS_TITLE, text, 19, Color.WHITE), at(SIDE, 30));
                BluetoothAdapter a = BluetoothAdapter.getDefaultAdapter();
                String[] steps = Screens.steps(a != null ? a.getName() : null);
                for (int i = 0; i < steps.length; i++) {
                    LinearLayout step = row();
                    step.setGravity(Gravity.CENTER_VERTICAL);
                    step.setMinimumHeight(dp(52));
                    step.addView(label(String.valueOf(i + 1), text, 19, ORANGE), new LinearLayout.LayoutParams(dp(28), -2));
                    step.addView(label(steps[i], text, 19, Color.WHITE), new LinearLayout.LayoutParams(0, -2, 1));
                    box.addView(step, at(SIDE, 0));
                    box.addView(rule(), ruled(0));
                }
            } else if (bpm > 0) {
                box.addView(label(sure ? Screens.HEART_GOES : Screens.HEART_UNSURE, text, 19, Color.WHITE), at(SIDE, 30));
            }
            Button off = button(Screens.HEART_OFF, heartOff());
            off.setBackground(rounded(ROW));
            off.setTextColor(Color.WHITE);
            bottom = off;
        }
        show(box, bottom);
    }

    /** The way of the heart rate. The app is needed on the phone only, and the picture says so. */
    private View chain() {
        String[][] ends = {{"Watch", "no app"}, {"Phone", "Unf*cked"}, {"Edge", "no app"}};
        LinearLayout line = row();
        line.setGravity(Gravity.CENTER_VERTICAL);
        for (int i = 0; i < ends.length; i++) {
            if (i > 0) {
                TextView arrow = label("\u2192", text, 20, GREY);
                arrow.setPadding(dp(6), 0, dp(6), 0);
                line.addView(arrow);
            }
            LinearLayout end = column();
            end.setGravity(Gravity.CENTER_HORIZONTAL);
            end.setPadding(0, dp(10), 0, dp(10));
            GradientDrawable g = rounded(ROW);
            if (i == 1) {
                g.setStroke(dp(1), ORANGE);
            }
            end.setBackground(g);
            end.addView(label(ends[i][0], text, 19, Color.WHITE), new LinearLayout.LayoutParams(-2, -2));
            end.addView(label(ends[i][1], text, 14, i == 1 ? ORANGE : GREY), new LinearLayout.LayoutParams(-2, -2));
            line.addView(end, new LinearLayout.LayoutParams(0, -2, 1));
        }
        return line;
    }

    private void heartOn() {
        heartTried = true;
        if (WatchHeart.find() != null) {
            if (!has(HeartLink.ADVERTISE)) {      // same group as Nearby devices: Android is expected to say yes by itself
                requestPermissions(new String[] {HeartLink.ADVERTISE}, HEART);
                return;
            }
            EdgeService.setHeart(this, true);
            allowBackground();
        }
        refresh();
    }

    /** With a chosen Edge the setup chain has asked already; without one nobody has. */
    private void allowBackground() {
        if (Store.address(this) == null && !backgroundAllowed()) {
            askBackground();
        }
    }

    private static boolean noEdge(Screens.Screen s) {
        return s == Screens.Screen.NO_EDGE || s == Screens.Screen.PICK;
    }

    private String beat() {
        HeartLink heart = EdgeService.heart();
        return Screens.heartShort(EdgeService.heartWanted(this), heart != null && heart.listening(), heart != null ? heart.bpm() : 0);
    }

    /** A number that the Edge may not take. */
    private boolean unsure() {
        HeartLink heart = EdgeService.heart();
        return heart != null && heart.listening() && !heart.confirmed();
    }

    private View.OnClickListener heartOff() {
        return new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                EdgeService.setHeart(MainActivity.this, false);
                heartPage = false;
                refresh();
            }
        };
    }

    private View rule() {
        View v = new View(this);
        v.setBackgroundColor(LINE);
        return v;
    }

    private LinearLayout.LayoutParams ruled(int top) {
        LinearLayout.LayoutParams p = at(SIDE, top);
        p.height = dp(1);
        return p;
    }

    private void link(LinearLayout box, String s, int top, View.OnClickListener click) {
        box.addView(rule(), ruled(top));
        TextView t = label(s, text, 19, Color.WHITE);
        t.setGravity(Gravity.CENTER_VERTICAL);
        t.setMinHeight(dp(60));
        t.setOnClickListener(click);
        box.addView(t, at(SIDE, 0));
    }

    /** A row that opens something: the name on the left, the arrow at the right end, as in the heart rate row. */
    private void nav(LinearLayout box, String s, int top, View.OnClickListener click) {
        box.addView(rule(), ruled(top));
        LinearLayout line = row();
        line.setGravity(Gravity.CENTER_VERTICAL);
        line.setMinimumHeight(dp(ROW_HIGH));
        line.addView(label(s, text, 19, Color.WHITE), new LinearLayout.LayoutParams(0, -2, 1));
        line.addView(label("\u203a", text, 19, GREY));
        line.setOnClickListener(click);
        box.addView(line, at(SIDE, 0));
    }

    private View back(String s) {
        TextView t = label("\u2039 " + s, text, 16, GREY);
        t.setGravity(Gravity.CENTER_VERTICAL);
        t.setMinHeight(dp(56));
        t.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                onBackPressed();
            }
        });
        return t;
    }

    private View dot(int color) {
        View v = new View(this);
        GradientDrawable g = new GradientDrawable();
        g.setShape(GradientDrawable.OVAL);
        g.setColor(color);
        v.setBackground(g);
        return v;
    }

    private LinearLayout row() {
        LinearLayout l = new LinearLayout(this);
        l.setOrientation(LinearLayout.HORIZONTAL);
        return l;
    }

    private LinearLayout.LayoutParams at(int side, int top) {
        LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(-1, -2);
        p.setMargins(dp(side), dp(top), dp(side), 0);
        return p;
    }

    private View logRow() {
        LinearLayout box = column();
        nav(box, Screens.DIARY, 0, new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                diary = true;
                refresh();
            }
        });
        return box;
    }

    private void drawDiary() {
        final String log = Store.prefs(this).getString("log", "");
        String key = "diary|" + log;
        if (!fresh(key)) {
            return;
        }
        LinearLayout all = column();
        all.setPadding(0, dp(8), 0, dp(36));
        all.addView(back(watchPage ? Screens.WATCH : Screens.EDGE), at(SIDE, 0));
        all.addView(label(Screens.DIARY, headline, 42, Color.WHITE), at(SIDE, 0));
        ScrollView inside = new ScrollView(this);
        inside.addView(label(log, Typeface.DEFAULT, 13, GREY));
        inside.setPadding(dp(14), dp(10), dp(14), dp(10));
        inside.setBackground(rounded(ROW));
        LinearLayout.LayoutParams frame = new LinearLayout.LayoutParams(-1, 0, 1);
        frame.setMargins(dp(SIDE), dp(12), dp(SIDE), 0);
        all.addView(inside, frame);
        all.addView(button(Screens.COPY_LOG, new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                ((ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText(Screens.DIARY, log));
            }
        }), at(SIDE, 16));
        scroll = null;
        FrameLayout root = new FrameLayout(this);
        root.setFitsSystemWindows(true);
        root.setBackgroundColor(Color.BLACK);
        root.addView(all);
        setContentView(root);
        root.requestApplyInsets();
    }

    /** The one style: a big headline, maybe a small grey line (and the device list), maybe one orange button at the bottom. */
    private void page(String title, String line, List<BluetoothDevice> devices, String action, View.OnClickListener click) {
        LinearLayout box = column();
        box.setPadding(dp(32), 0, dp(32), 0);
        TextView t = label(title, headline, 60, Color.WHITE);
        float widest = getResources().getDisplayMetrics().widthPixels * 0.19f;     // large font settings must not break words
        t.setTextSize(TypedValue.COMPLEX_UNIT_PX, Math.min(t.getTextSize(), widest));
        if (title.indexOf('\n') >= 0) {     // the line breaks are chosen: every line stays in one piece
            float room = getResources().getDisplayMetrics().widthPixels - 2 * dp(32) - dp(2), need = 0;
            for (String part : title.split("\n")) {
                need = Math.max(need, t.getPaint().measureText(part));
            }
            t.setTextSize(TypedValue.COMPLEX_UNIT_PX, t.getTextSize() * Math.min(1, room / need));
        }
        t.setLineSpacing(0, 0.9f);
        t.setPadding(0, getResources().getDisplayMetrics().heightPixels / 8, 0, 0);
        if (Store.address(this) != null) {
            t.setOnLongClickListener(new View.OnLongClickListener() {
                @Override
                public boolean onLongClick(View v) {
                    diary = true;
                    refresh();
                    return true;
                }
            });
        }
        box.addView(t);
        if (line != null) {
            TextView l = label(line, text, 17, GREY);
            l.setPadding(0, dp(16), 0, dp(8));
            box.addView(l);
        }
        for (final BluetoothDevice d : devices) {
            TextView row = label(name(d), text, 20, Color.WHITE);
            row.setBackground(rounded(ROW));
            row.setPadding(dp(18), dp(16), dp(18), dp(16));
            row.setFocusable(true);
            row.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    if (!associating) {
                        associate(d.getAddress(), name(d));
                        refresh();
                    }
                }
            });
            LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(-1, -2);
            p.topMargin = dp(10);
            box.addView(row, p);
        }
        if (noEdge(shown)) {     // the heart rate needs no Edge in Garmin Connect
            LinearLayout.LayoutParams above = new LinearLayout.LayoutParams(-1, dp(1));
            above.topMargin = dp(34);
            box.addView(rule(), above);
            box.addView(heartRow(beat()));
        }
        show(box, action != null ? button(action, click) : null);
    }

    private void show(LinearLayout content, View bottom) {
        ScrollView s = new ScrollView(this);
        s.addView(content);
        s.setVerticalScrollBarEnabled(false);
        scroll = s;
        LinearLayout all = new LinearLayout(this);
        all.setOrientation(LinearLayout.VERTICAL);
        all.setPadding(0, dp(8), 0, bottom != null ? dp(36) : 0);
        all.addView(s, new LinearLayout.LayoutParams(-1, 0, 1));
        if (bottom != null) {
            all.addView(bottom, at(bottom instanceof Button ? SIDE : 0, 16));
        }
        FrameLayout root = new FrameLayout(this);     // keeps clear of the system bars
        root.setFitsSystemWindows(true);
        root.setBackgroundColor(Color.BLACK);
        root.addView(all);
        setContentView(root);
        final ScrollView view = s;
        final int y = pageScroll;
        if (y > 0) {
            s.post(new Runnable() {
                @Override
                public void run() {
                    view.scrollTo(0, y);
                }
            });
        }
        root.requestApplyInsets();
    }

    private LinearLayout column() {
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        return box;
    }

    private TextView label(String s, Typeface face, int sp, int color) {
        TextView t = new TextView(this);
        t.setText(s);
        t.setTypeface(face);
        t.setTextSize(sp);
        t.setTextColor(color);
        return t;
    }

    private Button button(String s, View.OnClickListener l) {
        Button b = new Button(this);
        b.setText(s);
        b.setAllCaps(false);
        b.setTypeface(text);
        b.setTextSize(20);
        b.setTextColor(INK);
        b.setGravity(Gravity.CENTER);
        b.setBackground(rounded(ORANGE));
        b.setStateListAnimator(null);
        b.setMinHeight(dp(64));
        b.setPadding(dp(16), dp(12), dp(16), dp(12));
        b.setOnClickListener(l);
        return b;
    }

    private GradientDrawable rounded(int color) {
        GradientDrawable d = new GradientDrawable();
        d.setColor(color);
        d.setCornerRadius(dp(14));
        return d;
    }

    private int dp(int v) {
        return Math.round(v * getResources().getDisplayMetrics().density);
    }
}
