package dev.sagron.zerotrustphone

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import org.json.JSONObject

/**
 * Call back reminders (P25): "call Dana back in 1 hour". ZT Phone reminds
 * on its own, even if ZT Tasks isn't installed or hasn't synced yet; the
 * matching task in ZT Tasks is for the to-do list.
 *
 * The alarm itself is the core's (ZtAlarms, set from Dart): it keeps the
 * number and time on this phone encrypted with a Keystore key, sets them
 * again after a restart or an update, and when one is due sends
 * [ACTION_FIRE] to [CallBackAlarmReceiver] with the id and the number.
 * The notification is still posted here, with the same channel, id and
 * buttons. Names aren't stored: the notification looks the caller up when
 * it shows.
 *
 * Reminders set by older versions sit in [PREFS] until Dart moves them to
 * the core ([legacy], [dropLegacy]).
 */
object CallBackAlarms {
    private const val PREFS = "zt_call_backs"
    private const val CHANNEL = "call_backs"
    const val ACTION_FIRE = "dev.sagron.zerotrustphone.CALL_BACK_DUE"
    /** The id on an alarm set by older versions. */
    const val EXTRA_ID = "id"

    /** The core's extras on [ACTION_FIRE] (ZtAlarms.EXTRA_ID, EXTRA_PAYLOAD). */
    const val EXTRA_ALARM_ID = "bz.zerotrust.extra.ALARM_ID"
    const val EXTRA_ALARM_PAYLOAD = "bz.zerotrust.extra.ALARM_PAYLOAD"

    /** The reminder's notification goes (cancelled, or ticked off). */
    fun cancel(context: Context, id: String) {
        dropLegacy(context, id)
        context.getSystemService(NotificationManager::class.java).cancel(notificationId(id))
    }

    /** Signing out: no old reminders for the next account. */
    fun cancelAll(context: Context) {
        for (id in prefs(context).all.keys.toList()) cancel(context, id)
    }

    /**
     * Reminders set by older versions, to move to the core's alarms, and
     * whether ZT Phone already asked for "Alarms & reminders".
     */
    fun legacy(context: Context): Map<String, Any> {
        val reminders = mutableListOf<Map<String, Any>>()
        for ((id, value) in prefs(context).all) {
            val json = (value as? String)?.let { LocalSealer.open(it) }
            if (json == null) {
                // Sealed with a key that is gone: nothing to move.
                reminders.add(mapOf("id" to id))
                continue
            }
            val o = JSONObject(json)
            reminders.add(mapOf("id" to id, "number" to o.optString("number"), "at" to o.optLong("at")))
        }
        return mapOf(
            "asked" to meta(context).getBoolean(KEY_ASKED_EXACT, false),
            "reminders" to reminders,
        )
    }

    /** An old reminder is in the core's alarms now: its own alarm goes. */
    fun dropLegacy(context: Context, id: String) {
        if (!prefs(context).contains(id)) return
        prefs(context).edit().remove(id).apply()
        alarms(context).cancel(legacyAlarmIntent(context, id))
    }

