package dev.sagron.zerotrustphone

import android.Manifest
import android.app.role.RoleManager
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.provider.BlockedNumberContract
import android.media.RingtoneManager
import android.provider.CallLog
import android.telecom.PhoneAccount
import android.telecom.PhoneAccountHandle
import android.telecom.TelecomManager
import android.telecom.VideoProfile
import android.telephony.TelephonyManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The dialer: Favorites, Recents, Contacts and the dialpad, behind the
 * shared Zero-Trust sign-in and lock. Talks to Android's phone APIs over
 * the `zt_phone/telecom` channel.
 */
class MainActivity : FlutterFragmentActivity() {
    private var channel: MethodChannel? = null
    private var pendingRole: MethodChannel.Result? = null
    private var pendingPermissions: MethodChannel.Result? = null

    /** A number from a DIAL / tel: intent, "" for an empty dialpad. */
    private var pendingDial: String? = null

    /** Text selected or shared from another app, to pick a number from (P13). */
    private var pendingDialText: String? = null

    /** Opened from the missed-call notification. */
    private var pendingRecents = false

    /** P25: "Remind me" on a missed call, with its number. */
    private var pendingCallBackLater: String? = null

    /** ZT Contacts asked for this contact's ringtone and vibration. */
    private var pendingContactSettings: String? = null
    private var pendingRingtone: MethodChannel.Result? = null
    private var pendingMedicalId: MethodChannel.Result? = null
    private var pendingCamera: MethodChannel.Result? = null
    private var pendingMicrophone: MethodChannel.Result? = null
    @Volatile private var downloadCancelled = false

