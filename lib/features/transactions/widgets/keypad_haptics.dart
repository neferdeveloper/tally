import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../settings/controllers/settings_controller.dart';

enum KeypadPulse { requested, disabled, unsupported, unavailable }

/// Used by both the amount pad and the settings preview. No amount leaves Dart.
abstract final class KeypadHaptics {
  static const _channel = MethodChannel('gelir_gider/keypad_haptics');

  static Future<KeypadPulse> pulse() async {
    if (Get.isRegistered<SettingsController>()) {
      final settings = Get.find<SettingsController>();
      if (!settings.settingsReady.value || !settings.keypadVibration.value) {
        return KeypadPulse.disabled;
      }
    }

    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    if (android) {
      try {
        final result = await _channel.invokeMethod<String>('pulse');
        return switch (result) {
          'requested' => KeypadPulse.requested,
          'disabled' => KeypadPulse.disabled,
          'unsupported' => KeypadPulse.unsupported,
          _ => KeypadPulse.unavailable,
        };
      } on MissingPluginException {
        // Only a missing handler is safe to retry. A completed request may
        // already have played, or may have been silenced by Android.
      } on PlatformException {
        return KeypadPulse.unavailable;
      }
    }
    try {
      if (android) {
        await HapticFeedback.mediumImpact();
      } else {
        await HapticFeedback.lightImpact();
      }
      return KeypadPulse.requested;
    } on PlatformException {
      return KeypadPulse.unavailable;
    } on MissingPluginException {
      return KeypadPulse.unsupported;
    }
  }
}
