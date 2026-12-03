package dev.sagron.zerotrustphone

/**
 * The vibration patterns a contact's calls can have, by the id saved with
 * the contact (lib/services/vibration_patterns.dart). Timings are
 * off/on/off/... in milliseconds and repeat from the start while ringing.
 */
object VibrationPatterns {
    /** The contact's calls don't vibrate at all. */
    const val NONE = "none"

    /** How ZT Phone vibrates with a contact's own ringtone and no pattern. */
    val DEFAULT = longArrayOf(0, 1000, 1000)

    /** Null for [NONE] and for an id this version doesn't know. */
    fun timings(id: String?): LongArray? = when (id) {
        "short" -> longArrayOf(0, 250, 1750)
        "long" -> longArrayOf(0, 2000, 1000)
        "heartbeat" -> longArrayOf(0, 120, 120, 220, 1200)
        "rapid" -> longArrayOf(0, 150, 150)
        else -> null
    }

    fun known(id: String?): Boolean = id == NONE || timings(id) != null
}
