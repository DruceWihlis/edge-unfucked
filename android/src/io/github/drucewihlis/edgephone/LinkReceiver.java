package io.github.drucewihlis.edgephone;

import android.bluetooth.BluetoothDevice;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** The second way to wake up: Bluetooth connected to (or lost) the chosen Edge. */
public final class LinkReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context c, Intent i) {
        BluetoothDevice d = i.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE);
        String mine = Store.address(c);
        if (d == null || mine == null || !mine.equalsIgnoreCase(d.getAddress())) {
            return;
        }
        if (BluetoothDevice.ACTION_ACL_CONNECTED.equals(i.getAction())) {
            EdgeService.start(c, "Bluetooth connected", true);
        } else if (BluetoothDevice.ACTION_ACL_DISCONNECTED.equals(i.getAction())) {
            EdgeService.gone();
        }
    }
}
