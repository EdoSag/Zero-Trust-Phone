package dev.sagron.zerotrustphone

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager

/**
 * Where the Medical ID comes from: ZT Meds. ZT Phone opens it for an
 * answer; there the user unlocks, picks whose Medical ID to share and taps
 * Share (Meds' MedicalIdShare.kt). The answer is that one card as JSON.
 *
 * Only an app signed with ZT Phone's own key is asked, so another app
 * can't pose as ZT Meds and plant a card.
 */
object MedicalIdSource {
    private const val ACTION = "bz.zerotrust.action.READ_MEDICAL_ID"
    private const val EXTRA_CARD = "bz.zerotrust.extra.MEDICAL_ID"

    /** A card is a few lines of text; anything huge is not one. */
    private const val MAX_LENGTH = 64 * 1024

    /** The intent that opens ZT Meds for a Medical ID; null when it isn't installed. */
    fun intent(context: Context): Intent? {
        val pm = context.packageManager
        return pm.queryIntentActivities(Intent(ACTION), 0).firstOrNull {
            pm.checkSignatures(context.packageName, it.activityInfo.packageName) ==
                PackageManager.SIGNATURE_MATCH
        }?.let { Intent(ACTION).setClassName(it.activityInfo.packageName, it.activityInfo.name) }
    }

    /** The card in ZT Meds' answer; null when the user went back. */
    fun card(resultCode: Int, data: Intent?): String? {
        if (resultCode != android.app.Activity.RESULT_OK) return null
        return data?.getStringExtra(EXTRA_CARD)?.takeIf { it.isNotEmpty() && it.length <= MAX_LENGTH }
    }
}
