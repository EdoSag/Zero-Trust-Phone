package dev.sagron.zerotrustphone

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.Ringtone
import android.media.RingtoneManager
import android.net.Uri
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.Settings

/**
 * Plays a contact's own ringtone and vibration pattern. Only for calls
 * [ZtCallScreeningService] silenced for that reason, so every other call rings exactly as Android
 * would ring it.
 */
object CallRinger {
    private var expected: String? = null
    private var ringtone: Ringtone? = null
    private var vibrator: Vibrator? = null

    fun expectCustom(number: String) {
        expected = PhoneNumbers.lookupKey(number)
    }

    /** The call was silenced (P26 meeting rule): its ringtone doesn't play. */
    fun skip() {
        expected = null
    }

    fun start(context: Context, number: String) {
        val key = PhoneNumbers.lookupKey(number)
        if (key.isEmpty() || key != expected) return
        expected = null
        val store = ScreeningStore(context)
        val uri = store.ringtoneFor(number)
        val pattern = store.vibrationFor(number)
        if (uri == null && pattern == null) return
        stop()
        // In vibrate-only mode (reached only with a pattern of the
        // contact's own) there is no sound, just the pattern.
        val rings = context.getSystemService(AudioManager::class.java)
            ?.ringerMode == AudioManager.RINGER_MODE_NORMAL
        if (rings) {
            val tone = (uri?.let { RingtoneManager.getRingtone(context, Uri.parse(it)) })
                ?: RingtoneManager.getRingtone(context, Settings.System.DEFAULT_RINGTONE_URI)
            if (tone != null) {
                tone.audioAttributes = RING_ATTRIBUTES
                tone.isLooping = true
                tone.play()
                ringtone = tone
            }
        }
        val timings = when {
            pattern == VibrationPatterns.NONE -> null
            // The contact's own pattern, whatever "Vibrate for calls" says.
            pattern != null -> VibrationPatterns.timings(pattern)
            Settings.System.getInt(context.contentResolver, "vibrate_when_ringing", 0) == 1 ->
                VibrationPatterns.DEFAULT
            else -> null
        } ?: return
        vibrate(context, timings, repeat = 0)
    }

    /** Plays a pattern once from the contact's settings page, to feel it. */
    fun preview(context: Context, id: String?) {
        vibrator?.cancel()
        vibrator = null
        val timings = VibrationPatterns.timings(id) ?: return
        vibrate(context, timings, repeat = -1)
    }

    private fun vibrate(context: Context, timings: LongArray, repeat: Int) {
        val v = context.getSystemService(Vibrator::class.java) ?: return
        if (!v.hasVibrator()) return
        @Suppress("DEPRECATION")
        v.vibrate(VibrationEffect.createWaveform(timings, repeat), RING_ATTRIBUTES)
        vibrator = v
    }

    fun stop() {
        ringtone?.stop()
        ringtone = null
        vibrator?.cancel()
        vibrator = null
    }

    private val RING_ATTRIBUTES: AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()
}
