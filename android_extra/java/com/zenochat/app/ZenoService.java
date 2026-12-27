package com.zenochat.app;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.ServiceInfo;
import android.media.AudioAttributes;
import android.media.RingtoneManager;
import android.net.Uri;
import android.os.Build;
import android.os.IBinder;
import android.os.PowerManager;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** خدمة أمامية تسأل الخادم عن الجديد وتعرض إشعارات الرسائل والمكالمات حتى والتطبيق مغلق. */
public class ZenoService extends Service {
    static volatile boolean running = false;

    static final String CH_BG = "zeno_bg";
    static final String CH_MSG = "zeno_msg_v2";
    static final String CH_MSG_QUIET = "zeno_msg_quiet_v2";
    static final String CH_CALL = "zeno_call";
    static final int ID_BG = 1;
    static final int ID_CALL = 2;
    static final Map<String, List<String>> LINES = new HashMap<>();
    static final Map<String, Integer> COUNTS = new HashMap<>();

    private Thread worker;
    private PowerManager.WakeLock wake;

    @Override
    public IBinder onBind(Intent intent) { return null; }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        createChannels(this);
        Notification n = bgNotification();
        try {
            if (Build.VERSION.SDK_INT >= 34) {
                startForeground(ID_BG, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE);
            } else {
                startForeground(ID_BG, n);
            }
        } catch (Throwable t) {
            stopSelf();
            return START_NOT_STICKY;
        }
        if (!running) {
            running = true;
            try {
                PowerManager pm = (PowerManager) getSystemService(Context.POWER_SERVICE);
                wake = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "zenochat:poll");
                wake.setReferenceCounted(false);
                wake.acquire();
            } catch (Throwable ignored) { }
            worker = new Thread(this::loop, "zeno-poll");
            worker.start();
        }
        return START_STICKY;
    }

    @Override
    public void onDestroy() {
        running = false;
        if (worker != null) worker.interrupt();
        try { if (wake != null && wake.isHeld()) wake.release(); } catch (Throwable ignored) { }
        super.onDestroy();
    }

    private SharedPreferences prefs() {
        return getSharedPreferences(ZenoBridge.PREFS, Context.MODE_PRIVATE);
    }

    private void loop() {
        int failures = 0;
        while (running) {
            try {
                SharedPreferences p = prefs();
                if (!p.getBoolean("enabled", false)) break;
                boolean ok = poll(p);
                failures = ok ? 0 : failures + 1;
            } catch (InterruptedException e) {
                break;
            } catch (Throwable t) {
                failures++;
            }
            try {
                long wait = failures == 0 ? (prefs().getBoolean("fg", false) ? 12000 : 7000) : Math.min(60000, 8000L * (failures + 1));
                Thread.sleep(wait);
            } catch (InterruptedException e) {
                break;
            }
        }
        running = false;
        stopSelf();
    }

    /** true عند النجاح. */
    private boolean poll(SharedPreferences p) throws Exception {
        String url = p.getString("url", "");
        String key = p.getString("key", "");
        String tok = p.getString("tok", "");
        if (url.isEmpty() || tok.isEmpty()) return false;
        HttpURLConnection c = (HttpURLConnection) new URL(url + "/rest/v1/rpc/push_poll").openConnection();
        try {
            c.setRequestMethod("POST");
            c.setConnectTimeout(10000);
            c.setReadTimeout(15000);
            c.setDoOutput(true);
            c.setRequestProperty("apikey", key);
            c.setRequestProperty("Authorization", "Bearer " + key);
            c.setRequestProperty("Content-Type", "application/json");
            byte[] body = new JSONObject().put("tok", tok).toString().getBytes("UTF-8");
            try (OutputStream os = c.getOutputStream()) { os.write(body); }
            if (c.getResponseCode() != 200) return false;
            StringBuilder sb = new StringBuilder();
            try (InputStream is = c.getInputStream()) {
                byte[] buf = new byte[4096];
                int n;
                while ((n = is.read(buf)) > 0) sb.append(new String(buf, 0, n, "UTF-8"));
            }
            JSONObject r = new JSONObject(sb.toString());
            if (!r.optBoolean("ok", false)) {
                // الجهاز غير مسجّل في الخادم (تسجيل خروج): نتوقف
                p.edit().putBoolean("enabled", false).apply();
                return true;
            }
            boolean fg = p.getBoolean("fg", false);
            JSONArray calls = r.optJSONArray("calls");
            if (calls != null && !fg) {
                for (int i = 0; i < calls.length(); i++) showCall(calls.getJSONObject(i).optString("name", ""));
            }
            JSONArray msgs = r.optJSONArray("msgs");
            if (msgs != null && !fg) {
                for (int i = 0; i < msgs.length(); i++) showMessage(msgs.getJSONObject(i), p);
            }
            return true;
        } finally {
            c.disconnect();
        }
    }

    // ------------------------------------------------------------------ إشعارات

    static void createChannels(Context c) {
        if (Build.VERSION.SDK_INT < 26) return;
        NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
        NotificationChannel bg = new NotificationChannel(CH_BG, "ZenoChat متصل", NotificationManager.IMPORTANCE_MIN);
        bg.setShowBadge(false);
        nm.createNotificationChannel(bg);

        // القنوات القديمة قد تكون بأهمية منخفضة (لا تُرفع بعد إنشائها) فنحذفها وننشئ جديدة
        try { nm.deleteNotificationChannel("zeno_msg"); nm.deleteNotificationChannel("zeno_msg_quiet"); } catch (Exception e) {}
        NotificationChannel msg = new NotificationChannel(CH_MSG, "الرسائل", NotificationManager.IMPORTANCE_HIGH);
        msg.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION), new AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build());
        msg.setLockscreenVisibility(Notification.VISIBILITY_PUBLIC);
        msg.setShowBadge(true);
        msg.enableLights(true);
        msg.enableVibration(true);
        msg.setVibrationPattern(new long[]{0, 250, 120, 250});
        nm.createNotificationChannel(msg);

        NotificationChannel quiet = new NotificationChannel(CH_MSG_QUIET, "الرسائل (صامت)", NotificationManager.IMPORTANCE_HIGH);
        quiet.setLockscreenVisibility(Notification.VISIBILITY_PUBLIC);
        quiet.setSound(null, null);
        quiet.enableVibration(false);
        nm.createNotificationChannel(quiet);

        NotificationChannel call = new NotificationChannel(CH_CALL, "المكالمات", NotificationManager.IMPORTANCE_HIGH);
        Uri ring = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE);
        call.setSound(ring, new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build());
        call.enableVibration(true);
        call.setVibrationPattern(new long[]{0, 600, 400, 600, 400, 600});
        call.setLockscreenVisibility(Notification.VISIBILITY_PUBLIC);
        nm.createNotificationChannel(call);
    }

    private Notification.Builder builder(String channel) {
        return Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(this, channel) : new Notification.Builder(this);
    }

    private PendingIntent openApp(int req) {
        Intent i = getPackageManager().getLaunchIntentForPackage(getPackageName());
        if (i == null) i = new Intent();
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        int fl = PendingIntent.FLAG_UPDATE_CURRENT | (Build.VERSION.SDK_INT >= 23 ? PendingIntent.FLAG_IMMUTABLE : 0);
        return PendingIntent.getActivity(this, req, i, fl);
    }

    private Notification bgNotification() {
        Notification.Builder b = builder(CH_BG)
                .setSmallIcon(getApplicationInfo().icon)
                .setContentTitle("ZenoChat")
                .setContentText("متصل لاستقبال الرسائل والمكالمات")
                .setOngoing(true)
                .setContentIntent(openApp(0));
        if (Build.VERSION.SDK_INT < 26) b.setPriority(Notification.PRIORITY_MIN);
        return b.build();
    }

    private void showCall(String name) {
        Notification.Builder b = builder(CH_CALL)
                .setSmallIcon(getApplicationInfo().icon)
                .setContentTitle(name.isEmpty() ? "مكالمة واردة" : name)
                .setContentText("مكالمة صوتية واردة…")
                .setCategory(Notification.CATEGORY_CALL)
                .setAutoCancel(true)
                .setContentIntent(openApp(2))
                .setFullScreenIntent(openApp(3), true);
        if (Build.VERSION.SDK_INT >= 26) b.setTimeoutAfter(40000);
        else b.setPriority(Notification.PRIORITY_MAX);
        NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
        nm.notify(ID_CALL, b.build());
    }

    private static String previewOf(JSONObject m) {
        switch (m.optString("kind")) {
            case "image": return "📷 صورة";
            case "sticker": return "🙂 ملصق";
            case "file": return "📎 ملف";
            case "audio": return "🎤 رسالة صوتية";
            case "capsule": return "⏳ كبسولة زمنية";
            case "question": return "❓ " + m.optString("body", "سؤال جديد");
            case "system": return "ℹ️ تحديث في المجموعة";
            default:
                String b = m.optString("body", "");
                if (b.startsWith("e2e1:")) return "🔒 رسالة مشفّرة";
                return b.isEmpty() ? "رسالة جديدة" : b;
        }
    }

    private void showMessage(JSONObject m, SharedPreferences p) {
        String conv = m.optString("conv");
        String sender = m.optString("sender", "");
        String convName = m.isNull("conv_name") ? "" : m.optString("conv_name", "");
        boolean direct = "direct".equals(m.optString("conv_kind"));
        String title = direct || convName.isEmpty() ? (sender.isEmpty() ? "ZenoChat" : sender) : convName;
        String line = direct ? previewOf(m) : (sender.isEmpty() ? "" : sender + ": ") + previewOf(m);

        List<String> lines;
        int count;
        synchronized (LINES) {
            lines = LINES.get(conv);
            if (lines == null) { lines = new ArrayList<>(); LINES.put(conv, lines); }
            lines.add(line);
            if (lines.size() > 6) lines.remove(0);
            Integer c = COUNTS.get(conv);
            count = (c == null ? 0 : c) + 1;
            COUNTS.put(conv, count);
            lines = new ArrayList<>(lines);
        }
        boolean sound = p.getBoolean("sound", true);
        Notification.Builder b = builder(sound ? CH_MSG : CH_MSG_QUIET)
                .setSmallIcon(getApplicationInfo().icon)
                .setContentTitle(title)
                .setContentText(line)
                .setNumber(count)
                .setCategory(Notification.CATEGORY_MESSAGE)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setShowWhen(true)
                .setAutoCancel(true)
                .setContentIntent(openApp(conv.hashCode()));
        if (count > 1) {
            Notification.InboxStyle st = new Notification.InboxStyle();
            for (String s : lines) st.addLine(s);
            st.setSummaryText(count + " رسائل جديدة");
            b.setStyle(st);
        } else {
            b.setStyle(new Notification.BigTextStyle().bigText(line));
        }
        if (Build.VERSION.SDK_INT < 26) {
            b.setPriority(Notification.PRIORITY_HIGH);
            if (sound) b.setDefaults(Notification.DEFAULT_SOUND | (p.getBoolean("vibrate", true) ? Notification.DEFAULT_VIBRATE : 0));
        }
        NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
        nm.notify(conv.hashCode(), b.build());
    }

    /** إشعار تجريبي منبثق (للمطوّر) */
    static void testNotify(Context c) {
        createChannels(c);
        Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(c, CH_MSG) : new Notification.Builder(c);
        b.setSmallIcon(c.getApplicationInfo().icon).setContentTitle("ZenoChat • تجربة")
                .setContentText("هذا إشعار تجريبي منبثق مثل واتساب ✅")
                .setCategory(Notification.CATEGORY_MESSAGE).setVisibility(Notification.VISIBILITY_PUBLIC)
                .setAutoCancel(true);
        if (Build.VERSION.SDK_INT < 26) { b.setPriority(Notification.PRIORITY_HIGH); b.setDefaults(Notification.DEFAULT_ALL); }
        NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
        if (nm != null) nm.notify(987654, b.build());
    }

    static void clearAll(Context c) {
        synchronized (LINES) { LINES.clear(); COUNTS.clear(); }
        NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
        if (nm == null) return;
        nm.cancelAll(); // لا يلمس الإشعار الدائم لأنه إشعار الخدمة الأمامية
    }
}
