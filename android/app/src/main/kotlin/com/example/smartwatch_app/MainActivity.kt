package com.example.smartwatch_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SOS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> {
                        showSosNotification(
                            call.argument<Boolean>("connectionLost") ?: false,
                            call.argument<Boolean>("updateOnly") ?: false,
                        )
                        result.success(null)
                    }
                    "dismiss" -> {
                        getSystemService(NotificationManager::class.java)
                            .cancel(SOS_NOTIFICATION_ID)
                        SosLockScreenActivity.dismissIfVisible()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun showSosNotification(connectionLost: Boolean, updateOnly: Boolean) {
        val manager = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // SOS has its own max-importance, silent channel for lock-screen alerts.
            manager.createNotificationChannel(
                NotificationChannel(
                    SOS_CHANNEL_ID,
                    "SOS alarm",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "Emergency alert from the watch"
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                    setSound(null, null)
                    enableVibration(false)
                },
            )
        }

        val screenIntent = Intent(this, SosLockScreenActivity::class.java).apply {
            putExtra(SosLockScreenActivity.EXTRA_CONNECTION_LOST, connectionLost)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val screenPendingIntent = PendingIntent.getActivity(
            this,
            SOS_NOTIFICATION_ID,
            screenIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = Notification.Builder(this, SOS_CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_alert)
            .setContentTitle(if (connectionLost) "SOS STATUS UNKNOWN" else "SOS ACTIVE")
            .setContentText(if (connectionLost) "Watch disconnected. SOS was last reported active."
                else "The watch has triggered an emergency alert")
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(updateOnly)
            .setContentIntent(screenPendingIntent)
        if (!updateOnly) {
            // Only a new SOS should request a full-screen alert.
            builder.setFullScreenIntent(screenPendingIntent, true)
        } else {
            SosLockScreenActivity.updateIfVisible(connectionLost)
        }

        manager.notify(SOS_NOTIFICATION_ID, builder.build())
    }

    private companion object {
        const val SOS_CHANNEL = "healthsync/sos"
        const val SOS_CHANNEL_ID = "sos_alarm_v2"
        const val SOS_NOTIFICATION_ID = 911
    }
}
