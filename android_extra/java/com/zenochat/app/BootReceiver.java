package com.zenochat.app;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** يعيد تشغيل خدمة الإشعارات بعد إعادة تشغيل الهاتف أو تحديث التطبيق. */
public class BootReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        try {
            if (context.getSharedPreferences(ZenoBridge.PREFS, Context.MODE_PRIVATE).getBoolean("enabled", false)) {
                ZenoBridge.startService(context);
            }
        } catch (Throwable ignored) { }
    }
}
