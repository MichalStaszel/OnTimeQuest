package com.ontimequest.ontime_quest

import android.app.NotificationManager
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.os.SystemClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    /** A mission is running: its countdown may stay over the lock screen. */
    private var missionRunning = false
    private var alarmOpenedAt = 0L

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        noteAlarm(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        noteAlarm(intent)
    }

    private fun noteAlarm(intent: Intent?) {
        if (intent?.getStringExtra("payload")?.startsWith("start|ring") == true) {
            alarmOpenedAt = SystemClock.elapsedRealtime()
        }
    }

    /**
     * The manifest lets this screen show over the lock screen, which the
     * start alarm needs. So that the app does not cover the lock screen the
     * rest of the time, it steps back when the display goes off, unless a
     * mission is running or the alarm is just waking the phone up.
     */
    override fun onStop() {
        super.onStop()
        val screenOn = getSystemService(PowerManager::class.java).isInteractive
        val alarmOpening = alarmOpenedAt > 0 &&
            SystemClock.elapsedRealtime() - alarmOpenedAt < 10_000
        if (!screenOn && !missionRunning && !alarmOpening) moveTaskToBack(true)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ontimequest/window")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "missionRunning" -> {
                        missionRunning = call.arguments == true
                        result.success(null)
                    }
                    "canShowFullScreen" -> result.success(
                        Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE ||
                            getSystemService(NotificationManager::class.java)
                                .canUseFullScreenIntent(),
                    )
                    else -> result.notImplemented()
                }
            }
    }
}
