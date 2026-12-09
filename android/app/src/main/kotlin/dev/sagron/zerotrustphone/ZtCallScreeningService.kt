package dev.sagron.zerotrustphone

import android.app.NotificationManager
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.telecom.Call
import android.telecom.CallScreeningService
import android.telecom.TelecomManager

/**
 * Screens incoming calls on the phone, with no server: hidden numbers,
 * blocked prefixes, unknown callers, contacts set to go straight to
 * voicemail, and numbers on the signed spam list (P24, [SpamList]), which
 * is looked up on the phone. Runs while the vault is locked, from
 * [ScreeningStore].
 */
class ZtCallScreeningService : CallScreeningService() {
    override fun onScreenCall(details: Call.Details) {
        if (details.callDirection != Call.Details.DIRECTION_INCOMING) {
            respondToCall(details, CallResponse.Builder().build())
            return
        }
        val store = ScreeningStore(this)
        val number = details.handle?.schemeSpecificPart ?: ""
        val hidden = number.isBlank() ||
            details.handlePresentation != TelecomManager.PRESENTATION_ALLOWED
        val response = CallResponse.Builder()
        val decision = decide(
            store = store,
            number = number,
            hidden = hidden,
            knownToPhone = number.isNotBlank() && SystemContacts.lookupName(this, number) != null,
            spamMode = SpamList.mode(this),
            reportedSpam = !hidden && SpamList.reports(this, number) != null,
        )
        when (decision) {
            Decision.ALLOW -> {
                // A contact's own ringtone or vibration is played by ZT
                // Phone itself (CallRinger), so the system's ringing is
                // silenced for that call. Only when the phone would ring
                // normally anyway, or, for a vibration pattern, when it
                // would vibrate; otherwise the system's own rules (silent,
                // Do Not Disturb) apply. Never with a car or headset on
                // Bluetooth: Android hides a silenced call from it (no
                // answer or decline in the car, and the answered call
                // can stay on the phone), so that call rings the phone's
                // own way.
                val ownVibration = store.vibrationFor(number) != null
                val ownRinging = ownVibration || store.ringtoneFor(number) != null
                if (!bluetoothCallDeviceConnected() &&
                    ((ownRinging && canRingItself()) || (ownVibration && canVibrateItself()))
                ) {
                    response.setSilenceCall(true)
                    CallRinger.expectCustom(number)
                }
            }
            Decision.SILENCE -> response.setSilenceCall(true)
            Decision.VOICEMAIL -> response.setDisallowCall(true).setRejectCall(true)
            Decision.BLOCK -> response.setDisallowCall(true).setRejectCall(true)
                .setSkipNotification(true)
        }
        respondToCall(details, response.build())
        // P23: a private contact's call that never rings (sent to voicemail)
        // is still logged by Telecom; take it out of the shared log too.
        if (decision != Decision.ALLOW && decision != Decision.SILENCE &&
            number.isNotBlank() && store.isPrivate(number)
        ) {
            PrivateCallLog.scrubSoon(this, number, System.currentTimeMillis())
        }
    }

    private fun canRingItself(): Boolean {
        val audio = getSystemService(AudioManager::class.java)
        val nm = getSystemService(NotificationManager::class.java)
        return audio.ringerMode == AudioManager.RINGER_MODE_NORMAL &&
            nm.currentInterruptionFilter == NotificationManager.INTERRUPTION_FILTER_ALL
    }

    /** Vibrate-only mode, with nothing (Do Not Disturb) holding calls back. */
    private fun canVibrateItself(): Boolean {
        val audio = getSystemService(AudioManager::class.java)
        val nm = getSystemService(NotificationManager::class.java)
        return audio.ringerMode == AudioManager.RINGER_MODE_VIBRATE &&
            nm.currentInterruptionFilter == NotificationManager.INTERRUPTION_FILTER_ALL
    }

    /**
     * A car kit, headset or hearing aid that takes calls is connected.
     * Read from the audio devices, which needs no Bluetooth permission.
     */
    private fun bluetoothCallDeviceConnected(): Boolean = try {
        getSystemService(AudioManager::class.java)
            .getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            .any { it.type in BLUETOOTH_CALL_DEVICES }
    } catch (_: RuntimeException) {
        false
    }

    enum class Decision { ALLOW, SILENCE, VOICEMAIL, BLOCK }

    companion object {
        private val BLUETOOTH_CALL_DEVICES = setOf(
            AudioDeviceInfo.TYPE_BLUETOOTH_SCO,
            AudioDeviceInfo.TYPE_BLE_HEADSET,
            AudioDeviceInfo.TYPE_HEARING_AID,
        )

        fun decide(
            store: ScreeningStore,
            number: String,
            hidden: Boolean,
            knownToPhone: Boolean,
            spamMode: String = "off",
            reportedSpam: Boolean = false,
        ): Decision {
            if (hidden) return if (store.blockHidden) Decision.BLOCK else unknown(store)
            if (store.blockedPrefixes.any { PhoneNumbersPrefix.matches(number, it) }) return Decision.BLOCK
            val isContact = knownToPhone || store.isContact(number)
            if (isContact) {
                return if (store.sendsToVoicemail(number)) Decision.VOICEMAIL else Decision.ALLOW
            }
            // P24: a reported number gets the stricter of the spam rule and
            // the unknown-callers rule. "warn" only labels the call.
            val spam = if (!reportedSpam) Decision.ALLOW else when (spamMode) {
                "silence" -> Decision.SILENCE
                "voicemail" -> Decision.VOICEMAIL
                else -> Decision.ALLOW
            }
            val rule = unknown(store)
            return if (spam.ordinal > rule.ordinal) spam else rule
        }

        private fun unknown(store: ScreeningStore): Decision = when (store.unknownMode) {
            "silence" -> Decision.SILENCE
            "voicemail" -> Decision.VOICEMAIL
            else -> Decision.ALLOW
        }
    }
}
