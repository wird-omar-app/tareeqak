package app.wird.alarm;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** Fires from the alarm clock. Starts the foreground service that plays the adhan. */
public class AlarmReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context c, Intent i) {
        long ms = i.getLongExtra("ms", 0);
        String k = i.getStringExtra("k");
        String name = i.getStringExtra("n");
        long now = System.currentTimeMillis();
        boolean test = "test".equals(k);
        // Ignore alarms delivered very late (for example after the phone was off).
        if (ms > 0 && now - ms > 10 * 60 * 1000L) return;
        long mute = c.getSharedPreferences("wird_native", Context.MODE_PRIVATE).getLong("mute_until", 0);
        if (!test && mute > now) return;
        Intent s = new Intent(c, AdhanService.class).setAction(AdhanService.ACTION_PLAY);
        s.putExtra("k", k).putExtra("n", name);
        try {
            if (android.os.Build.VERSION.SDK_INT >= 26) c.startForegroundService(s);
            else c.startService(s);
        } catch (Exception e) {
            AdhanService.postFallback(c, k, name);
        }
    }
}
