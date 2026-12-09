package dev.sagron.zerotrustphone

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.telecom.TelecomManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The Medical ID, over the lock screen: opened from the lock screen
 * notice ([MedicalIdNotice]) by whoever holds the phone, without
 * unlocking it. Runs `medicalIdMain` in lib/main.dart, a small app with
 * only this card: no account, no vault, no network. It reads the card the
 * user chose to keep for the lock screen and can call its emergency
 * contacts; nothing else of ZT Phone is reachable from here.
 */
class MedicalIdActivity : FlutterActivity() {
    override fun getDartEntrypointFunctionName(): String = "medicalIdMain"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zt_phone/medical_id")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "call" -> {
                        callContact(call.argument<String>("number") ?: "")
                        result.success(null)
                    }
                    "close" -> {
                        finishAndRemoveTask()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /** Calls an emergency contact; the call screen opens over the lock screen too. */
    private fun callContact(number: String) {
        if (number.isBlank()) return
        val uri = Uri.fromParts("tel", number, null)
        try {
            if (checkSelfPermission(Manifest.permission.CALL_PHONE) == PackageManager.PERMISSION_GRANTED) {
                getSystemService(TelecomManager::class.java).placeCall(uri, null)
            } else {
                startActivity(Intent(Intent.ACTION_DIAL, uri))
            }
        } catch (e: Exception) {
            // No telephony, or the call was refused: the number stays on the screen.
        }
    }
}
