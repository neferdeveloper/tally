import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gelir_gider_takip/widgets/ui/app_surfaces.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../widgets/dialogs/delete_confirmation_dialog.dart';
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
                    Divider(color: dividerColor, height: 1),
                    Obx(() {
                      final hasKey = controller.aiApiKey.value.trim().isNotEmpty;
                      return SwitchListTile.adaptive(
                        secondary: Icon(
                          CupertinoIcons.sparkles,
                          color: secondaryColor,
                        ),
                        title: Row(
                          children: [
                            Text(
                              'AI ile Düzelt',
                              style: AppTypography.body(color: primaryColor),
                            ),
                            const SizedBox(width: 8),
                            if (!hasKey)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: secondaryColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'anahtar gerekli',
                                  style: AppTypography.caption(
                                    color: secondaryColor,
                                  ).copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Text(
                          hasKey
                              ? 'Fiş onay ekranında "AI ile düzelt" butonu görünür'
                              : 'Önce aşağıya Gemini API anahtarını gir',
                          style: AppTypography.caption(color: secondaryColor),
                        ),
                        value:
                            controller.aiScanEnabled.value && hasKey,
                        activeTrackColor: AppColors.accentOf(isDark),
                        onChanged: (value) => _toggleAiFix(
                          context,
                          controller,
                          value,
                          hasKey,
                        ),
                      );
                    }),
                    Divider(color: dividerColor, height: 1),

                    // Anahtar alanı her zaman görünür: kullanıcı önce buraya
                    // yapıştırır, sonra switch'i açar.
                    _AiKeyField(controller: controller, isDark: isDark),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariantOf(isDark),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nasıl çalışır?',
                              style: AppTypography.caption(
                                color: primaryColor,
                              ).copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '1. aistudio.google.com/apikey → "Create API key"\n'
                              '2. Çıkan AIza… ile başlayan anahtarı yukarıdaki alana yapıştır\n'
                              '3. "Kaydet"e bas, sonra AI ile Düzelt’i aç\n'
                              '4. Fiş tararken onay ekranında "AI ile düzelt"e bas\n\n'
                              'Google hesabına otomatik bağlanmaz; anahtar '
                              'girilmeden hiçbir görüntü cihazdan çıkmaz. '
                              'Yalnızca kırpılmış fiş görseli, sen bastığında '
                              'Google Gemini’ye gönderilir.',
                              style:
                                  AppTypography.caption(color: secondaryColor),
                            ),
                          ],
                        ),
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
                      trailing: Text('v1.3.2', style: AppTypography.body(color: secondaryColor)),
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

  /// AI düzeltme anahtarını aç/kapat.
  ///
  /// Anahtar yokken açmaya çalışmak, "açık ama çalışmıyor" yanılgısını
  /// üretiyordu. Artık anahtarsız açılmaz: doğrudan anahtar sorulur ve ancak
  /// geçerli bir değer girilirse ayar açık kalır.
  Future<void> _toggleAiFix(
    BuildContext context,
    SettingsController controller,
    bool value,
    bool hasKey,
  ) async {
    if (!value) {
      await controller.setAiScanEnabled(false);
      return;
    }
    if (hasKey) {
      await controller.setAiScanEnabled(true);
      return;
    }
    // Anahtar alanı zaten ekranda; kullanıcıyı oraya yönlendir.
    Get.snackbar(
      'Anahtar gerekli',
      'Önce "Gemini API Anahtarı" alanına anahtarını yapıştırıp Kaydet’e bas.',
      snackPosition: SnackPosition.BOTTOM,
      margin: const EdgeInsets.all(16),
      duration: const Duration(seconds: 3),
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

/// Gemini API anahtarı için satır içi alan.
///
/// Neden diyalog değil: anahtar girme yeri görünmüyordu. Alan her zaman
/// ekranda durur, yapıştırıp "Kaydet"e basılır. Kayıtlı anahtar maskelenir.
class _AiKeyField extends StatefulWidget {
  const _AiKeyField({required this.controller, required this.isDark});

  final SettingsController controller;
  final bool isDark;

  @override
  State<_AiKeyField> createState() => _AiKeyFieldState();
}

class _AiKeyFieldState extends State<_AiKeyField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.controller.aiApiKey.value,
  );
  bool _obscure = true;
  bool _saved = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = _text.text.trim();
    await widget.controller.setAiApiKey(value);
    if (!mounted) return;
    setState(() {
      _saved = true;
      _obscure = value.isNotEmpty;
    });
    Get.snackbar(
      value.isEmpty ? 'Anahtar silindi' : 'Anahtar kaydedildi',
      value.isEmpty
          ? 'AI düzeltmesi artık kullanılamaz.'
          : 'AI ile düzeltmeyi açabilirsin.',
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 2),
      margin: const EdgeInsets.all(16),
    );
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _saved = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final primary = AppColors.primaryOf(isDark);
    final secondary = AppColors.secondaryOf(isDark);
    final accent = AppColors.accentOf(isDark);
    final hasKey = widget.controller.aiApiKey.value.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                hasKey
                    ? CupertinoIcons.checkmark_seal_fill
                    : CupertinoIcons.lock_fill,
                size: 16,
                color: hasKey ? AppColors.incomeOf(isDark) : secondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Gemini API Anahtarı',
                  style: AppTypography.body(color: primary),
                ),
              ),
              if (hasKey)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.incomeOf(isDark).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Kayıtlı',
                    style: AppTypography.caption(
                      color: AppColors.incomeOf(isDark),
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  obscureText: _obscure,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: AppTypography.footnote(color: primary),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'AIza…',
                    hintStyle: AppTypography.footnote(color: secondary),
                    filled: true,
                    fillColor: AppColors.surfaceVariantOf(isDark),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscure
                            ? CupertinoIcons.eye
                            : CupertinoIcons.eye_slash,
                        size: 16,
                        color: secondary,
                      ),
                      tooltip: _obscure ? 'Göster' : 'Gizle',
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.hairlineOf(isDark),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.hairlineOf(isDark),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: accent, width: 1.5),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 44,
                child: FilledButton(
                  onPressed: _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: _saved ? AppColors.incomeOf(isDark) : accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _saved ? 'Kaydedildi' : 'Kaydet',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Anahtar yalnızca bu cihazda saklanır, hiçbir sunucuya gönderilmez.',
            style: AppTypography.caption(color: secondary),
          ),
        ],
      ),
    );
  }
}