import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../widgets/logo_crop_sheet.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/utils/csv_exchange.dart';
import '../../../core/utils/logo_resolver.dart';
import '../../../data/models/custom_company.dart';
import '../../../data/models/transaction.dart';
import '../../../data/repositories/custom_company_repository.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../reports/controllers/reports_controller.dart';
import '../../subscriptions/controllers/subscription_controller.dart';
import '../../transactions/controllers/transactions_list_controller.dart';

class SettingsController extends GetxController {
  static const String settingsBoxName = 'app_settings_box';
  late Box _settingsBox;
  late final Future<void> _initialization;

  final TransactionRepository _repository = Get.find<TransactionRepository>();
  final CustomCompanyRepository _customCompanies = CustomCompanyRepository();

  final RxString currencySymbol = '₺'.obs;
  final RxBool isMondayFirst = true.obs;
  final RxBool isDarkMode = true.obs;
  final RxBool keypadVibration = true.obs;
  final RxString userName = ''.obs;

  /// Seçili vurgu rengi (`AppColors.accentPresets` kimliklerinden biri).
  final RxString accentId = AppColors.defaultAccentId.obs;

  /// Belge kilitlenince fişin kendiliğinden çekilmesi.
  final RxBool autoCapture = true.obs;

  /// "AI ile düzelt" — varsayılan kapalı; yalnızca kullanıcı basınca ve
  /// anahtar girilmişse görüntü buluta gönderilir.
  final RxBool aiScanEnabled = false.obs;
  final RxString aiApiKey = ''.obs;

  /// İlk açılışta daktilo metni soruldu mu?
  final RxBool greetingPrompted = false.obs;
  final RxBool settingsReady = false.obs;
  final RxList<CustomCompany> customCompanies = <CustomCompany>[].obs;

  @override
  void onInit() {
    super.onInit();
    _initialization = _initSettings();
  }

  Future<void> _initSettings() async {
    _settingsBox = await Hive.openBox(settingsBoxName);
    currencySymbol.value = _settingsBox.get('currency', defaultValue: '₺');
    isMondayFirst.value = _settingsBox.get('monday_first', defaultValue: true);
    isDarkMode.value = _settingsBox.get('dark_mode', defaultValue: true);
    keypadVibration.value = _settingsBox.get('keypad_vibration') != false;
    accentId.value =
        _settingsBox.get('accent_id', defaultValue: AppColors.defaultAccentId)
            as String? ??
        AppColors.defaultAccentId;
    AppColors.setAccent(accentId.value);
    autoCapture.value =
        _settingsBox.get('scan_auto_capture', defaultValue: true) as bool? ??
        true;
    aiScanEnabled.value =
        _settingsBox.get('scan_ai_enabled', defaultValue: false) as bool? ??
        false;
    aiApiKey.value =
        _settingsBox.get('scan_ai_api_key', defaultValue: '') as String? ?? '';
    userName.value =
        _settingsBox.get('user_name', defaultValue: '') as String? ?? '';
    greetingPrompted.value =
        _settingsBox.get('greeting_prompted', defaultValue: false) as bool? ??
        false;
    customCompanies.assignAll(await _customCompanies.getAll());
    settingsReady.value = true;
    applyStoredTheme();
    for (final company in customCompanies) {
      await _syncTransactionsForCompany(company.name);
    }
  }

  /// Ayar kutusu açılana kadar bekler.
  Future<bool> whenReady() async {
    await _initialization;
    return settingsReady.value;
  }

  void applyStoredTheme() {
    AppColors.setAccent(accentId.value);
    // Vurgu rengi tema içine gömülü olduğu için tema yeniden üretilir;
    // aksi hâlde ColorScheme eski rengi taşımaya devam eder.
    Get.changeTheme(AppTheme.lightTheme);
    Get.changeThemeMode(isDarkMode.value ? ThemeMode.dark : ThemeMode.light);
  }

  /// Vurgu rengini değiştirir ve tüm uygulamayı anında günceller.
  Future<void> setAccent(String id) async {
    await _initialization;
    if (id == accentId.value) return;
    accentId.value = id;
    AppColors.setAccent(id);
    await _settingsBox.put('accent_id', id);
    Get.changeTheme(AppTheme.lightTheme);
    Get.changeThemeMode(isDarkMode.value ? ThemeMode.dark : ThemeMode.light);
  }