    /** Runs [work] off the main thread and answers with its result (null if it threw). */
    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        Thread {
            val value = try { work() } catch (_: Exception) { null }
            runOnUiThread { result.success(value) }
        }.start()
    }

    /**
     * Runs [work] off the main thread and answers with its result, or with
     * its error as the channel would have. For reads and writes of the call
     * log, which can be thousands of rows.
     */
    private fun <T> offMain(result: MethodChannel.Result, work: () -> T) {
        Thread {
            try {
                val value = work()
                runOnUiThread { result.success(value) }
            } catch (e: Exception) {
                runOnUiThread { result.error("error", e.message, null) }
            }
        }.start()
    }

    /**
     * P20, P21: a transcript on the phone. Answers {"text": ...} or
     * {"error": "noModel" | "noAudio" | "failed"}.
     */
    private fun transcribe(result: MethodChannel.Result, language: String, audio: () -> FloatArray?) {
        background(result) {
            val model = SpeechModels.forLanguage(this, language)
                ?: return@background mapOf("error" to "noModel")
            val samples = audio()
            if (samples == null || samples.isEmpty()) return@background mapOf("error" to "noAudio")
            val text = Transcriber.transcribe(model, samples, language) { percent ->
                runOnUiThread { channel?.invokeMethod("transcriptProgress", percent) }
            } ?: return@background mapOf("error" to "failed")
            mapOf("text" to text)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Taking "Alarms & reminders" away stops the app and cancels its
        // exact alarms, with no broadcast. Set them again (inexact now);
        // any that came due meanwhile ring right away, late but not lost.
        CallBackAlarms.rescheduleAll(this)
        // The lock screen Medical ID notice, back if it was swiped away.
        MedicalIdNotice.refresh(this)
        pendingDial = dialNumber(intent)
        pendingDialText = dialText(intent)
        pendingRecents = intent?.action == ACTION_SHOW_RECENTS
        pendingCallBackLater = callBackLater(intent)
        pendingContactSettings = contactSettings(intent)
    }

    /** Tells the dialer whether a call is in progress ("Return to call"). */
    private var lastHasCall: Boolean? = null
    private val callListener = CallManager.Listener { state ->
        val has = (state["calls"] as? List<*>)?.isNotEmpty() == true
        if (has != lastHasCall) {
            lastHasCall = has
            channel?.invokeMethod("callsChanged", has)
        }
    }

    override fun onResume() {
        super.onResume()
        CallManager.addListener(callListener)
        // Opening ZT Phone while a call rings goes straight to its screen.
        if (CallManager.ringing() != null) CallActivity.start(this)
        // The lock screen Medical ID notice, back if it was swiped away
        // while ZT Phone stayed open in the background.
        MedicalIdNotice.refresh(this)
    }

    override fun onPause() {
        CallManager.removeListener(callListener)
        lastHasCall = null
        super.onPause()
    }

    private fun callBackLater(intent: Intent?): String? =
        if (intent?.action == ACTION_CALL_BACK_LATER) {
            intent.getStringExtra(MissedCallReceiver.EXTRA_NUMBER)?.takeIf { it.isNotBlank() }
        } else {
            null
        }

    /**
     * The contact id another app sent with [ACTION_CONTACT_CALL_SETTINGS].
     * It only opens that contact's settings page, behind the vault lock,
     * and only for an id that is in the address book.
     */
    private fun contactSettings(intent: Intent?): String? =
        if (intent?.action == ACTION_CONTACT_CALL_SETTINGS) {
            intent.getStringExtra(EXTRA_CONTACT_ID)?.takeIf { it.isNotBlank() && it.length <= 128 }
        } else {
            null
        }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == ACTION_CONTACT_CALL_SETTINGS) {
            pendingContactSettings = contactSettings(intent) ?: return
            channel?.invokeMethod("contactSettingsPending", null)
            return
        }
        if (intent.action == ACTION_SHOW_RECENTS) {
            pendingRecents = true
            channel?.invokeMethod("recentsPending", null)
            return
        }
        if (intent.action == ACTION_CALL_BACK_LATER) {
            pendingCallBackLater = callBackLater(intent) ?: return
            channel?.invokeMethod("callBackPending", null)
            return
        }
        // Kept until the unlocked dialer takes it (consumeDial), so a number
        // that arrives while the vault is locked isn't lost.
        pendingDial = dialNumber(intent) ?: return
        pendingDialText = dialText(intent)
        channel?.invokeMethod("dialPending", null)
    }

    private fun dialNumber(intent: Intent?): String? {
        if (intent == null) return null
        // "ZT Phone" in another app's text menu or share sheet: an empty
        // dialpad, and the text goes to Dart to find the number in (P13).
        if (dialText(intent) != null) return ""
        if (intent.action != Intent.ACTION_DIAL && intent.action != Intent.ACTION_VIEW) return null
        val data = intent.data ?: return ""
        // Web links (the password-reset email, see EmailLinks) aren't numbers
        // to dial; app_links passes them to the Dart side.
        if (data.scheme == "https" || data.scheme == "http") return null
        return if (data.scheme == "tel") Uri.decode(data.schemeSpecificPart) else ""
    }

    private fun dialText(intent: Intent?): String? {
        val text = when (intent?.action) {
            Intent.ACTION_PROCESS_TEXT ->
                intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)
            Intent.ACTION_SEND ->
                if (intent.type == "text/plain") intent.getCharSequenceExtra(Intent.EXTRA_TEXT) else null
            else -> null
        } ?: return null
        // A number is short; a whole pasted page isn't kept or passed on.
        return text.toString().take(4000)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zt_phone/telecom")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "isDefaultDialer" -> result.success(isDefaultDialer())
                    "requestDefaultDialer" -> requestDefaultDialer(result)
                    "requestPermissions" -> requestPhonePermissions(result)
                    "callAlertsReady" -> {
                        CallNotifications.createChannels(this)
                        result.success(CallNotifications.alertsReady(this))
                    }
                    "hasCall" -> result.success(CallManager.hasCalls)
                    "openCallScreen" -> {
                        if (CallManager.hasCalls) CallActivity.start(this)
                        result.success(CallManager.hasCalls)
                    }
                    "fixCallAlerts" -> {
                        fixCallAlerts()
                        result.success(null)
                    }
                    "hasPermission" -> result.success(
                        has(call.argument<String>("permission") ?: "")
                    )
                    "consumeDial" -> {
                        result.success(pendingDial)
                        pendingDial = null
                    }
                    "consumeDialText" -> {
                        result.success(pendingDialText)
                        pendingDialText = null
                    }
                    "placeCall" -> {
                        placeCall(
                            call.argument<String>("number") ?: "",
                            call.argument<String>("account"),
                            rtt = call.argument<Boolean>("rtt") ?: false,
                            video = call.argument<Boolean>("video") ?: false,
                            hideCallerId = call.argument<Boolean>("hideCallerId") ?: false,
                        )
                        result.success(null)
                    }
                    "simCountry" -> result.success(simCountry())
                    "callFeatures" -> result.success(callFeatures())
                    "openCallAccessibilitySettings" -> result.success(openCallAccessibilitySettings())
                    "requestCamera" -> requestCamera(result)
                    // P19-P21: recordings, voicemail and their transcripts.
                    "requestMicrophone" -> {
                        if (has(Manifest.permission.RECORD_AUDIO)) {
                            result.success(true)
                        } else {
                            pendingMicrophone = result
                            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQUEST_MICROPHONE)
                        }
                    }
                    "speechModels" -> background(result) {
                        mapOf(
                            "available" to Transcriber.available,
                            "installed" to SpeechModels.installed(this).map { it.name },
                            "offers" to SpeechModels.catalog()?.map {
                                mapOf(
                                    "file" to it.file, "bytes" to it.bytes, "languages" to it.languages,
                                    "labelEn" to it.labelEn, "labelHe" to it.labelHe,
                                )
                            },
                        )
                    }
                    "downloadModel" -> {
                        val file = call.argument<String>("file") ?: ""
                        downloadCancelled = false
                        background(result) {
                            val offer = SpeechModels.catalog()?.firstOrNull { it.file == file }
                                ?: return@background SpeechModels.Result.NO_CONNECTION.name
                            SpeechModels.download(this, offer, { downloadCancelled }) { bytes ->
                                runOnUiThread {
                                    channel?.invokeMethod("modelProgress", mapOf("file" to file, "bytes" to bytes))
                                }
                            }.name
                        }
                    }
                    "cancelDownload" -> {
                        downloadCancelled = true
                        result.success(null)
                    }
                    "deleteModel" -> background(result) {
                        SpeechModels.delete(this, call.argument<String>("file") ?: "")
                        null
                    }
                    "recordings" -> background(result) { Recordings.list(this).map { it.toMap() } }
                    "deleteRecording" -> background(result) {
                        Recordings.delete(this, call.argument<String>("id") ?: "")
                        null
                    }
                    "playRecording" -> {
                        Voicemails.stop()
                        RecordingPlayer.play(this, call.argument<String>("id") ?: "") {
                            channel?.invokeMethod("playbackDone", null)
                        }
                        result.success(null)
                    }
                    "stopPlayback" -> {
                        RecordingPlayer.stopNow()
                        Voicemails.stop()
                        result.success(null)
                    }
                    "transcribeRecording" -> {
                        val id = call.argument<String>("id") ?: ""
                        transcribe(result, call.argument<String>("language") ?: "auto") {
                            Recordings.samples(this, id)
                        }
                    }
                    "markTranscribed" -> background(result) {
                        Recordings.markTranscribed(this, call.argument<String>("id") ?: "")
                        null
                    }
                    "voicemails" -> background(result) { Voicemails.list(this) }
                    "playVoicemail" -> {
                        RecordingPlayer.stopNow()
                        val ok = Voicemails.play(this, (call.argument<Number>("id") ?: -1).toLong()) {
                            channel?.invokeMethod("playbackDone", null)
                        }
                        result.success(ok)
                    }
                    "transcribeVoicemail" -> {
                        val id = (call.argument<Number>("id") ?: -1).toLong()
                        transcribe(result, call.argument<String>("language") ?: "auto") {
                            Voicemails.samples(this, id)
                        }
                    }
                    "cancelTranscript" -> {
                        Transcriber.cancel()
                        result.success(null)
                    }
                    "callVoicemail" -> {
                        callVoicemail()
                        result.success(null)
                    }
                    "consumeShowRecents" -> {
                        result.success(pendingRecents)
                        pendingRecents = false
                    }
                    "phoneAccounts" -> result.success(phoneAccounts())
                    "setScreening" -> {
                        val unknownMode = call.argument<String>("unknownMode") ?: "ring"
                        val blockHidden = call.argument<Boolean>("blockHidden") ?: false
                        val prefixes = call.argument<List<String>>("prefixes") ?: emptyList()
                        val contactKeys = call.argument<List<String>>("contactKeys") ?: emptyList()
                        val voicemailKeys = call.argument<List<String>>("voicemailKeys") ?: emptyList()
                        val ringtones = call.argument<Map<String, String>>("ringtones") ?: emptyMap()
                        val privateKeys = call.argument<List<String>>("privateKeys") ?: emptyList()
                        val vibrations = call.argument<Map<String, String>>("vibrations") ?: emptyMap()
                        val app = applicationContext
                        // Thousands of numbers to hash with a long address
                        // book: never on the main thread, where it froze
                        // the whole app.
                        ScreeningStore.writer.execute {
                            try {
                                ScreeningStore(app).update(
                                    unknownMode = unknownMode,
                                    blockHidden = blockHidden,
                                    prefixes = prefixes,
                                    contactKeys = contactKeys,
                                    voicemailKeys = voicemailKeys,
                                    ringtones = ringtones,
                                    privateKeys = privateKeys,
                                    vibrations = vibrations,
                                )
                            } catch (_: Exception) {
                                // The rules saved before stay in place.
                            }
                            runOnUiThread {
                                // W11: a contact made private leaves the widget now.
                                RecentCallsWidget.refresh(app)
                                result.success(null)
                            }
                        }
                    }
                    "takePrivateCalls" -> result.success(PrivateCallLog.pending(this))
                    "ackPrivateCalls" -> {
                        PrivateCallLog.acknowledge(this, call.argument<List<String>>("keys") ?: emptyList())
                        result.success(null)
                    }
                    "scheduleCallBack" -> {
                        CallBackAlarms.schedule(
                            this,
                            call.argument<String>("id") ?: "",
                            call.argument<String>("number") ?: "",
                            (call.argument<Number>("at") ?: 0).toLong(),
                        )
                        result.success(null)
                    }
                    "exactAlarmState" -> result.success(
                        mapOf(
                            "exact" to CallBackAlarms.canBeExact(this),
                            "asked" to CallBackAlarms.askedForExact(this),
                        )
                    )
                    "markExactAlarmsAsked" -> {
                        CallBackAlarms.markAskedForExact(this)
                        result.success(null)
                    }
                    "openExactAlarmSettings" -> result.success(CallBackAlarms.openExactSettings(this))
                    "cancelCallBack" -> {
                        CallBackAlarms.cancel(this, call.argument<String>("id") ?: "")
                        result.success(null)
                    }
                    "consumeCallBackLater" -> {
                        result.success(pendingCallBackLater)
                        pendingCallBackLater = null
                    }
                    "consumeContactSettings" -> {
                        result.success(pendingContactSettings)
                        pendingContactSettings = null
                    }
                    "previewVibration" -> {
                        CallRinger.preview(this, call.argument<String>("id"))
                        result.success(null)
                    }
                    "clearScreeningContacts" -> {
                        val app = applicationContext
                        // After any rules still being saved, so signing out
                        // always has the last word.
                        ScreeningStore.writer.execute {
                            try {
                                ScreeningStore(app).clearContacts()
                            } catch (_: Exception) {
                            }
                            runOnUiThread {
                                PrivateCallLog.clear(app)
                                CallBackAlarms.cancelAll(app)
                                result.success(null)
                            }
                        }
                    }
                    "insertCalls" -> {
                        val calls = call.argument<List<Map<String, Any?>>>("calls") ?: emptyList()
                        offMain(result) { insertCalls(calls) }
                    }
                    "pickRingtone" -> pickRingtone(call.argument<String>("current"), result)
                    "ringtoneTitle" -> result.success(
                        call.argument<String>("uri")?.let { uri ->
                            try {
                                RingtoneManager.getRingtone(this, Uri.parse(uri))?.getTitle(this)
                            } catch (_: Exception) {
                                null
                            }
                        }
                    )
                    "addContact" -> {
                        startActivity(MissedCallReceiver.addContactIntent(call.argument<String>("number") ?: ""))
                        result.success(null)
                    }
                    "voicemailSettings" -> {
                        startActivity(
                            Intent(TelephonyManager.ACTION_CONFIGURE_VOICEMAIL)
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        )
                        result.success(null)
                    }
                    "callLog" -> {
                        val limit = call.argument<Int>("limit") ?: 500
                        offMain(result) { callLog(limit) }
                    }
                    "deleteCalls" -> result.success(
                        deleteCalls(call.argument<List<Any>>("ids") ?: emptyList())
                    )
                    "deleteCallsBefore" -> result.success(
                        deleteCallsBefore((call.argument<Number>("before") ?: 0).toLong())
                    )
                    "markMissedSeen" -> {
                        markMissedSeen()
                        RecentCallsWidget.refresh(this)
                        result.success(null)
                    }
                    "setRecentsWidget" -> {
                        RecentCallsWidget.setDetails(
                            this,
                            call.argument<Boolean>("details") ?: false,
                            call.argument<Map<String, String>>("names") ?: emptyMap(),
                        )
                        result.success(null)
                    }
                    "installSpamList" -> {
                        val text = call.argument<String>("text") ?: ""
                        Thread {
                            val ok = try { SpamList.install(this, text) } catch (_: Exception) { false }
                            runOnUiThread { result.success(ok) }
                        }.start()
                    }
                    "setSpamMode" -> {
                        SpamList.setMode(this, call.argument<String>("mode") ?: "warn")
                        result.success(null)
                    }
                    "spamListInfo" -> {
                        Thread {
                            val info = try { SpamList.info(this) } catch (_: Exception) { emptyMap() }
                            runOnUiThread { result.success(info) }
                        }.start()
                    }
                    "refreshRecentsWidget" -> {
                        RecentCallsWidget.refresh(this)
                        result.success(null)
                    }
                    "canBlock" -> result.success(
                        BlockedNumberContract.canCurrentUserBlockNumbers(this)
                    )
                    "blockedNumbers" -> result.success(blockedNumbers())
                    "block" -> {
                        block(call.argument<String>("number") ?: "")
                        result.success(null)
                    }
                    "unblock" -> {
                        BlockedNumberContract.unblock(this, call.argument<String>("number") ?: "")
                        result.success(null)
                    }
                    "setVaultNames" -> {
                        @Suppress("UNCHECKED_CAST")
                        CallManager.setVaultNames(call.arguments as? Map<String, String> ?: emptyMap())
                        result.success(null)
                    }
                    "setNativeStrings" -> {
                        @Suppress("UNCHECKED_CAST")
                        NativeStrings.set(this, call.arguments as? Map<String, String> ?: emptyMap())
                        RecentCallsWidget.refresh(this)
                        MedicalIdNotice.refresh(this)
                        result.success(null)
                    }
                    "setCallComfort" -> {
                        CallComfort.save(
                            this,
                            call.argument<Boolean>("flipToSilence") ?: false,
                            call.argument<Boolean>("pocketGuard") ?: false,
                        )
                        result.success(null)
                    }
                    "playKeyTone" -> {
                        CallComfort.playKeyTone(this, call.argument<String>("key") ?: "")
                        result.success(null)
                    }
                    "screenCovered" -> CallComfort.screenCovered(this) { result.success(it) }
                    "defaultPhoneAccount" -> result.success(defaultPhoneAccount())
                    "setMeetings" -> {
                        @Suppress("UNCHECKED_CAST")
                        val busy = (call.argument<List<Any?>>("busy") ?: emptyList()).mapNotNull { pair ->
                            (pair as? List<Any?>)?.mapNotNull { (it as? Number)?.toLong() }?.takeIf { it.size == 2 }
                        }
                        MeetingGuard.save(
                            this,
                            call.argument<String>("mode") ?: "ring",
                            call.argument<String>("message") ?: "",
                            call.argument<Boolean>("letRepeatCallersRing") ?: true,
                            busy,
                        )
                        @Suppress("UNCHECKED_CAST")
                        CallManager.setMeetingHints(call.argument<Map<String, String>>("hints") ?: emptyMap())
                        result.success(null)
                    }
                    "medicalIdSource" -> result.success(MedicalIdSource.intent(this) != null)
                    "requestMedicalId" -> requestMedicalId(result)
                    "setMedicalIdNotice" -> result.success(
                        MedicalIdNotice.set(this, call.argument<Boolean>("on") ?: false)
                    )
                    "medicalIdNoticeShown" -> result.success(MedicalIdNotice.refresh(this))
                    "openMedicalIdNoticeSettings" -> {
                        MedicalIdNotice.openSettings(this)
                        result.success(null)
                    }
                    "clearVaultNames" -> {
                        CallManager.clearVaultNames()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: SecurityException) {
                result.error("permission", e.message, null)
            } catch (e: Exception) {
                result.error("failed", e.message, null)
            }
        }
    }

    private fun has(permission: String) =
        checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun isDefaultDialer(): Boolean =
        getSystemService(RoleManager::class.java).isRoleHeld(RoleManager.ROLE_DIALER)

    private fun requestDefaultDialer(result: MethodChannel.Result) {
        val roles = getSystemService(RoleManager::class.java)
        if (!roles.isRoleAvailable(RoleManager.ROLE_DIALER)) {
            result.success(false)
            return
        }
        if (roles.isRoleHeld(RoleManager.ROLE_DIALER)) {
            result.success(true)
            return
        }
        pendingRole?.success(false)
        pendingRole = result
        @Suppress("DEPRECATION")
        startActivityForResult(roles.createRequestRoleIntent(RoleManager.ROLE_DIALER), REQUEST_ROLE)
    }

    private val phonePermissions = arrayOf(
        Manifest.permission.CALL_PHONE,
        Manifest.permission.READ_CALL_LOG,
        Manifest.permission.WRITE_CALL_LOG,
        Manifest.permission.READ_PHONE_STATE,
        Manifest.permission.READ_CONTACTS,
    ) + if (android.os.Build.VERSION.SDK_INT >= 33) {
        arrayOf(Manifest.permission.POST_NOTIFICATIONS)
    } else {
        emptyArray()
    }

    /** Opens the screen that turns call notifications back on. */
    private fun fixCallAlerts() {
        val nm = getSystemService(android.app.NotificationManager::class.java)
        val channelBlocked = nm.getNotificationChannel(CallNotifications.INCOMING)
            ?.importance == android.app.NotificationManager.IMPORTANCE_NONE
        val notificationsOn = androidx.core.app.NotificationManagerCompat.from(this)
            .areNotificationsEnabled() && !channelBlocked
        // Only the full-screen permission is missing: open its own screen.
        // Otherwise (app or "Incoming calls" notifications off) open the
        // app's notification settings.
        val intent = if (notificationsOn && android.os.Build.VERSION.SDK_INT >= 34 &&
            !nm.canUseFullScreenIntent()) {
            Intent(android.provider.Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT)
                .setData(Uri.fromParts("package", packageName, null))
        } else {
            Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName)
        }
        try {
            startActivity(intent)
        } catch (_: android.content.ActivityNotFoundException) {
            startActivity(
                Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                    .setData(Uri.fromParts("package", packageName, null))
            )
        }
    }

    private fun requestPhonePermissions(result: MethodChannel.Result) {
        val missing = phonePermissions.filterNot { has(it) }
        if (missing.isEmpty()) {
            result.success(true)
            return
        }
        pendingPermissions?.success(false)
        pendingPermissions = result
        requestPermissions(missing.toTypedArray(), REQUEST_PERMISSIONS)
    }

    /**
     * Opens ZT Meds for the user to pick whose Medical ID to share (see
     * [MedicalIdSource]). Answers the card as JSON, or null when ZT Meds
     * isn't installed or the user went back.
     */
    @Suppress("DEPRECATION")
    private fun requestMedicalId(result: MethodChannel.Result) {
        val intent = MedicalIdSource.intent(this)
        if (intent == null) {
            result.success(null)
            return
        }
        pendingMedicalId?.success(null)
        pendingMedicalId = result
        try {
            startActivityForResult(intent, REQUEST_MEDICAL_ID)
        } catch (e: Exception) {
            pendingMedicalId = null
            result.success(null)
        }
    }

    @Deprecated("Deprecated in Java")
    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_MEDICAL_ID) {
            pendingMedicalId?.success(MedicalIdSource.card(resultCode, data))
            pendingMedicalId = null
        }
        if (requestCode == REQUEST_ROLE) {
            pendingRole?.success(isDefaultDialer())
            pendingRole = null
        }
        if (requestCode == REQUEST_RINGTONE) {
            val picked: Uri? = if (resultCode == RESULT_OK) {
                data?.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
            } else {
                null
            }
            // "" means the phone's default ringtone; null means cancelled.
            pendingRingtone?.success(
                if (resultCode == RESULT_OK) picked?.toString() ?: "" else null
            )
            pendingRingtone = null
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_MICROPHONE) {
            pendingMicrophone?.success(has(Manifest.permission.RECORD_AUDIO))
            pendingMicrophone = null
        }
        if (requestCode == REQUEST_CAMERA) {
            pendingCamera?.success(has(Manifest.permission.CAMERA))
            pendingCamera = null
        }
        if (requestCode == REQUEST_PERMISSIONS) {
            pendingPermissions?.success(phonePermissions.all { has(it) })
            pendingPermissions = null
        }
    }

    private fun placeCall(
        number: String,
        accountId: String? = null,
        rtt: Boolean = false,
        video: Boolean = false,
        hideCallerId: Boolean = false,
    ) {
        if (number.isBlank()) return
        val account = accountFor(accountId)
        // The code depends on the SIM the call goes out on (dual SIM).
        val dialled = if (hideCallerId) CallerId.hide(number, simCountry(account)) else number
        val uri = Uri.fromParts("tel", dialled, null)
        if (has(Manifest.permission.CALL_PHONE)) {
            val extras = Bundle()
            // P12: start with real-time text, or as a carrier video call.
            if (rtt) extras.putBoolean(TelecomManager.EXTRA_START_CALL_WITH_RTT, true)
            if (video) {
                extras.putInt(
                    TelecomManager.EXTRA_START_CALL_WITH_VIDEO_STATE,
                    if (has(Manifest.permission.CAMERA)) VideoProfile.STATE_BIDIRECTIONAL
                    else VideoProfile.STATE_RX_ENABLED,
                )
            }
            // The contact's SIM (P6), when this phone still has it.
            account?.let {
                extras.putParcelable(TelecomManager.EXTRA_PHONE_ACCOUNT_HANDLE, it)
            }
            getSystemService(TelecomManager::class.java).placeCall(uri, extras)
        } else {
            // Without the permission, hand the number to the system dialer.
            startActivity(Intent(Intent.ACTION_DIAL, uri))
        }
    }

    /**
     * The SIM's country ("il"), else the network's, else null. [account]
     * picks one SIM on a dual-SIM phone; null is the default one.
     */
    private fun simCountry(account: PhoneAccountHandle? = null): String? {
        val base = getSystemService(TelephonyManager::class.java) ?: return null
        val tm = account?.let {
            try {
                base.createForPhoneAccountHandle(it)
            } catch (_: Exception) {
                null
            }
        } ?: base
        return tm.simCountryIso?.takeIf { it.isNotBlank() }
            ?: tm.networkCountryIso?.takeIf { it.isNotBlank() }
    }

    private fun callVoicemail() {
        val uri = Uri.fromParts("voicemail", "", null)
        if (has(Manifest.permission.CALL_PHONE)) {
            getSystemService(TelecomManager::class.java).placeCall(uri, Bundle())
        } else {
            startActivity(Intent(Intent.ACTION_DIAL, uri))
        }
    }

    /** What this phone's SIMs offer: RTT, carrier video calls (P12). */
    private fun callFeatures(): Map<String, Boolean> {
        val telecom = getSystemService(TelecomManager::class.java)
        val accounts = callAccounts().mapNotNull {
            try {
                telecom.getPhoneAccount(it)
            } catch (_: SecurityException) {
                null
            }
        }
        return mapOf(
            "rtt" to accounts.any { it.hasCapabilities(PhoneAccount.CAPABILITY_RTT) },
            "video" to accounts.any { it.hasCapabilities(PhoneAccount.CAPABILITY_VIDEO_CALLING) },
            "systemSettings" to (callAccessibilityIntent() != null),
        )
    }

    /**
     * TTY mode and Android's own RTT switch can only be changed by the
     * phone's built-in Phone app, so this opens its accessibility screen.
     */
    private fun callAccessibilityIntent(): Intent? {
        val intent = Intent(TelecomManager.ACTION_SHOW_CALL_ACCESSIBILITY_SETTINGS)
        val target = packageManager.queryIntentActivities(intent, 0)
            .firstOrNull { it.activityInfo.packageName != packageName } ?: return null
        return intent.setClassName(target.activityInfo.packageName, target.activityInfo.name)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }

    private fun openCallAccessibilitySettings(): Boolean {
        val intent = callAccessibilityIntent() ?: return false
        return try {
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun requestCamera(result: MethodChannel.Result) {
        if (has(Manifest.permission.CAMERA)) {
            result.success(true)
            return
        }
        pendingCamera?.success(false)
        pendingCamera = result
        requestPermissions(arrayOf(Manifest.permission.CAMERA), REQUEST_CAMERA)
    }

    private fun callAccounts(): List<PhoneAccountHandle> = try {
        getSystemService(TelecomManager::class.java).callCapablePhoneAccounts
    } catch (_: SecurityException) {
        emptyList()
    }

    private fun accountFor(id: String?): PhoneAccountHandle? =
        if (id.isNullOrEmpty()) null else callAccounts().firstOrNull { it.id == id }

    /**
     * P18: the SIM Android calls with without asking, or null when it asks
     * each time (or there's only one).
     */
    private fun defaultPhoneAccount(): String? = try {
        getSystemService(TelecomManager::class.java)
            .getDefaultOutgoingPhoneAccount(PhoneAccount.SCHEME_TEL)
            ?.takeIf { callAccounts().size > 1 }
            ?.id
    } catch (_: SecurityException) {
        null
    }

    /** The SIMs (and other calling accounts) this phone can call with. */
    private fun phoneAccounts(): List<Map<String, String>> {
        val telecom = getSystemService(TelecomManager::class.java)
        return callAccounts().map { handle ->
            mapOf(
                "id" to handle.id,
                "label" to (telecom.getPhoneAccount(handle)?.label?.toString() ?: "SIM"),
            )
        }
    }

    private fun pickRingtone(current: String?, result: MethodChannel.Result) {
        pendingRingtone?.success(null)
        pendingRingtone = result
        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_RINGTONE)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
        if (!current.isNullOrEmpty()) {
            intent.putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, Uri.parse(current))
        }
        @Suppress("DEPRECATION")
        startActivityForResult(intent, REQUEST_RINGTONE)
    }

    /** Puts backed-up calls into Android's call history, skipping ones it has. */
    private fun insertCalls(rows: List<Map<String, Any?>>): Int {
        if (rows.isEmpty() || !has(Manifest.permission.WRITE_CALL_LOG)) return 0
        val existing = HashSet<String>()
        contentResolver.query(
            CallLog.Calls.CONTENT_URI,
            arrayOf(CallLog.Calls.NUMBER, CallLog.Calls.DATE), null, null, null
        )?.use { c ->
            while (c.moveToNext()) existing.add("${PhoneNumbers.lookupKey(c.getString(0) ?: "")}|${c.getLong(1) / 1000}")
        }
        var added = 0
        for (row in rows) {
            val number = row["number"] as? String ?: continue
            val date = (row["date"] as? Number)?.toLong() ?: continue
            if (!existing.add("${PhoneNumbers.lookupKey(number)}|${date / 1000}")) continue
            val values = ContentValues().apply {
                put(CallLog.Calls.NUMBER, number)
                put(CallLog.Calls.TYPE, (row["type"] as? Number)?.toInt() ?: CallLog.Calls.INCOMING_TYPE)
                put(CallLog.Calls.DATE, date)
                put(CallLog.Calls.DURATION, (row["duration"] as? Number)?.toLong() ?: 0L)
                put(CallLog.Calls.NEW, 0)
                put(CallLog.Calls.IS_READ, 1)
            }
            if (contentResolver.insert(CallLog.Calls.CONTENT_URI, values) != null) added++
        }
        return added
    }

    private fun callLog(limit: Int): List<Map<String, Any?>> {
        if (!has(Manifest.permission.READ_CALL_LOG)) return emptyList()
        val out = mutableListOf<Map<String, Any?>>()
        val projection = arrayOf(
            CallLog.Calls._ID,
            CallLog.Calls.NUMBER,
            CallLog.Calls.TYPE,
            CallLog.Calls.DATE,
            CallLog.Calls.DURATION,
            CallLog.Calls.CACHED_NAME,
            CallLog.Calls.NEW,
        )
        val uri = CallLog.Calls.CONTENT_URI.buildUpon()
            .appendQueryParameter(CallLog.Calls.LIMIT_PARAM_KEY, limit.toString())
            .build()
        contentResolver.query(uri, projection, null, null, "${CallLog.Calls.DATE} DESC")?.use { c ->
            while (c.moveToNext()) {
                out.add(
                    mapOf(
                        "id" to c.getLong(0),
                        "number" to (c.getString(1) ?: ""),
                        "type" to c.getInt(2),
                        "date" to c.getLong(3),
                        "duration" to c.getLong(4),
                        "cachedName" to c.getString(5),
                        "isNew" to (c.getInt(6) == 1),
                    )
                )
            }
        }
        return out
    }

    private fun deleteCalls(ids: List<Any>): Int {
        if (ids.isEmpty() || !has(Manifest.permission.WRITE_CALL_LOG)) return 0
        val list = ids.map { (it as Number).toLong() }
        val placeholders = list.joinToString(",") { "?" }
        return contentResolver.delete(
            CallLog.Calls.CONTENT_URI,
            "${CallLog.Calls._ID} IN ($placeholders)",
            list.map { it.toString() }.toTypedArray()
        )
    }

    private fun deleteCallsBefore(before: Long): Int {
        if (before <= 0 || !has(Manifest.permission.WRITE_CALL_LOG)) return 0
        return contentResolver.delete(
            CallLog.Calls.CONTENT_URI, "${CallLog.Calls.DATE} < ?", arrayOf(before.toString())
        )
    }

    private fun markMissedSeen() {
        if (isDefaultDialer()) {
            try {
                getSystemService(TelecomManager::class.java).cancelMissedCallsNotification()
            } catch (_: SecurityException) {
            }
        }
        if (!has(Manifest.permission.WRITE_CALL_LOG)) return
        val values = ContentValues().apply {
            put(CallLog.Calls.NEW, 0)
            put(CallLog.Calls.IS_READ, 1)
        }
        contentResolver.update(
            CallLog.Calls.CONTENT_URI, values,
            "${CallLog.Calls.TYPE} = ? AND ${CallLog.Calls.NEW} = 1",
            arrayOf(CallLog.Calls.MISSED_TYPE.toString())
        )
    }

    private fun blockedNumbers(): List<String> {
        if (!BlockedNumberContract.canCurrentUserBlockNumbers(this)) return emptyList()
        val out = mutableListOf<String>()
        contentResolver.query(
            BlockedNumberContract.BlockedNumbers.CONTENT_URI,
            arrayOf(BlockedNumberContract.BlockedNumbers.COLUMN_ORIGINAL_NUMBER),
            null, null, null
        )?.use { c -> while (c.moveToNext()) c.getString(0)?.let { out.add(it) } }
        return out
    }

    private fun block(number: String) {
        if (number.isBlank()) return
        val values = ContentValues().apply {
            put(BlockedNumberContract.BlockedNumbers.COLUMN_ORIGINAL_NUMBER, number)
        }
        contentResolver.insert(BlockedNumberContract.BlockedNumbers.CONTENT_URI, values)
    }

    companion object {
        private const val REQUEST_ROLE = 3101
        private const val REQUEST_CAMERA = 3104
        private const val REQUEST_MICROPHONE = 3105
        private const val REQUEST_PERMISSIONS = 3102
        private const val REQUEST_RINGTONE = 3103
        private const val REQUEST_MEDICAL_ID = 3106
        const val ACTION_SHOW_RECENTS = "dev.sagron.zerotrustphone.SHOW_RECENTS"
        const val ACTION_CALL_BACK_LATER = "dev.sagron.zerotrustphone.CALL_BACK_LATER"
        const val ACTION_CONTACT_CALL_SETTINGS = "dev.sagron.zerotrustphone.CONTACT_CALL_SETTINGS"
        const val EXTRA_CONTACT_ID = "contactId"
    }
}
