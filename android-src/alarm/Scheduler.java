package app.wird.alarm;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import org.json.JSONArray;

/** Keeps the list of prayer alarms and registers each one with AlarmManager.setAlarmClock. */
public final class Scheduler {
    static final String PREFS = "wird_alarm";
    static final String K_LIST = "list";
    static final String K_COUNT = "count";
    static final int BASE = 7000;
    static final int MAX = 120;
    public static final String ACTION_FIRE = "app.wird.alarm.FIRE";

    private Scheduler() {}

    static SharedPreferences prefs(Context c) {
        return c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    static PendingIntent pi(Context c, int code, long ms, String key, String name) {
        Intent i = new Intent(c, AlarmReceiver.class).setAction(ACTION_FIRE);
        i.putExtra("ms", ms).putExtra("k", key == null ? "" : key).putExtra("n", name == null ? "" : name);
        int f = PendingIntent.FLAG_UPDATE_CURRENT;
        if (android.os.Build.VERSION.SDK_INT >= 23) f |= PendingIntent.FLAG_IMMUTABLE;
        return PendingIntent.getBroadcast(c, code, i, f);
    }

    static PendingIntent showPi(Context c) {
        Intent i = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
        if (i == null) i = new Intent();
        int f = PendingIntent.FLAG_UPDATE_CURRENT;
        if (android.os.Build.VERSION.SDK_INT >= 23) f |= PendingIntent.FLAG_IMMUTABLE;
        return PendingIntent.getActivity(c, 6999, i, f);
    }

    /** Replace all stored alarms with this list: [[epochMs, key, arabicName], ...]. Returns how many were armed. */
    public static int setAll(Context c, String json) {
        prefs(c).edit().putString(K_LIST, json == null ? "[]" : json).apply();
        return armAll(c);
    }

    /** Cancel what we armed before, then arm every future entry from the stored list. */
    public static synchronized int armAll(Context c) {
        AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
        if (am == null) return 0;
        SharedPreferences p = prefs(c);
        int old = p.getInt(K_COUNT, 0);
        for (int n = 0; n < old; n++) {
            try { am.cancel(pi(c, BASE + n, 0, "", "")); } catch (Exception ignored) {}
        }
        int armed = 0;
        long now = System.currentTimeMillis();
        try {
            JSONArray a = new JSONArray(p.getString(K_LIST, "[]"));
            for (int n = 0; n < a.length() && armed < MAX; n++) {
                JSONArray e = a.getJSONArray(n);
                long ms = e.getLong(0);
                if (ms <= now + 1000) continue;
                String k = e.length() > 1 ? e.getString(1) : "";
                String name = e.length() > 2 ? e.getString(2) : "";
                try {
                    am.setAlarmClock(new AlarmManager.AlarmClockInfo(ms, showPi(c)), pi(c, BASE + armed, ms, k, name));
                    armed++;
                } catch (Exception ex) {
                    break;
                }
            }
        } catch (Exception ignored) {}
        p.edit().putInt(K_COUNT, armed).apply();
        return armed;
    }

    /** Next stored alarm time in the future, or 0. */
    public static long nextMs(Context c) {
        long now = System.currentTimeMillis(), best = 0;
        try {
            JSONArray a = new JSONArray(prefs(c).getString(K_LIST, "[]"));
            for (int n = 0; n < a.length(); n++) {
                long ms = a.getJSONArray(n).getLong(0);
                if (ms > now && (best == 0 || ms < best)) best = ms;
            }
        } catch (Exception ignored) {}
        return best;
    }

    /** Arm one extra alarm (used by the test button) without touching the stored list. */
    public static long armTest(Context c, int seconds) {
        AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
        long ms = System.currentTimeMillis() + seconds * 1000L;
        am.setAlarmClock(new AlarmManager.AlarmClockInfo(ms, showPi(c)), pi(c, 6990, ms, "test", "التجربة"));
        return ms;
    }
}
