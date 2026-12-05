package app.wird.alarm;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** Re-registers every alarm after reboot, app update, clock change or time zone change. */
public class BootReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context c, Intent i) {
        try { Scheduler.armAll(c); } catch (Exception ignored) {}
    }
}
