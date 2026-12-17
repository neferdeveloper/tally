import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:gelir_gider_takip/widgets/ui/app_surfaces.dart';
import '../../app/theme/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../data/models/transaction.dart';

abstract final class DeleteConfirmationDialog {
  /// Videodaki arayüz düzenini Liquid Glass cam shader efektleri ile birleştiren onay diyaloğu.
  /// Ortada kırmızı çöp kutusu, altında uyarı metni ve iki adet Liquid Glass kapsül buton:
  /// - Sol buton (Gri Liquid Glass kapsül, Kırmızı yazı): "Sil" -> true döner
  /// - Sağ buton (Kırmızı Liquid Glass kapsül, Beyaz yazı): "Vazgeç" -> false döner
  static Future<bool> show(
    BuildContext context, {
    required Transaction transaction,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondaryColor = isDark ? AppColors.darkSecondary : AppColors.lightSecondary;
    final amountFormatted = CurrencyFormatter.format(transaction.amount);

    final result = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Vazgeç',
      barrierColor: Colors.black.withValues(alpha: isDark ? 0.65 : 0.40),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, anim1, anim2) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim1, anim2, child) {
        final curvedVal = Curves.easeOutBack.transform(anim1.value);
        return Transform.scale(
          scale: curvedVal,
          child: Opacity(
            opacity: anim1.value.clamp(0.0, 1.0),
            child: Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              insetPadding: const EdgeInsets.symmetric(horizontal: 28),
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Başlık (Videodaki "Delete Account" konumu)
                    Text(
                      'İşlemi Sil',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: primaryColor,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Kırmızı Çöp Kutusu İkonu (Videodaki gibi)
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFFF3B30).withValues(alpha: 0.12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFF3B30).withValues(alpha: 0.25),
                            blurRadius: 18,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: const Icon(
                        CupertinoIcons.trash_fill,
                        size: 42,
                        color: Color(0xFFFF3B30),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Açıklama Metni (Videodaki gibi)
                    Text(
                      'Bu işlem geri alınamaz.\nİşlem verisi kalıcı olarak silinecektir.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        fontWeight: FontWeight.w400,
                        color: secondaryColor,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Silinen İşlemin Bilgi Rozeti (Liquid Glass İç Kart)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        '${transaction.title} • ${transaction.isIncome ? '+' : '-'}$amountFormatted',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: primaryColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // İki Liquid Glass Buton (Videodaki gibi yan yana iki kapsül buton)
                    Row(
                      children: [
                        // Sol Buton: Açık Gri Liquid Glass Kapsül, Kırmızı Yazı -> "Sil"
                        Expanded(
                          child: AppButton.custom(
                            useOwnLayer: true,
                            shape: const AppSuperellipse(borderRadius: 24),
                            onTap: () => Navigator.of(ctx).pop(true),
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              alignment: Alignment.center,
                              child: const Text(
                                'Sil',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFFF3B30),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Sağ Buton: Kırmızı Liquid Glass Kapsül, Beyaz Yazı -> "Vazgeç"
                        Expanded(
                          child: AppButton.custom(
                            useOwnLayer: true,
                            shape: const AppSuperellipse(borderRadius: 24),
                            onTap: () => Navigator.of(ctx).pop(false),
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFFF3B30),
                                    Color(0xFFFF2D55),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFFF3B30).withValues(alpha: 0.40),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: const Text(
                                'Vazgeç',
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
        );
      },
    );

    return result ?? false;
  }

  /// "Tüm Verileri Sıfırla" için iOS Liquid Glass onay diyaloğu.
  /// Ortada kırmızı çöp kutusu, uyarı metni ve yan yana iki adet Liquid Glass kapsül buton:
  /// - Sol buton (Açık gri Liquid Glass kapsül, Kırmızı yazı): "Sıfırla" -> true döner
  /// - Sağ buton (Kırmızı gradyan Liquid Glass kapsül, Beyaz yazı): "Vazgeç" -> false döner
  static Future<bool> showResetConfirmation(BuildContext context) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondaryColor = isDark ? AppColors.darkSecondary : AppColors.lightSecondary;

    final result = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Vazgeç',
      barrierColor: Colors.black.withValues(alpha: isDark ? 0.65 : 0.40),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, anim1, anim2) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim1, anim2, child) {
        final curvedVal = Curves.easeOutBack.transform(anim1.value);
        return Transform.scale(
          scale: curvedVal,
          child: Opacity(
            opacity: anim1.value.clamp(0.0, 1.0),
            child: Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              insetPadding: const EdgeInsets.symmetric(horizontal: 28),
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Başlık
                    Text(
                      'Tüm Verileri Sıfırla',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: primaryColor,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Kırmızı Çöp Kutusu İkonu (Parlamalı)
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFFF3B30).withValues(alpha: 0.12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFF3B30).withValues(alpha: 0.25),
                            blurRadius: 18,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: const Icon(
                        CupertinoIcons.trash_fill,
                        size: 42,
                        color: Color(0xFFFF3B30),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Açıklama Metni
                    Text(
                      'Tüm harcama ve gelir kayıtlarınız\ncihazdan kalıcı olarak silinecektir.\nBu işlem geri alınamaz.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        fontWeight: FontWeight.w400,
                        color: secondaryColor,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Kapsam Rozeti
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        'Tüm Kayıtlar & Ayarlar',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.dangerOf(isDark),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // İki Liquid Glass Buton
                    Row(
                      children: [
                        // Sol Buton: Açık Gri Liquid Glass Kapsül, Kırmızı Yazı -> "Sıfırla"
                        Expanded(
                          child: AppButton.custom(
                            useOwnLayer: true,
                            shape: const AppSuperellipse(borderRadius: 24),
                            onTap: () => Navigator.of(ctx).pop(true),
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              alignment: Alignment.center,
                              child: const Text(
                                'Sıfırla',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFFF3B30),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Sağ Buton: Kırmızı Liquid Glass Kapsül, Beyaz Yazı -> "Vazgeç"
                        Expanded(
                          child: AppButton.custom(
                            useOwnLayer: true,
                            shape: const AppSuperellipse(borderRadius: 24),
                            onTap: () => Navigator.of(ctx).pop(false),
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFFF3B30),
                                    Color(0xFFFF2D55),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFFF3B30).withValues(alpha: 0.40),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: const Text(
                                'Vazgeç',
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
        );
      },
    );

    return result ?? false;
  }

  /// Genel onay diyaloğu (Abonelik silme vb.)
  static Future<bool> showConfirmation(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Sil',
    String? itemBadge,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondaryColor = isDark ? AppColors.darkSecondary : AppColors.lightSecondary;

    final result = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Vazgeç',
      barrierColor: Colors.black.withValues(alpha: isDark ? 0.65 : 0.40),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, anim1, anim2) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim1, anim2, child) {
        final curvedVal = Curves.easeOutBack.transform(anim1.value);
        return Transform.scale(
          scale: curvedVal,
          child: Opacity(
            opacity: anim1.value.clamp(0.0, 1.0),
            child: Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              insetPadding: const EdgeInsets.symmetric(horizontal: 28),
              child: AppCard(
                useOwnLayer: true,
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                shape: const AppSuperellipse(borderRadius: 30),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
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
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFFF3B30).withValues(alpha: 0.12),
                      ),
                      child: const Icon(
                        CupertinoIcons.trash_fill,
                        size: 42,
                        color: Color(0xFFFF3B30),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        fontWeight: FontWeight.w400,
                        color: secondaryColor,
                      ),
                    ),
                    if (itemBadge != null && itemBadge.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          itemBadge,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: primaryColor,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton.custom(
                            useOwnLayer: true,
                            shape: const AppSuperellipse(borderRadius: 24),
                            onTap: () => Navigator.of(ctx).pop(true),
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                confirmLabel,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFFF3B30),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppButton.custom(
                            useOwnLayer: true,
                            shape: const AppSuperellipse(borderRadius: 24),
                            onTap: () => Navigator.of(ctx).pop(false),
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFFF3B30),
                                    Color(0xFFFF2D55),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              alignment: Alignment.center,
                              child: const Text(
                                'Vazgeç',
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
        );
      },
    );

    return result ?? false;
  }
}
