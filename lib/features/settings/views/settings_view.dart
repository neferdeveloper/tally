import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gelir_gider_takip/widgets/ui/app_surfaces.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../widgets/dialogs/delete_confirmation_dialog.dart';
import '../../reminders/reminder_service.dart';
import '../../subscriptions/controllers/subscription_controller.dart';
import '../controllers/settings_controller.dart';
import '../widgets/edit_name_dialog.dart';
import '../widgets/keypad_vibration_tile.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.isRegistered<SettingsController>()
        ? Get.find<SettingsController>()
        : Get.put(SettingsController());
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondaryColor = isDark ? AppColors.darkSecondary : AppColors.lightSecondary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final dividerColor = isDark ? AppColors.darkSurfaceVariant : AppColors.lightSurfaceVariant;
    final accentColor = isDark ? AppColors.darkAccent : AppColors.lightAccent;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ayarlar', style: AppTypography.title1(color: primaryColor)),
              const SizedBox(height: 20),

              // Profil / Kullanıcı Grubu (GlassCard)
              Text('KULLANICI PROFİLİ', style: AppTypography.caption(color: secondaryColor)),
              const SizedBox(height: 8),
              AppCard(
                useOwnLayer: false,
                padding: EdgeInsets.zero,
                shape: const AppSuperellipse(borderRadius: 16),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      CupertinoIcons.person_fill,
                      color: accentColor,
                      size: 20,
                    ),
                  ),
                  title: Text('Daktilo Metni', style: AppTypography.body(color: primaryColor)),
                  subtitle: Text('Ana ekrandaki daktilo selamlaması', style: AppTypography.caption(color: secondaryColor)),
                  trailing: Obx(
                    () => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          controller.userName.value.isEmpty ? 'Boş' : controller.userName.value,
                          style: AppTypography.callout(color: primaryColor).copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(CupertinoIcons.pencil, size: 16, color: secondaryColor),
                      ],
                    ),
                  ),
                  onTap: () async {
                    final newName = await EditNameDialog.show(
                      context,
                      currentName: controller.userName.value,
                    );
                    if (newName != null && newName.isNotEmpty) {
                      await controller.setUserName(newName);
                    }
                  },
                ),
              ),
              const SizedBox(height: 24),

              Text('ŞİRKETLER', style: AppTypography.caption(color: secondaryColor)),
              const SizedBox(height: 8),
              AppCard(
                useOwnLayer: false,
                padding: EdgeInsets.zero,
                shape: const AppSuperellipse(borderRadius: 16),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(CupertinoIcons.building_2_fill, color: accentColor, size: 20),
                  ),
                  title: Text('Tüm şirketler', style: AppTypography.body(color: primaryColor)),
                  subtitle: Text(
                    'Logoları gör, değiştir veya yeni şirket ekle',
                    style: AppTypography.caption(color: secondaryColor),
                  ),
                  trailing: Icon(CupertinoIcons.chevron_right, size: 16, color: secondaryColor),
                  onTap: () => Get.toNamed(AppRoutes.companies),
                ),
              ),
              const SizedBox(height: 24),

              // Düzenli Ödemeler & Abonelikler Grubu
              Text('DÜZENLİ GELİRLER & ÖDEMELER', style: AppTypography.caption(color: secondaryColor)),
              const SizedBox(height: 8),
              AppCard(
                useOwnLayer: false,
                padding: EdgeInsets.zero,
                shape: const AppSuperellipse(borderRadius: 16),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF375F).withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      CupertinoIcons.repeat,
                      color: Color(0xFFFF375F),
                      size: 20,
                    ),
                  ),
                  title: Text('Düzenli Gelirler & Abonelikler', style: AppTypography.body(color: primaryColor)),
                  subtitle: Text('Maaş, kira geliri, Netflix, faturalar ve otomatik ödemeler', style: AppTypography.caption(color: secondaryColor)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (Get.isRegistered<SubscriptionController>())
                        Obx(() {
                          final subs = Get.find<SubscriptionController>().subscriptions;
                          final count = subs.where((s) => s.isActive).length;
                          final incomeCount = subs.where((s) => s.isActive && s.isIncome).length;
                          return Text(
                            incomeCount > 0 ? '$count Aktif • $incomeCount Gelir' : '$count Aktif',
                            style: AppTypography.caption(color: secondaryColor).copyWith(fontWeight: FontWeight.w600),
                          );
                        }),
                      const SizedBox(width: 8),
                      Icon(CupertinoIcons.chevron_right, size: 16, color: secondaryColor),
                    ],
                  ),
                  onTap: () => Get.toNamed(AppRoutes.subscriptions),
                ),
              ),
              const SizedBox(height: 24),

              Text(ReminderService.isSupported ? 'BÜTÇE VE HATIRLATMA' : 'BÜTÇE', style: AppTypography.caption(color: secondaryColor)),
              const SizedBox(height: 8),
              AppCard(
                useOwnLayer: false,
                padding: EdgeInsets.zero,
                shape: const AppSuperellipse(borderRadius: 16),
                child: Column(
                  children: [
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(CupertinoIcons.gauge, color: accentColor, size: 20),
                      ),
                      title: Text('Bütçe Limitleri', style: AppTypography.body(color: primaryColor)),
                      subtitle: Text(
                        'Kategori başına aylık harcama sınırı',
                        style: AppTypography.caption(color: secondaryColor),
                      ),
                      trailing: Icon(CupertinoIcons.chevron_right, size: 16, color: secondaryColor),
                      onTap: () => Get.toNamed(AppRoutes.budgets),
                    ),
                    if (ReminderService.isSupported) ...[
                      Divider(color: dividerColor, height: 1),
                      Obx(
                        () => SwitchListTile.adaptive(
                          secondary: Icon(CupertinoIcons.bell, color: secondaryColor),
                          title: Text(
                            'Ödeme Hatırlatması',
                            style: AppTypography.body(color: primaryColor),
                          ),
                          subtitle: Text(
                            'Ödeme gününden bir gün önce saat 09.00 civarında',
                            style: AppTypography.caption(color: secondaryColor),
                          ),
                          value: controller.paymentReminders.value,
                          activeTrackColor: AppColors.accentOf(isDark),
                          onChanged: (value) async {
                            if (await controller.setPaymentReminders(value)) return;
                            Get.snackbar(
                              'Bildirim izni yok',
                              'Telefon ayarlarından Tally için bildirimlere izin ver.',
                              snackPosition: SnackPosition.BOTTOM,
                              margin: const EdgeInsets.all(16),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Tercihler Grubu (GlassCard)
              Text('GENEL TERCİHLER', style: AppTypography.caption(color: secondaryColor)),
              const SizedBox(height: 8),
              AppCard(
                useOwnLayer: false,
                padding: EdgeInsets.zero,
                shape: const AppSuperellipse(borderRadius: 16),
                child: Column(
                  children: [
                    // Vurgu Rengi
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                      child: Row(
                        children: [
                          Icon(
                            CupertinoIcons.paintbrush,
                            color: secondaryColor,
                            size: 20,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              'Vurgu Rengi',
                              style: AppTypography.body(color: primaryColor),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: Obx(
                        () => Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final preset in AppColors.accentPresets)
                              _AccentSwatch(
                                preset: preset,
                                selected:
                                    controller.accentId.value == preset.id,
                                isDark: isDark,
                                onTap: () => controller.setAccent(preset.id),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Obx(
                          () => Text(
                            AppColors.accentPresets
                                .firstWhere(
                                  (preset) =>
                                      preset.id == controller.accentId.value,
                                  orElse: () =>
                                      AppColors.accentPresets.first,
                                )
                                .name,
                            style: AppTypography.caption(color: secondaryColor),
                          ),
                        ),
                      ),
                    ),
                    Divider(color: dividerColor, height: 1),

                    // Tema
                    Obx(() => SwitchListTile.adaptive(
                          secondary: Icon(
                            controller.isDarkMode.value
                                ? CupertinoIcons.moon_fill
                                : CupertinoIcons.sun_max_fill,
                            color: secondaryColor,
                          ),
                          title: Text('Karanlık Mod', style: AppTypography.body(color: primaryColor)),
                          value: controller.isDarkMode.value,
                          activeTrackColor: AppColors.accentOf(isDark),
                          onChanged: controller.setDarkMode,
                        )),
                    Divider(color: dividerColor, height: 1),

                    KeypadVibrationTile(controller: controller),
                    Divider(color: dividerColor, height: 1),

                    // Para Birimi
                    ListTile(
                      leading: Icon(CupertinoIcons.money_dollar_circle, color: secondaryColor),
                      title: Text('Para Birimi', style: AppTypography.body(color: primaryColor)),
                      trailing: Obx(() => DropdownButton<String>(
                            value: controller.currencySymbol.value,
                            underline: const SizedBox.shrink(),
                            dropdownColor: surfaceColor,
                            style: AppTypography.body(color: primaryColor),
                            items: const [
                              DropdownMenuItem(value: '₺', child: Text('₺ (TRY)')),
                              DropdownMenuItem(value: r'$', child: Text(r'$ (USD)')),
                              DropdownMenuItem(value: '€', child: Text('€ (EUR)')),
                              DropdownMenuItem(value: '£', child: Text('£ (GBP)')),
                            ],
                            onChanged: (val) {
                              if (val != null) controller.setCurrency(val);
                            },
                          )),
                    ),
                    Divider(color: dividerColor, height: 1),

                    // Hafta Başlangıcı
                    ListTile(
                      leading: Icon(CupertinoIcons.calendar_today, color: secondaryColor),
                      title: Text('Haftanın İlk Günü', style: AppTypography.body(color: primaryColor)),
                      trailing: Obx(() => DropdownButton<bool>(
                            value: controller.isMondayFirst.value,
                            underline: const SizedBox.shrink(),
                            dropdownColor: surfaceColor,
                            style: AppTypography.body(color: primaryColor),
                            items: const [
                              DropdownMenuItem(value: true, child: Text('Pazartesi')),
                              DropdownMenuItem(value: false, child: Text('Pazar')),
                            ],
                            onChanged: (val) {
                              if (val != null) controller.setWeekStart(val);
                            },
                          )),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Fiş Tarama Grubu
              Text('FİŞ TARAMA', style: AppTypography.caption(color: secondaryColor)),
              const SizedBox(height: 8),
              AppCard(
                useOwnLayer: false,
                padding: EdgeInsets.zero,
                shape: const AppSuperellipse(borderRadius: 16),
                child: Column(
                  children: [
                    Obx(
                      () => SwitchListTile.adaptive(
                        secondary: Icon(
                          CupertinoIcons.viewfinder,
                          color: secondaryColor,
                        ),
                        title: Text(
                          'Otomatik Çekim',
                          style: AppTypography.body(color: primaryColor),
                        ),
                        subtitle: Text(
                          'Fiş hizalanınca 0,6 sn sonra kendiliğinden çeker',
                          style: AppTypography.caption(color: secondaryColor),
                        ),
                        value: controller.autoCapture.value,
                        activeTrackColor: isDark
                            ? AppColors.darkAccent
                            : AppColors.lightAccent,
                        onChanged: controller.setAutoCapture,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Veri Yönetimi Grubu (GlassCard)
              Text('VERİ VE YEDEKLEME', style: AppTypography.caption(color: secondaryColor)),
              const SizedBox(height: 8),
              AppCard(
                useOwnLayer: false,
                padding: EdgeInsets.zero,
                shape: const AppSuperellipse(borderRadius: 16),
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(CupertinoIcons.archivebox, color: accentColor),
                      title: Text('Tam Yedek Al', style: AppTypography.body(color: primaryColor)),
                      subtitle: Text(
                        'İşlemler, abonelikler, bütçeler, logolar ve fiş görselleri',
                        style: AppTypography.caption(color: secondaryColor),
                      ),
                      trailing: Icon(CupertinoIcons.chevron_right, size: 16, color: secondaryColor),
                      onTap: controller.exportBackup,
                    ),
                    Divider(color: dividerColor, height: 1),
                    ListTile(
                      leading: Icon(CupertinoIcons.arrow_counterclockwise, color: accentColor),
                      title: Text('Yedekten Geri Yükle', style: AppTypography.body(color: primaryColor)),
                      subtitle: Text(
                        'Mevcut kayıtlar silinmez, yedektekiler eklenir',
                        style: AppTypography.caption(color: secondaryColor),
                      ),
                      trailing: Icon(CupertinoIcons.chevron_right, size: 16, color: secondaryColor),
                      onTap: controller.importBackup,
                    ),
                    Divider(color: dividerColor, height: 1),

                    // CSV Dışa Aktar
                    ListTile(
                      leading: Icon(CupertinoIcons.share, color: isDark ? AppColors.darkAccent : AppColors.lightAccent),
                      title: Text('CSV Olarak Dışa Aktar', style: AppTypography.body(color: primaryColor)),
                      subtitle: Text('Tüm harcama geçmişini paylaş', style: AppTypography.caption(color: secondaryColor)),
                      trailing: Icon(CupertinoIcons.chevron_right, size: 16, color: secondaryColor),
                      onTap: controller.exportToCsv,
                    ),
                    Divider(color: dividerColor, height: 1),

                    // CSV İçe Aktar
                    ListTile(
                      leading: Icon(CupertinoIcons.square_arrow_down, color: isDark ? AppColors.darkAccent : AppColors.lightAccent),
                      title: Text('CSV Dosyası Ekle', style: AppTypography.body(color: primaryColor)),
                      subtitle: Text('Dışa aktardığın dosyayı geri yükle', style: AppTypography.caption(color: secondaryColor)),
                      trailing: Icon(CupertinoIcons.chevron_right, size: 16, color: secondaryColor),
                      onTap: controller.importFromCsv,
                    ),
                    Divider(color: dividerColor, height: 1),

                    // Verileri Sıfırla
                    ListTile(
                      leading: Icon(CupertinoIcons.trash, color: AppColors.dangerOf(isDark)),
                      title: Text(
                        'Tüm Verileri Sıfırla',
                        style: AppTypography.body(color: AppColors.dangerOf(isDark)),
                      ),
                      subtitle: Text('Tüm yerel kayıtları kalıcı olarak sil', style: AppTypography.caption(color: secondaryColor)),
                      onTap: () async {
                        final confirm = await DeleteConfirmationDialog.showResetConfirmation(context);
                        if (confirm) {
                          controller.resetAllData();
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Uygulama Grubu (GlassCard)
              Text('UYGULAMA', style: AppTypography.caption(color: secondaryColor)),
              const SizedBox(height: 8),
              AppCard(
                useOwnLayer: false,
                padding: EdgeInsets.zero,
                shape: const AppSuperellipse(borderRadius: 16),
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(CupertinoIcons.shield_lefthalf_fill, color: secondaryColor),
                      title: Text('Gizlilik ve Güvenlik', style: AppTypography.body(color: primaryColor)),
                      subtitle: Text('100% Çevrimdışı & Yerel Depolama (Sıfır Arka Plan)', style: AppTypography.caption(color: secondaryColor)),
                    ),
                    Divider(color: dividerColor, height: 1),
                    ListTile(
                      leading: Icon(CupertinoIcons.info_circle, color: secondaryColor),
                      title: Text('Sürüm', style: AppTypography.body(color: primaryColor)),
                      trailing: Text('v1.5.0', style: AppTypography.body(color: secondaryColor)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vurgu rengi seçeneği: renk dairesi + seçili halka.
class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({
    required this.preset,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  final AccentPreset preset;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = preset.colorFor(isDark);
    final ring = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    return Semantics(
      button: true,
      selected: selected,
      label: preset.name,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? ring : Colors.transparent,
                  width: 2.5,
                ),
                boxShadow: selected
                    ? [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 12)]
                    : null,
              ),
              child: selected
                  ? Icon(
                      CupertinoIcons.checkmark,
                      size: 18,
                      color: isDark ? const Color(0xFF14110F) : Colors.white,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
