package android.companion;
public abstract class CompanionDeviceService extends android.app.Service {
    public void onDeviceAppeared(String address) {}
    public void onDeviceDisappeared(String address) {}
    @Override public final android.os.IBinder onBind(android.content.Intent i) { return null; }
}
