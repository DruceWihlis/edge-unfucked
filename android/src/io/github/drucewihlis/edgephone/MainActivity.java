package io.github.drucewihlis.edgephone;

import android.app.Activity;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.companion.AssociationRequest;
import android.companion.BluetoothDeviceFilter;
import android.companion.CompanionDeviceManager;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.IntentSender;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.PowerManager;
import android.provider.Settings;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;

/**
 * One tap on "Connect Edge" runs the whole setup (permissions, the Edge, Android's companion dialog, background). After that the app is
 * never needed: if something breaks, it shows that one problem and one button. A long press on the headline opens the diary.
 */
public final class MainActivity extends Activity {
    private static final String BT = "android.permission.BLUETOOTH_CONNECT";
    private static final String GARMIN = "com.garmin.android.apps.connectmobile";
    private static final int PERMISSIONS = 1, PAIR = 2, ENABLE_BT = 3;
    private static final int ORANGE = 0xffff8f1f, INK = 0xff07090c, GREY = 0xff9a9a9a, ROW = 0xff1c1e22;

    private boolean connecting;      // the setup chain is running
    private boolean picking;         // "Choose another Edge"
    private boolean diary;
    private boolean associating;     // waiting for Android's companion dialog
    private boolean allowTapped;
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
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (has(BT)) {
            EdgeService.start(this, "app opened", false);
        }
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
        if (diary) {
            diary = false;
        } else if (picking) {
            picking = false;
        } else if (connecting) {
            connecting = false;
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
        if (diary) {
            drawDiary();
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
        String line = null;
        if (screen == Screens.Screen.HOME) {
            SharedPreferences p = Store.prefs(this);
            line = Screens.connection(p.getString("name", "your Edge"), EdgeService.connected(), p.getLong("asked", 0),
                    System.currentTimeMillis());
        } else if (screen == Screens.Screen.PERMISSION && !shouldShowRequestPermissionRationale(BT)) {
            line = Screens.PERMISSION_IN_SETTINGS;
        } else if (screen == Screens.Screen.PICK) {
            line = associating ? Screens.LOOKING : Screens.PICK_HINT;
        } else if (screen == Screens.Screen.START) {
            line = associating ? Screens.LOOKING : Screens.START_LINE;
        } else if (screen == Screens.Screen.NO_EDGE) {
            line = Screens.NO_EDGE_LINE;
        }
        List<BluetoothDevice> devices = screen == Screens.Screen.PICK ? paired() : new ArrayList<BluetoothDevice>();
        String key = screen + "|" + line + "|" + devices + "|" + associating;
        if (key.equals(drawn)) {
            return;
        }
        drawn = key;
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
                page(Screens.HOME, line, devices, null, null);
        }
    }

    private void drawDiary() {
        String log = Store.prefs(this).getString("log", "");
        String key = "diary|" + log;
        if (key.equals(drawn)) {
            return;
        }
        drawn = key;
        LinearLayout box = column();
        box.addView(label(Screens.DIARY, headline, 40, Color.WHITE));
        TextView t = label(log, Typeface.DEFAULT, 13, GREY);
        t.setPadding(0, dp(12), 0, dp(12));
        box.addView(t);
        show(box, button(Screens.ANOTHER, new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                diary = false;
                picking = true;
                refresh();
            }
        }));
    }

    /** The one style: a big headline, maybe a small grey line (and the device list), maybe one orange button at the bottom. */
    private void page(String title, String line, List<BluetoothDevice> devices, String action, View.OnClickListener click) {
        LinearLayout box = column();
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
        show(box, action != null ? button(action, click) : null);
    }

    private void show(LinearLayout content, Button button) {
        ScrollView s = new ScrollView(this);
        s.addView(content);
        LinearLayout all = new LinearLayout(this);
        all.setOrientation(LinearLayout.VERTICAL);
        all.setPadding(dp(32), dp(8), dp(32), dp(36));
        all.addView(s, new LinearLayout.LayoutParams(-1, 0, 1));
        if (button != null) {
            LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(-1, -2);
            p.topMargin = dp(16);
            all.addView(button, p);
        }
        FrameLayout root = new FrameLayout(this);     // keeps clear of the system bars
        root.setFitsSystemWindows(true);
        root.setBackgroundColor(Color.BLACK);
        root.addView(all);
        setContentView(root);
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
