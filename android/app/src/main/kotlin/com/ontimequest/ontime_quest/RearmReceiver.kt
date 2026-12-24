package com.ontimequest.ontime_quest

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * Plans all alarms again when Android has dropped them (restart, app
 * update, exact alarm permission) or the clock or time zone has changed.
 *
 * The planning lives in Dart, so this runs `rearmAlarmsInBackground` in an
 * engine without a screen. It replaces the notification plugin's own boot
 * receiver, which would also ring every alarm missed while the phone was
 * off and does not know about time zones.
 */
class RearmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action !in ACTIONS) return
        val pending = goAsync()
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(context.applicationContext)
        loader.ensureInitializationComplete(context.applicationContext, null)

        val engine = FlutterEngine(context.applicationContext)
        val handler = Handler(Looper.getMainLooper())
        var released = false
        var destroyed = false
        val release = Runnable {
            if (!released) {
                released = true
                pending.finish()
            }
        }
        val destroy = Runnable {
            release.run()
            if (!destroyed) {
                destroyed = true
                engine.destroy()
            }
        }
        MethodChannel(engine.dartExecutor.binaryMessenger, "ontimequest/rearm")
            .setMethodCallHandler { _, result ->
                result.success(null)
                handler.post(destroy)
            }
        // Android limits how long a broadcast may stay open. A slow phone
        // may need more time right after a restart, so the engine goes on.
        handler.postDelayed(release, 9_000)
        handler.postDelayed(destroy, 60_000)
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(
                loader.findAppBundlePath(),
                "package:ontime_quest/notifications/start_alarm_scheduler.dart",
                "rearmAlarmsInBackground",
            ),
        )
    }

    private companion object {
        val ACTIONS = setOf(
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_TIME_CHANGED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON",
            "android.app.action.SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED",
        )
    }
}
