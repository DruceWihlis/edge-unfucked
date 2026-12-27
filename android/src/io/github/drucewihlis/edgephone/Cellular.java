package io.github.drucewihlis.edgephone;

import android.content.Context;
import android.telephony.SignalStrength;
import android.telephony.TelephonyCallback;
import android.telephony.TelephonyDisplayInfo;
import android.telephony.TelephonyManager;
import java.util.concurrent.Executor;

/**
 * The cellular signal and network of the phone for the Edge. The level needs no permission; the network type needs
 * READ_BASIC_PHONE_STATE (a normal permission, Android 13+; on Android 12 the Edge gets the level alone). A 5G that runs on top of
 * LTE only shows in the display info. Called by reflection where the API 23 headers of the small build lack the method.
 */
final class Cellular {
    private final TelephonyManager phone;
    private volatile int override;
    private Object callback;

    private final class Display extends TelephonyCallback implements TelephonyCallback.DisplayInfoListener {
        @Override
        public void onDisplayInfoChanged(TelephonyDisplayInfo info) {
            override = info.getOverrideNetworkType();
        }
    }

    Cellular(Context c) {
        phone = (TelephonyManager) c.getSystemService(Context.TELEPHONY_SERVICE);
    }

    void start(final Context c) {
        try {
            Object cb = new Display();
            Executor main = (Executor) Context.class.getMethod("getMainExecutor").invoke(c);
            TelephonyManager.class.getMethod("registerTelephonyCallback", Executor.class, TelephonyCallback.class).invoke(phone, main, cb);
            callback = cb;
        } catch (Exception e) {
            // not allowed or not there: a 5G on top of LTE reads as 4G
        }
    }

    void stop() {
        try {
            if (callback != null) {
                TelephonyManager.class.getMethod("unregisterTelephonyCallback", TelephonyCallback.class).invoke(phone, callback);
            }
        } catch (Exception e) {
            // the service is going away anyway
        }
        callback = null;
    }

    /** 0..4, -1 = no SIM or unknown. No signal (airplane mode, no coverage) is 0. */
    int level() {
        try {
            if (phone.getSimState() != TelephonyManager.SIM_STATE_READY) {
                return -1;
            }
            SignalStrength s = (SignalStrength) TelephonyManager.class.getMethod("getSignalStrength").invoke(phone);
            return s == null ? 0 : Math.max(0, Math.min(4, s.getLevel()));
        } catch (Exception e) {
            return -1;
        }
    }

    String network() {
        try {
            int type = (Integer) TelephonyManager.class.getMethod("getDataNetworkType").invoke(phone);
            return Network.name(type, override);
        } catch (Exception e) {      // no permission
            return "";
        }
    }
}