  Future<void> setUserName(String name) async {
    await _initialization;
    final finalName = name.trim();
    userName.value = finalName;
    greetingPrompted.value = true;
    await _settingsBox.put('user_name', finalName);
    await _settingsBox.put('greeting_prompted', true);
  }

  Future<String?> _pickAndCropLogo() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );
    final path = picked?.files.single.path;
    if (path == null) return null;
    return LogoCropSheet.show(path);
  }

  Future<void> addCustomCompany() async {
    final nameController = TextEditingController();
    final name = await Get.dialog<String>(
      AlertDialog(
        title: const Text('Firma ekle'),
        content: TextField(
          controller: nameController,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Örn: Aydem, eczane adı'),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Vazgeç')),
          TextButton(
            onPressed: () => Get.back(result: nameController.text.trim()),
            child: const Text('Logo seç'),
          ),
        ],
      ),
    );
    nameController.dispose();
    if (name == null || name.trim().isEmpty) return;

    final path = await _pickAndCropLogo();
    if (path == null) return;

    final saved = await _customCompanies.add(name.trim(), path);
    if (saved == null) {
      Get.snackbar(
        'Firma',
        'Logo kaydedilemedi.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    customCompanies.assignAll(await _customCompanies.getAll());
    await _syncTransactionsForCompany(saved.name);
    Get.snackbar(
      'Kaydedildi',
      '${saved.name} logosu eski giderlere de işlendi.',
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  /// Mevcut bir şirketin (hazır marka ya da özel) logosunu galeriden değiştirir.
  Future<void> changeCompanyLogo(String name) async {
    final path = await _pickAndCropLogo();
    if (path == null) return;

    final saved = await _customCompanies.add(name, path);
    if (saved == null) {
      Get.snackbar(
        'Logo',
        'Görsel kaydedilemedi.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    customCompanies.assignAll(await _customCompanies.getAll());
    await _syncTransactionsForCompany(saved.name);
    Get.snackbar(
      'Güncellendi',
      '${saved.name} logosu eski giderlerde de değişti.',
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  /// Hazır markayı kendi orijinal logosuna döndürür.
  Future<void> restoreCompanyLogo(String name) async {
    await _customCompanies.restoreDefault(name);
    customCompanies.assignAll(await _customCompanies.getAll());
    await _syncTransactionsForCompany(name);
    Get.snackbar(
      'Geri alındı',
      '$name varsayılan logosuna döndü.',
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  Future<void> removeCustomCompany(CustomCompany company) async {
    await _customCompanies.remove(company.name);
    customCompanies.assignAll(await _customCompanies.getAll());
    await _syncTransactionsForCompany(company.name);
  }

  /// Ayarlardaki logo, aynı isimli eski gider ve gelirlerde de görünsün.
  Future<void> _syncTransactionsForCompany(String name) async {
    final logo =
        await _customCompanies.logoFor(name) ??
        LogoResolver.getLocalAssetLogo(name);
    await _repository.updateLogosForCompany(
      matches: (candidate) => LogoResolver.namesMatch(candidate, name),
      logoPath: logo,
    );
    _refreshAfterDataChange();
  }

  Future<void> setCurrency(String symbol) async {
    await _initialization;
    currencySymbol.value = symbol;
    await _settingsBox.put('currency', symbol);
  }

  Future<void> setWeekStart(bool mondayFirst) async {
    await _initialization;
    isMondayFirst.value = mondayFirst;
    await _settingsBox.put('monday_first', mondayFirst);
    if (Get.isRegistered<DashboardController>()) {
      Get.find<DashboardController>().loadData();
    }
    if (Get.isRegistered<ReportsController>()) {
      Get.find<ReportsController>().calculateReports();
    }
  }

  Future<void> setDarkMode(bool dark) async {
    await _initialization;
    isDarkMode.value = dark;
    await _settingsBox.put('dark_mode', dark);
    Get.changeThemeMode(dark ? ThemeMode.dark : ThemeMode.light);
  }

  Future<void> setKeypadVibration(bool enabled) async {
    await _initialization;
    keypadVibration.value = enabled;
    await _settingsBox.put('keypad_vibration', enabled);
  }

  Future<void> setAutoCapture(bool enabled) async {
    await _initialization;
    autoCapture.value = enabled;
    await _settingsBox.put('scan_auto_capture', enabled);
  }

  Future<void> setAiScanEnabled(bool enabled) async {
    await _initialization;
    aiScanEnabled.value = enabled;
    await _settingsBox.put('scan_ai_enabled', enabled);
  }

  /// API anahtarı cihazda (Hive) saklanır; sunucumuza gönderilmez.
  Future<void> setAiApiKey(String key) async {
    await _initialization;
    final trimmed = key.trim();
    aiApiKey.value = trimmed;
    await _settingsBox.put('scan_ai_api_key', trimmed);
  }

  /// AI düzeltmesi kullanılabilir mi? Ayar açık ve anahtar dolu olmalı.
  bool get aiFixAvailable =>
      aiScanEnabled.value && aiApiKey.value.trim().isNotEmpty;

  Future<void> exportToCsv() async {
    final transactions = _repository.getAll();
    if (transactions.isEmpty) {
      Get.snackbar(
        'Bilgi',
        'Dışa aktarılacak işlem bulunmuyor.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final buffer = CsvExchange.export(transactions);

    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/harcamalar_${DateTime.now().millisecondsSinceEpoch}.csv',
    );
    await file.writeAsString(buffer);

    await Share.shareXFiles([
      XFile(file.path),
    ], text: 'Kişisel Harcama Takip CSV Dışa Aktarımı');
  }

  /// Dışarıdan CSV ekler. Aynı ID varsa günceller, yoksa yeni kayıt açar.
  Future<void> importFromCsv() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'txt'],
      allowMultiple: false,
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;

    final file = picked.files.single;
    String? raw;
    if (file.bytes != null) {
      raw = utf8.decode(file.bytes!, allowMalformed: true);
    } else if (file.path != null) {
      raw = await File(file.path!).readAsString();
    }
    if (raw == null || raw.trim().isEmpty) {
      Get.snackbar(
        'CSV',
        'Dosya okunamadı.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final parsed = CsvExchange.parse(raw);
    if (parsed.isEmpty) {
      Get.snackbar(
        'CSV',
        'Geçerli satır bulunamadı. Uygulamanın dışa aktardığı dosyayı kullanın.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final int added;
    final int updated;
    try {
      final prepared = <Transaction>[];
      for (final tx in parsed) {
        final lookup = tx.companyName ?? tx.title;
        var logo = await _customCompanies.logoFor(lookup);
        logo ??= LogoResolver.getLocalAssetLogo(lookup);
        logo ??= await LogoResolver.resolveAndCacheLogo(lookup);
        prepared.add(tx.copyWith(logoLocalPath: logo));
      }
      final result = await _repository.importCsvRows(prepared);
      added = result.added;
      updated = result.updated;
    } on ArgumentError {
      Get.snackbar(
        'CSV içe aktarılamadı',
        'İşlem kimliklerini (en fazla 255 bayt) ve tutarları kontrol edin.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    } catch (_) {
      Get.snackbar(
        'CSV içe aktarılamadı',
        'Dosyayı ve boş depolama alanını kontrol edip tekrar deneyin.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    _refreshAfterDataChange();
    Get.snackbar(
      'İçe aktarıldı',
      '$added yeni, $updated güncellenen işlem.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: Colors.black.withValues(alpha: 0.7),
      colorText: Colors.white,
      margin: const EdgeInsets.all(16),
      borderRadius: 14,
    );
  }

  void _refreshAfterDataChange() {
    if (Get.isRegistered<DashboardController>()) {
      Get.find<DashboardController>().loadData();
    }
    if (Get.isRegistered<TransactionsListController>()) {
      Get.find<TransactionsListController>().loadTransactions();
    }
    if (Get.isRegistered<ReportsController>()) {
      Get.find<ReportsController>().calculateReports();
    }
  }

  Future<void> resetAllData() async {
    await _repository.clearAll();
    if (Get.isRegistered<SubscriptionController>()) {
      await Get.find<SubscriptionController>().clearAll();
    }

    // Tüm ekranların verilerini anında güncelle
    _refreshAfterDataChange();

    Get.snackbar(
      'Başarılı',
      'Tüm işlemler başarıyla temizlendi.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: Colors.black.withValues(alpha: 0.7),
      colorText: Colors.white,
      margin: const EdgeInsets.all(16),
      borderRadius: 14,
    );
  }
}
