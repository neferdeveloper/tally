import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../transactions/widgets/keypad_haptics.dart';
import '../controllers/settings_controller.dart';

class KeypadVibrationTile extends StatelessWidget {
  const KeypadVibrationTile({super.key, required this.controller});

  final SettingsController controller;

  Future<void> _preview(BuildContext context) async {
    final result = await KeypadHaptics.pulse();
    if (!context.mounted) return;
    final message = switch (result) {
      KeypadPulse.requested =>
        'Hissetmediysen telefonun dokunma titreşimini ve titreşim şiddetini kontrol et.',
      KeypadPulse.disabled => 'Dokunma titreşimi kapalı.',
      KeypadPulse.unsupported => 'Bu cihazda titreşim desteği bulunamadı.',
      KeypadPulse.unavailable =>
        'Titreşim başlatılamadı. Telefonun titreşim ayarlarını kontrol et.',
    };
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppColors.accentOf(dark);
    final primary = dark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondary = dark ? AppColors.darkSecondary : AppColors.lightSecondary;
    return Obx(() {
      final ready = controller.settingsReady.value;
      final enabled = controller.keypadVibration.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile.adaptive(
            secondary: Icon(Icons.vibration, color: secondary),
            title: Text(
              'Tuş titreşimi',
              style: AppTypography.body(color: primary),
            ),
            subtitle: Text(
              'Tutar girerken rakam, virgül ve silme tuşlarında.',
              style: AppTypography.caption(color: secondary),
            ),
            value: enabled,
            activeTrackColor: accent,
            onChanged: ready ? controller.setKeypadVibration : null,
          ),
          if (ready && enabled)
            Padding(
              padding: const EdgeInsets.only(left: 44, right: 12),
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: accent,
                  enableFeedback: false,
                ),
                onPressed: () => _preview(context),
                child: const Text('Titreşimi dene'),
              ),
            ),
        ],
      );
    });
  }
}
