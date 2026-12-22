package io.github.drucewihlis.edgephone;

import android.companion.CompanionDeviceService;

/** Android binds this one when the paired Edge connects, also when the app is not running, and lets it go when the Edge leaves. */
public final class PresenceService extends CompanionDeviceService {
    @Override
    public void onDeviceAppeared(String address) {
        EdgeService.start(this, "Android saw the Edge", true);
    }

    @Override
    public void onDeviceDisappeared(String address) {
        EdgeService.gone();
    }
}
