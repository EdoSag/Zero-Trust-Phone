package dev.sagron.zerotrustphone

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

/**
 * The quiet "Medical ID" notice on the lock screen. Tapping it opens
 * [MedicalIdActivity] without unlocking the phone. It says nothing
 * medical itself: the card is read from the phone's secure storage only
 * when someone opens it.
 *
 * Whether it's on is kept here (not sensitive) so it comes back after a
 * restart, before ZT Phone is opened.
 */
object MedicalIdNotice {
    private const val FILE = "zt_medical_id"
    private const val KEY_ON = "lock_screen"
    private const val CHANNEL = "medical_id"
    private const val ID = 4310

    fun isOn(context: Context): Boolean =
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE).getBoolean(KEY_ON, false)

    /** Turns the notice on or off. Answers whether Android will show it. */
    fun set(context: Context, on: Boolean): Boolean {
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE).edit().putBoolean(KEY_ON, on).apply()
        return refresh(context)
    }

    /**
     * Shows the notice again when it's on (after a restart, an update, a
     * language change, or the user swiping it away), removes it when off.
     * False when it's on but notifications are blocked.
     */
    fun refresh(context: Context): Boolean {
        val nm = context.getSystemService(NotificationManager::class.java)
        if (!isOn(context)) {
            nm.cancel(ID)
            return true
        }
        nm.createNotificationChannel(
            NotificationChannel(
                CHANNEL,
                NativeStrings.get(context, "nativeMedicalIdChannel", R.string.medical_id_channel),
                // Quiet: no sound, no pop-up, still on the lock screen.
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                setShowBadge(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
        )
        val open = PendingIntent.getActivity(
            context,
            ID,
            Intent(context, MedicalIdActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_medical_id)
            .setContentTitle(NativeStrings.get(context, "nativeMedicalId", R.string.medical_id))
            .setContentText(NativeStrings.get(context, "nativeMedicalIdTap", R.string.medical_id_tap))
            .setContentIntent(open)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
        return try {
            nm.notify(ID, notification)
            NotificationManagerCompat.from(context).areNotificationsEnabled() &&
                nm.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE
        } catch (e: SecurityException) {
            false
        }
    }

    /**
     * Opens the system screen where the notice can be allowed again: the
     * app's notifications when they are all off, else the "Medical ID"
     * category itself.
     */
    fun openSettings(context: Context) {
        val appOn = NotificationManagerCompat.from(context).areNotificationsEnabled()
        val intent = if (appOn) {
            Intent(android.provider.Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, context.packageName)
                .putExtra(android.provider.Settings.EXTRA_CHANNEL_ID, CHANNEL)
        } else {
            Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, context.packageName)
        }
        try {
            context.startActivity(intent)
        } catch (e: android.content.ActivityNotFoundException) {
            context.startActivity(
                Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                    .setData(android.net.Uri.fromParts("package", context.packageName, null))
            )
        }
    }
}
