package com.zenochat.app;

import android.app.Application;
import android.app.NotificationManager;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Bitmap;
import android.media.MediaMetadataRetriever;
import android.net.Uri;
import java.io.File;
import java.io.FileOutputStream;
import android.os.Build;
import android.os.PowerManager;
import android.provider.Settings;

/** يُستدعى من GDScript عبر JavaClassWrapper (دوال ثابتة ببارامترات بسيطة). */
public final class ZenoBridge {
    static final String PREFS = "zeno_bg";

    private ZenoBridge() {}

    static Context ctx() {
        try {
            Application app = (Application) Class.forName("android.app.ActivityThread")
                    .getMethod("currentApplication").invoke(null);
            return app;
        } catch (Throwable t) {
            return null;
        }
    }

    static SharedPreferences prefs(Context c) {
        return c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    /** يحفظ الإعدادات ويشغّل خدمة الخلفية. */
    public static boolean start(String url, String anonKey, String token, boolean sound, boolean vibrate) {
        Context c = ctx();
        if (c == null) return false;
        prefs(c).edit().putString("url", url).putString("key", anonKey).putString("tok", token)
                .putBoolean("sound", sound).putBoolean("vibrate", vibrate).putBoolean("enabled", true).apply();
        startService(c);
        return true;
    }

    static void startService(Context c) {
        Intent i = new Intent(c, ZenoService.class);
        if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i); else c.startService(i);
    }

    public static void stop() {
        Context c = ctx();
        if (c == null) return;
        prefs(c).edit().putBoolean("enabled", false).remove("tok").apply();
        c.stopService(new Intent(c, ZenoService.class));
        clearNotifications();
    }

    /** التطبيق مفتوح أمام المستخدم: لا نعرض إشعارات. */
    public static void setForeground(boolean fg) {
        Context c = ctx();
        if (c == null) return;
        prefs(c).edit().putBoolean("fg", fg).apply();
        if (fg) clearNotifications();
    }

    public static void clearNotifications() {
        Context c = ctx();
        if (c == null) return;
        ZenoService.clearAll(c);
    }

    public static void testNotification() {
        Context c = ctx();
        if (c != null) ZenoService.testNotify(c);
    }

    public static boolean isRunning() {
        Context c = ctx();
        return c != null && ZenoService.running;
    }

    public static boolean batteryExempt() {
        Context c = ctx();
        if (c == null || Build.VERSION.SDK_INT < 23) return true;
        PowerManager pm = (PowerManager) c.getSystemService(Context.POWER_SERVICE);
        return pm != null && pm.isIgnoringBatteryOptimizations(c.getPackageName());
    }

    /** يطلب استثناء التطبيق من توفير البطارية. */
    public static void requestBatteryExemption() {
        Context c = ctx();
        if (c == null || Build.VERSION.SDK_INT < 23) return;
        try {
            Intent i = new Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:" + c.getPackageName()));
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            c.startActivity(i);
        } catch (Throwable t) {
            openAppSettings();
        }
    }

    /** إعدادات التشغيل التلقائي في شاومي وغيرها، وإلا إعدادات التطبيق. */
    public static void openAutostartSettings() {
        Context c = ctx();
        if (c == null) return;
        String[][] targets = {
                {"com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"},
                {"com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"},
                {"com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"},
                {"com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"},
                {"com.samsung.android.lool", "com.samsung.android.sm.ui.battery.BatteryActivity"},
        };
        for (String[] t : targets) {
            try {
                Intent i = new Intent();
                i.setClassName(t[0], t[1]);
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                c.startActivity(i);
                return;
            } catch (Throwable ignored) { }
        }
        openAppSettings();
    }

    public static void openAppSettings() {
        Context c = ctx();
        if (c == null) return;
        try {
            Intent i = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + c.getPackageName()));
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            c.startActivity(i);
        } catch (Throwable ignored) { }
    }

    public static boolean notificationsAllowed() {
        Context c = ctx();
        if (c == null) return false;
        NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
        return nm != null && (Build.VERSION.SDK_INT < 24 || nm.areNotificationsEnabled());
    }

    /** مدة الفيديو بالمللي ثانية (0 عند الفشل). */
    public static int videoDurationMs(String path) {
        MediaMetadataRetriever r = new MediaMetadataRetriever();
        try {
            r.setDataSource(path);
            String d = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION);
            return d == null ? 0 : (int) Long.parseLong(d);
        } catch (Throwable t) {
            return 0;
        } finally {
            try { r.release(); } catch (Throwable ignored) {}
        }
    }

    /** يستخرج إطارات JPEG من فيديو إلى مجلد. يرجع عدد الإطارات (0 عند الفشل). */
    public static int extractFrames(String path, String outDir, int startMs, int durMs, int fps, int maxSide) {
        MediaMetadataRetriever r = new MediaMetadataRetriever();
        int n = 0;
        try {
            r.setDataSource(path);
            File dir = new File(outDir);
            dir.mkdirs();
            String d = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION);
            long total = d == null ? 0 : Long.parseLong(d);
            long end = Math.min(total, (long) startMs + durMs);
            long step = Math.max(40, 1000 / Math.max(1, fps));
            for (long t = startMs; t < end && n < 120; t += step) {
                Bitmap b = r.getFrameAtTime(t * 1000L, MediaMetadataRetriever.OPTION_CLOSEST);
                if (b == null) continue;
                int w = b.getWidth(), h = b.getHeight();
                float k = Math.min(1f, (float) maxSide / Math.max(w, h));
                if (k < 1f) {
                    Bitmap s = Bitmap.createScaledBitmap(b, Math.max(2, Math.round(w * k)), Math.max(2, Math.round(h * k)), true);
                    b.recycle();
                    b = s;
                }
                FileOutputStream o = new FileOutputStream(new File(dir, String.format("f%03d.jpg", n)));
                b.compress(Bitmap.CompressFormat.JPEG, 88, o);
                o.close();
                b.recycle();
                n++;
            }
        } catch (Throwable t) {
            return n;
        } finally {
            try { r.release(); } catch (Throwable ignored) {}
        }
        return n;
    }
}
