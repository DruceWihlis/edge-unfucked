package android.companion;
public final class CompanionDeviceManager {
    public abstract static class Callback {
        public void onDeviceFound(android.content.IntentSender s) {}
        public abstract void onFailure(CharSequence error);
    }
    public void associate(AssociationRequest r, Callback c, android.os.Handler h) {}
    public void startObservingDevicePresence(String address) {}
}
