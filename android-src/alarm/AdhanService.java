package app.wird.alarm;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.media.AudioAttributes;
import android.media.AudioManager;
import android.media.MediaPlayer;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.os.PowerManager;
import android.provider.Settings;

/** Foreground service: plays the adhan on the alarm stream and shows the "قوم صلي" screen. */
public class AdhanService extends Service {
    public static final String ACTION_PLAY = "app.wird.alarm.PLAY";
    public static final String ACTION_STOP = "app.wird.alarm.STOP";
    static final String CH = "adhan_alarm_v1";
    static final int NID = 4711;
    static volatile boolean playing = false;

    private MediaPlayer mp;
    private PowerManager.WakeLock wl;
    private final Handler h = new Handler(Looper.getMainLooper());
    private final Runnable timeout = new Runnable() { public void run() { stopAll(); } };

    public static boolean isPlaying() { return playing; }

    static void ensureChannel(Context c) {
        if (Build.VERSION.SDK_INT < 26) return;
        NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
        if (nm.getNotificationChannel(CH) != null) return;
        NotificationChannel ch = new NotificationChannel(CH, "منبه الأذان", NotificationManager.IMPORTANCE_HIGH);
        ch.setDescription("يشغّل الأذان وقت الصلاة حتى والتطبيق مقفول");
        ch.setSound(null, null);
        ch.enableVibration(true);
        ch.setBypassDnd(true);
        ch.setLockscreenVisibility(Notification.VISIBILITY_PUBLIC);
        nm.createNotificationChannel(ch);
    }

    static int smallIcon(Context c) {
        int id = c.getResources().getIdentifier("ic_stat_icon", "drawable", c.getPackageName());
        return id != 0 ? id : c.getApplicationInfo().icon;
    }

    static PendingIntent openPi(Context c, String k) {
        Intent i = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
        if (i == null) i = new Intent();
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        i.putExtra("prayer", k == null ? "" : k);
        int f = PendingIntent.FLAG_UPDATE_CURRENT;
        if (Build.VERSION.SDK_INT >= 23) f |= PendingIntent.FLAG_IMMUTABLE;
        return PendingIntent.getActivity(c, 4712, i, f);
    }

    static Notification build(Context c, String k, String name, boolean withStop) {
        String body = "test".equals(k) ? "ده اختبار المنبه. لو سمعت الأذان يبقى المنبه شغال." : "حان الآن موعد صلاة " + name + ". اللي في إيدك يستنى.";
        Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(c, CH) : new Notification.Builder(c);
        b.setSmallIcon(smallIcon(c)).setContentTitle("قوم صلي").setContentText(body)
         .setCategory(Notification.CATEGORY_ALARM).setPriority(Notification.PRIORITY_MAX)
         .setOngoing(withStop).setAutoCancel(!withStop).setVisibility(Notification.VISIBILITY_PUBLIC)
         .setContentIntent(openPi(c, k)).setFullScreenIntent(openPi(c, k), true);
        if (withStop) {
            Intent st = new Intent(c, AdhanService.class).setAction(ACTION_STOP);
            int f = PendingIntent.FLAG_UPDATE_CURRENT;
            if (Build.VERSION.SDK_INT >= 23) f |= PendingIntent.FLAG_IMMUTABLE;
            PendingIntent sp = Build.VERSION.SDK_INT >= 26 ? PendingIntent.getForegroundService(c, 4713, st, f) : PendingIntent.getService(c, 4713, st, f);
            b.addAction(new Notification.Action.Builder(null, "إيقاف الأذان", sp).build());
        }
        return b.build();
    }

    /** Used only when the service could not start: a loud notification with the app's own sound. */
    static void postFallback(Context c, String k, String name) {
        try {
            ensureChannel(c);
            NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
            nm.notify(NID + 1, build(c, k, name, false));
        } catch (Exception ignored) {}
    }

    @Override public IBinder onBind(Intent i) { return null; }

    @Override
    public int onStartCommand(Intent i, int flags, int startId) {
        if (i != null && ACTION_STOP.equals(i.getAction())) { stopAll(); return START_NOT_STICKY; }
        String k = i == null ? "" : i.getStringExtra("k");
        String name = i == null ? "" : i.getStringExtra("n");
        ensureChannel(this);
        Notification n = build(this, k, name, true);
        try {
            if (Build.VERSION.SDK_INT >= 29) startForeground(NID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK);
            else startForeground(NID, n);
        } catch (Exception e) {
            postFallback(this, k, name);
            stopSelf();
            return START_NOT_STICKY;
        }
        try {
            PowerManager pm = (PowerManager) getSystemService(Context.POWER_SERVICE);
            wl = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "wird:adhan");
            wl.acquire(6 * 60 * 1000L);
        } catch (Exception ignored) {}
        play();
        // Bring the "قوم صلي" screen up when the phone allows it. The full screen intent covers the other cases.
        try {
            boolean canOverlay = Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(this);
            if (canOverlay || Build.VERSION.SDK_INT < 29) openPi(this, k).send();
        } catch (Exception ignored) {}
        h.removeCallbacks(timeout);
        h.postDelayed(timeout, 5 * 60 * 1000L);
        return START_NOT_STICKY;
    }

    private void play() {
        try {
            if (mp != null) { mp.release(); mp = null; }
            int res = getResources().getIdentifier("adhan2", "raw", getPackageName());
            if (res == 0) return;
            AudioManager am = (AudioManager) getSystemService(Context.AUDIO_SERVICE);
            try {
                int max = am.getStreamMaxVolume(AudioManager.STREAM_ALARM);
                if (am.getStreamVolume(AudioManager.STREAM_ALARM) < Math.round(max * 0.6f)) am.setStreamVolume(AudioManager.STREAM_ALARM, Math.round(max * 0.6f), 0);
            } catch (Exception ignored) {}
            AudioAttributes aa = new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build();
            mp = new MediaPlayer();
            mp.setAudioAttributes(aa);
            Uri u = Uri.parse("android.resource://" + getPackageName() + "/" + res);
            mp.setDataSource(this, u);
            mp.setLooping(false);
            mp.setOnCompletionListener(new MediaPlayer.OnCompletionListener() {
                public void onCompletion(MediaPlayer m) { stopAll(); }
            });
            mp.setOnErrorListener(new MediaPlayer.OnErrorListener() {
                public boolean onError(MediaPlayer m, int w, int e) { stopAll(); return true; }
            });
            mp.prepare();
            mp.start();
            playing = true;
        } catch (Exception e) {
            playing = false;
        }
    }

    void stopAll() {
        playing = false;
        h.removeCallbacks(timeout);
        try { if (mp != null) { mp.stop(); } } catch (Exception ignored) {}
        try { if (mp != null) { mp.release(); } } catch (Exception ignored) {}
        mp = null;
        try { if (wl != null && wl.isHeld()) wl.release(); } catch (Exception ignored) {}
        try { stopForeground(true); } catch (Exception ignored) {}
        stopSelf();
    }

    @Override public void onDestroy() { playing = false; try { if (mp != null) mp.release(); } catch (Exception ignored) {} super.onDestroy(); }

    public static void stop(Context c) {
        try { c.startService(new Intent(c, AdhanService.class).setAction(ACTION_STOP)); } catch (Exception ignored) {}
    }
}
