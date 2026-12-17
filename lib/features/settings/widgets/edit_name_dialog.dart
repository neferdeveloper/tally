import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:gelir_gider_takip/widgets/ui/app_surfaces.dart';
import '../../../app/theme/app_colors.dart';

abstract final class EditNameDialog {
  /// Kullanıcı adını değiştirmek için Liquid Glass tasarım diline uygun diyalog.
  static Future<String?> show(
    BuildContext context, {
    required String currentName,
    String title = 'Daktilo Metni',
    String? description,
    String placeholder = 'Örn: Ahmet',
    int maxLength = 30,
    TextCapitalization capitalization = TextCapitalization.words,
  }) async {
    final textController = TextEditingController(text: currentName);
    final helperText = description ??
        'Ana sayfadaki selamlamanın yanına yazılacak metin.\n'
            'Boş bırakırsan sadece “Günaydın,” görünür.';

    final route = RawDialogRoute<String>(
      barrierDismissible: true,
      barrierLabel: 'Vazgeç',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, anim1, anim2) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim1, anim2, child) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primaryColor = isDark
            ? AppColors.darkPrimary
            : AppColors.lightPrimary;
        final secondaryColor = isDark
            ? AppColors.darkSecondary
            : AppColors.lightSecondary;
        final accentColor = isDark
            ? AppColors.darkAccent
            : AppColors.lightAccent;
        final reducedMotion = MediaQuery.disableAnimationsOf(ctx);
        final curvedVal = reducedMotion
            ? 1.0
            : Curves.easeOutBack.transform(anim1.value);
        return Transform.scale(
          scale: curvedVal,
          child: Opacity(
            opacity: anim1.value.clamp(0.0, 1.0),
            child: Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              insetPadding: const EdgeInsets.symmetric(horizontal: 24),
              child: AppCard(
                useOwnLayer: true,
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                shape: const AppSuperellipse(borderRadius: 30),
                settings: AppSurfaceSettings(
                  glassColor: isDark
                      ? const Color(0x35000000)
                      : const Color(0x40FFFFFF),
                  blur: 24,
                  thickness: 16,
                  saturation: 1.25,
                  refractiveIndex: 1.15,
                  ambientStrength: 0.1,
                  lightIntensity: 0.25,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Başlık
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: primaryColor,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Avatar / Kullanıcı İkonu (Mavi Işıma)
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accentColor.withValues(alpha: 0.14),
                          boxShadow: [
                            BoxShadow(
                              color: accentColor.withValues(alpha: 0.30),
                              blurRadius: 20,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Icon(
                          CupertinoIcons
                              .person_crop_circle_fill_badge_checkmark,
                          size: 38,
                          color: accentColor,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Açıklama Metni
                      Text(
                        helperText,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          fontWeight: FontWeight.w400,
                          color: secondaryColor,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Şık Metin Kutusu (Liquid Glass kapsayıcı içinde)
                      Container(
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white : Colors.black)
                              .withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: (isDark ? Colors.white : Colors.black)
                                .withValues(alpha: 0.12),
                            width: 1,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        child: CupertinoTextField(
                          controller: textController,
                          autofocus: true,
                          maxLength: maxLength,
                          textCapitalization: capitalization,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: primaryColor,
                          ),
                          placeholder: placeholder,
                          placeholderStyle: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            color: secondaryColor.withValues(alpha: 0.6),
                          ),
                          decoration: null,
                          clearButtonMode: OverlayVisibilityMode.editing,
                          onSubmitted: (val) =>
                              Navigator.of(ctx).pop(val.trim()),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Butonlar: Vazgeç ve Kaydet
                      Row(
                        children: [
                          // Sol Buton: Vazgeç
                          Expanded(
                            child: AppButton.custom(
                              useOwnLayer: true,
                              shape: const AppSuperellipse(
                                borderRadius: 24,
                              ),
                              onTap: () => Navigator.of(ctx).pop(null),
                              child: Container(
                                height: 48,
                                decoration: BoxDecoration(
                                  color: (isDark ? Colors.white : Colors.black)
                                      .withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Vazgeç',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: primaryColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),

                          // Sağ Buton: Kaydet
                          Expanded(
                            child: AppButton.custom(
                              useOwnLayer: true,
                              shape: const AppSuperellipse(
                                borderRadius: 24,
                              ),
                              onTap: () {
                                Navigator.of(
                                  ctx,
                                ).pop(textController.text.trim());
                              },
                              child: Container(
                                height: 48,
                                decoration: BoxDecoration(
                                  color: accentColor,
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: [
                                    BoxShadow(
                                      color: accentColor.withValues(
                                        alpha: 0.35,
                                      ),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: const Text(
                                  'Kaydet',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    final result = await Navigator.of(context, rootNavigator: true).push(route);
    // Geri geçiş sırasında metin alanı hâlâ ağaçta bulunabilir.
    await route.completed;
    textController.dispose();
    return result;
  }
}
