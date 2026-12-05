package app.wird.alarm;

import android.app.Activity;
import android.app.AlarmManager;
import android.app.NotificationManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.PowerManager;
import android.provider.Settings;
import android.webkit.JavascriptInterface;
import android.webkit.WebView;
import org.json.JSONObject;

/** Installed from MainActivity.onCreate. Exposes window.AdhanAlarm to the web app. */
public final class Hook {
    private Hook() {}

    public static void install(Activity a, WebView w) {
        try {
            w.addJavascriptInterface(new Js(a), "AdhanAlarm");
            Scheduler.armAll(a.getApplicationContext());
        } catch (Exception ignored) {}
    }

    static final class Js {
        private final Activity a;
        private final Context c;
        Js(Activity a) { this.a = a; this.c = a.getApplicationContext(); }

        @JavascriptInterface public int schedule(String json) { return Scheduler.setAll(c, json); }

        /** Arms a real alarm clock entry N seconds from now. Returns the epoch ms it will fire at. */
        @JavascriptInterface public String testIn(int seconds) {
            try { return String.valueOf(Scheduler.armTest(c, Math.max(10, seconds))); } catch (Exception e) { return "0"; }
        }

        @JavascriptInterface public boolean isPlaying() { return AdhanService.isPlaying(); }

        @JavascriptInterface public void stop() { AdhanService.stop(c); }

        @JavascriptInterface public String manufacturer() { return String.valueOf(Build.MANUFACTURER).toLowerCase(); }

        @JavascriptInterface public String status() {
            JSONObject o = new JSONObject();
            try {
                o.put("sdk", Build.VERSION.SDK_INT);
                o.put("brand", String.valueOf(Build.MANUFACTURER).toLowerCase());
                NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
                o.put("notif", nm.areNotificationsEnabled());
                boolean fs = true;
                if (Build.VERSION.SDK_INT >= 34) fs = nm.canUseFullScreenIntent();
                o.put("fullscreen", fs);
                boolean bat = true;
                if (Build.VERSION.SDK_INT >= 23) bat = ((PowerManager) c.getSystemService(Context.POWER_SERVICE)).isIgnoringBatteryOptimizations(c.getPackageName());
                o.put("battery", bat);
                boolean ex = true;
                if (Build.VERSION.SDK_INT >= 31) ex = ((AlarmManager) c.getSystemService(Context.ALARM_SERVICE)).canScheduleExactAlarms();
                o.put("exact", ex);
                o.put("overlay", Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(c));
                o.put("next", Scheduler.nextMs(c));
                o.put("count", Scheduler.prefs(c).getInt(Scheduler.K_COUNT, 0));
            } catch (Exception ignored) {}
            return o.toString();
        }

        @JavascriptInterface public void openBatteryExemption() {
            try {
                if (Build.VERSION.SDK_INT >= 23) {
                    Intent i = new Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:" + c.getPackageName()));
                    start(i);
                }
            } catch (Exception e) { openAppDetails(); }
        }

        @JavascriptInterface public void openNotificationSettings() {
            try {
                Intent i = new Intent(Build.VERSION.SDK_INT >= 26 ? Settings.ACTION_APP_NOTIFICATION_SETTINGS : "android.settings.APP_NOTIFICATION_SETTINGS");
                i.putExtra("android.provider.extra.APP_PACKAGE", c.getPackageName());
                start(i);
            } catch (Exception e) { openAppDetails(); }
        }

        @JavascriptInterface public void openFullScreenSettings() {
            try {
                if (Build.VERSION.SDK_INT >= 34) start(new Intent("android.settings.MANAGE_APP_USE_FULL_SCREEN_INTENT", Uri.parse("package:" + c.getPackageName())));
                else openAppDetails();
            } catch (Exception e) { openAppDetails(); }
        }

        @JavascriptInterface public void openExactAlarmSettings() {
            try {
                if (Build.VERSION.SDK_INT >= 31) start(new Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:" + c.getPackageName())));
                else openAppDetails();
            } catch (Exception e) { openAppDetails(); }
        }

        @JavascriptInterface public void openAppDetails() {
            try { start(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + c.getPackageName()))); } catch (Exception ignored) {}
        }

        /** Opens the maker's own auto-start / background screen when we know it. Falls back to app details. */
        @JavascriptInterface public boolean openOemSettings() {
            String[][] list = {
                {"com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"},
                {"com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"},
                {"com.coloros.safecenter", "com.coloros.safecenter.startupapp.StartupAppListActivity"},
                {"com.oppo.safe", "com.oppo.safe.permission.startup.StartupAppListActivity"},
                {"com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"},
                {"com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"},
                {"com.samsung.android.lool", "com.samsung.android.sm.battery.ui.BatteryActivity"},
                {"com.samsung.android.sm_cn", "com.samsung.android.sm.ui.battery.BatteryActivity"},
                {"com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"},
                {"com.transsion.phonemaster", "com.cyin.himgr.autostart.AutoStartActivity"},
            };
            for (String[] p : list) {
                try {
                    Intent i = new Intent().setComponent(new ComponentName(p[0], p[1]));
                    if (c.getPackageManager().resolveActivity(i, 0) != null) { start(i); return true; }
                } catch (Exception ignored) {}
            }
            openAppDetails();
            return false;
        }

        private void start(Intent i) {
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            a.startActivity(i);
        }
    }
}
