package dev.sagron.zerotrustphone

import android.content.Context
import android.content.Intent
import bz.zerotrust.core.ZtIntents
import bz.zerotrust.core.ZtSameSigner

/**
 * Where the Medical ID comes from: ZT Meds. ZT Phone opens it for an
 * answer; there the user unlocks, picks whose Medical ID to share and taps
 * Share (Meds' MedicalIdShare.kt). The answer is that one card as JSON.
 *
 * Only an app signed with ZT Phone's own key is asked, so another app
 * can't pose as ZT Meds and plant a card.
 */
object MedicalIdSource {
    /** The suite's names, from Core's one list. */
    private const val ACTION = ZtIntents.ACTION_READ_MEDICAL_ID
    private const val EXTRA_CARD = ZtIntents.EXTRA_MEDICAL_ID

    /** A card is a few lines of text; anything huge is not one. */
    private const val MAX_LENGTH = 64 * 1024

    /** The intent that opens ZT Meds for a Medical ID; null when it isn't installed. */
    fun intent(context: Context): Intent? {
        val pm = context.packageManager
        return pm.queryIntentActivities(Intent(ACTION), 0).firstOrNull {
            // Core's one check: exact current signers, false on any error.
            ZtSameSigner.matches(context, it.activityInfo.packageName)
        }?.let { Intent(ACTION).setClassName(it.activityInfo.packageName, it.activityInfo.name) }
    }

    /** The card in ZT Meds' answer; null when the user went back. */
    fun card(resultCode: Int, data: Intent?): String? {
        if (resultCode != android.app.Activity.RESULT_OK) return null
        return data?.getStringExtra(EXTRA_CARD)?.takeIf { it.isNotEmpty() && it.length <= MAX_LENGTH }
    }
}