    /**
     * After a restart Android has forgotten every alarm. Reminders an older
     * version set and Dart hasn't moved to the core yet are set again here,
     * so they still ring if the phone restarts before ZT Phone is opened.
     * Ones already due ring at once. Same intent as [legacyAlarmIntent],
     * so [dropLegacy] still cancels them.
     */
    fun restoreLegacy(context: Context) {
        for ((id, value) in prefs(context).all) {
            val json = (value as? String)?.let { LocalSealer.open(it) } ?: continue
            val at = maxOf(JSONObject(json).optLong("at"), System.currentTimeMillis() + 1000)
            val intent = legacyAlarmIntent(context, id)
            val manager = alarms(context)
            try {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || manager.canScheduleExactAlarms()) {
                    manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
                    continue
                }
            } catch (_: SecurityException) {
                // "Alarms & reminders" was taken away just now: inexact below.
            }
            manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
        }
    }

    /** An alarm set by an older version came due before it was moved. */
    fun fireLegacy(context: Context, id: String) {
        val sealed = prefs(context).getString(id, null) ?: return
        prefs(context).edit().remove(id).apply()
        val number = LocalSealer.open(sealed)?.let { JSONObject(it).optString("number") } ?: return
        fire(context, id, number)
    }

    fun fire(context: Context, id: String, number: String) {
        if (number.isBlank()) return
        createChannel(context)
        val who = CallManager.nameFor(context, number) ?: number
        val title = NativeStrings.format(context, "nativeCallBackReminder", R.string.call_back_reminder, who)
        val nid = notificationId(id)
        val call = PendingIntent.getBroadcast(
            context, nid, Intent(context, CallBackReceiver::class.java)
                .setAction(MissedCallReceiver.ACTION_CALL_BACK)
                .setData(reminderUri(id))
                .putExtra(MissedCallReceiver.EXTRA_NUMBER, number)
                .putExtra(MissedCallReceiver.EXTRA_NOTIFICATION_ID, nid),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val open = PendingIntent.getActivity(
            context, nid, Intent(context, MainActivity::class.java)
                .setAction(MainActivity.ACTION_SHOW_RECENTS)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        // On the lock screen: only "Call back reminder", no name or number.
        val public = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(android.R.drawable.stat_sys_phone_call)
            .setContentTitle(NativeStrings.get(context, "nativeCallBackChannel", R.string.call_back_channel))
            .build()
        val n = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(android.R.drawable.stat_sys_phone_call)
            .setContentTitle(title)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPublicVersion(public)
            .setAutoCancel(true)
            .setContentIntent(open)
            .addAction(0, NativeStrings.get(context, "nativeCallBack", R.string.call_back), call)
            .build()
        try {
            context.getSystemService(NotificationManager::class.java).notify(nid, n)
        } catch (_: SecurityException) {
            // Notifications are off for ZT Phone.
        }
    }

    /** The alarm an older version set, to cancel it (same request code and data). */
    private fun legacyAlarmIntent(context: Context, id: String): PendingIntent = PendingIntent.getBroadcast(
        context, notificationId(id),
        Intent(context, CallBackAlarmReceiver::class.java)
            .setAction(ACTION_FIRE)
            .setData(reminderUri(id))
            .putExtra(EXTRA_ID, id),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    /**
     * Makes each reminder's PendingIntents its own: the request code is a
     * 16-bit hash, so two ids can share it, and Android would then treat
     * their alarms (and Call back buttons) as one.
     */
    private fun reminderUri(id: String): Uri =
        Uri.Builder().scheme("ztphone").authority("call-back").appendPath(id).build()

    private fun notificationId(id: String) = 5000 + (id.hashCode() and 0xffff)

    private fun alarms(context: Context) = context.getSystemService(AlarmManager::class.java)

    /** Whether an older version asked for "Alarms & reminders"; read once. */
    private const val KEY_ASKED_EXACT = "asked_exact"

    /** Kept apart from [prefs], whose keys are all reminder ids. */
    private fun meta(context: Context) =
        context.applicationContext.getSharedPreferences("zt_call_back_meta", Context.MODE_PRIVATE)

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun createChannel(context: Context) {
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(
                CHANNEL,
                NativeStrings.get(context, "nativeCallBackChannel", R.string.call_back_channel),
                NotificationManager.IMPORTANCE_HIGH,
            ).apply { lockscreenVisibility = Notification.VISIBILITY_PRIVATE }
        )
    }
}

/**
 * A reminder is due (the core's alarm, or one an older version set), or
 * the phone restarted. Not exported. The core sets its alarms again after
 * a restart itself; this one brings back reminders an older version set
 * that aren't moved yet, and the lock screen Medical ID notice.
 */
class CallBackAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            CallBackAlarms.ACTION_FIRE -> {
                val id = intent.getStringExtra(CallBackAlarms.EXTRA_ALARM_ID)
                if (id != null) {
                    CallBackAlarms.fire(
                        context, id, intent.getStringExtra(CallBackAlarms.EXTRA_ALARM_PAYLOAD) ?: "",
                    )
                } else {
                    intent.getStringExtra(CallBackAlarms.EXTRA_ID)?.let { CallBackAlarms.fireLegacy(context, it) }
                }
            }
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED,
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED -> {
                // Reminders not yet moved to the core, and the lock screen
                // Medical ID notice, come back.
                CallBackAlarms.restoreLegacy(context)
                MedicalIdNotice.refresh(context)
            }
        }
    }
}
