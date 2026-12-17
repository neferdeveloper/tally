package com.neferdeveloper.gelirgidertakip

import android.app.Activity
import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.view.HapticFeedbackConstants

/** One foreground amount-key pulse. "requested" is not proof of physical movement. */
@Suppress("DEPRECATION")
internal class KeypadHaptics(private val activity: Activity) {
    private val vibrator: Vibrator? by lazy {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            activity.getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            activity.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private val optimizedClick by lazy {
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
            vibrator?.areAllEffectsSupported(VibrationEffect.EFFECT_HEAVY_CLICK) ==
                Vibrator.VIBRATION_EFFECT_SUPPORT_YES
    }

    fun pulse(): String {
        val view = activity.window.decorView
        if (!view.hasWindowFocus() || !view.isHapticFeedbackEnabled) return "disabled"

        try {
            // From Android 13, USAGE_TOUCH applies the current system setting itself.
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU &&
                Settings.System.getInt(
                    activity.contentResolver, Settings.System.HAPTIC_FEEDBACK_ENABLED, 1
                ) == 0
            ) return "disabled"

            val motor = vibrator ?: return "unsupported"
            if (!motor.hasVibrator()) return "unsupported"
            vibrate(motor)
            return "requested"
        } catch (_: RuntimeException) {
            // Fallback only on failure; never add a second tap to a sent pulse.
            return runCatching {
                if (view.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)) {
                    "requested"
                } else {
                    "unavailable"
                }
            }.getOrDefault("unavailable")
        }
    }

    private fun vibrate(motor: Vibrator) {
        val sdk = Build.VERSION.SDK_INT
        val durationMs = 24L
        val touch = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        if (sdk < Build.VERSION_CODES.O) {
            motor.vibrate(durationMs, touch)
            return
        }
        val effect = if (sdk >= Build.VERSION_CODES.R && optimizedClick) {
            VibrationEffect.createPredefined(VibrationEffect.EFFECT_HEAVY_CLICK)
        } else {
            val amplitude = if (motor.hasAmplitudeControl()) 210 else VibrationEffect.DEFAULT_AMPLITUDE
            VibrationEffect.createOneShot(durationMs, amplitude)
        }
        if (sdk >= Build.VERSION_CODES.TIRAMISU) {
            motor.vibrate(effect, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_TOUCH))
        } else {
            motor.vibrate(effect, touch)
        }
    }
}
