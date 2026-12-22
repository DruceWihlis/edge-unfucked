package io.github.drucewihlis.edgephone;

import android.app.Notification;
import android.app.NotificationManager;
import android.content.Context;
import android.content.Intent;

/** The few Android 8+ calls missing from the API 23 headers this app is compiled with (tools/build_apk.sh). minSdk is 31, so they exist. */
final class Api {
    static void startForegroundService(Context c, Intent i) {
        call(Context.class, c, "startForegroundService", new Class<?>[] {Intent.class}, i);
    }

    /** A channel without sound, icon in the status bar or badge. */
    static Notification.Builder quietNotification(Context c, String id, String name) {
        try {
            Class<?> ch = Class.forName("android.app.NotificationChannel");
            Object channel = ch.getConstructor(String.class, CharSequence.class, int.class).newInstance(id, name, 1);   // IMPORTANCE_MIN
            ch.getMethod("setShowBadge", boolean.class).invoke(channel, false);
            call(NotificationManager.class, c.getSystemService(Context.NOTIFICATION_SERVICE), "createNotificationChannel", new Class<?>[] {ch}, channel);
            return Notification.Builder.class.getConstructor(Context.class, String.class).newInstance(c, id);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException(e);
        }
    }

    private static void call(Class<?> cls, Object on, String method, Class<?>[] types, Object arg) {
        try {
            cls.getMethod(method, types).invoke(on, arg);
        } catch (java.lang.reflect.InvocationTargetException e) {
            if (e.getCause() instanceof RuntimeException) {
                throw (RuntimeException) e.getCause();
            }
            throw new IllegalStateException(e.getCause());
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException(e);
        }
    }

    private Api() {
    }
}
