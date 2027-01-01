package io.github.drucewihlis.edgephone;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** After a restart of the phone or an update of the app: the heart rate sensor must be there before the Edge looks for it. */
public final class StartReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context c, Intent i) {
        String a = i.getAction();
        if ((Intent.ACTION_BOOT_COMPLETED.equals(a) || Intent.ACTION_MY_PACKAGE_REPLACED.equals(a)) && EdgeService.heartWanted(c)) {
            EdgeService.start(c, Intent.ACTION_BOOT_COMPLETED.equals(a) ? "phone restarted" : "app updated", false);
        }
    }
}
