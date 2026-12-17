import 'dart:io';

import 'package:hive/hive.dart';

import '../../core/constants/company_presets.dart';
import '../../core/utils/logo_resolver.dart';
import '../models/custom_company.dart';

/// Kullanıcının kendi eklediği firma / şirket logoları.
/// Telefonun içinde kalır, internete çıkmaz.
class CustomCompanyRepository {
  static const String boxName = 'app_settings_box';
  static const String storageKey = 'custom_companies';

  Future<Box> _box() => Hive.openBox(boxName);

  Future<List<CustomCompany>> getAll() async {
    final box = await _box();
    final raw = box.get(storageKey);
    if (raw is! List) return [];
    final companies = <CustomCompany>[];
    for (final item in raw) {
      if (item is Map) {
        final company = CustomCompany.fromJson(item);
        if (company == null) continue;
        if (company.logoPath.startsWith('assets/') || File(company.logoPath).existsSync()) {
          companies.add(company);
        }
      }
    }
    return companies;
  }

  /// İsim eşleşirse kullanıcının kaydettiği logoyu döner.
  Future<String?> logoFor(String name) async {
    final key = LogoResolver.normalize(name);
    if (key.isEmpty) return null;
    for (final company in await getAll()) {
      if (!LogoResolver.namesMatch(name, company.name)) continue;
      if (company.logoPath.startsWith('assets/') || File(company.logoPath).existsSync()) {
        return company.logoPath;
      }
    }
    return null;
  }

  Future<CustomCompany?> add(String name, String sourcePath) async {
    final clean = name.trim();
    if (clean.isEmpty) return null;
    final saved = await LogoResolver.importCustomLogo(sourcePath, clean);
    if (saved == null) return null;

    final preset = CompanyPresets.byName(clean);
    final company = CustomCompany(
      name: preset?.name ?? clean,
      logoPath: saved,
      isCustom: preset == null,
      originalLogo: preset?.logoAsset,
    );
    final all = await getAll();
    final key = LogoResolver.normalize(company.name);
    all.removeWhere((item) => LogoResolver.normalize(item.name) == key);
    all.add(company);
    await _save(all);
    return company;
  }

  /// Hazır markanın logosunu varsayılan görsele döndürür.
  Future<void> restoreDefault(String name) async {
    final key = LogoResolver.normalize(name);
    final all = await getAll();
    all.removeWhere((item) => LogoResolver.normalize(item.name) == key);
    await _save(all);
  }

  Future<void> remove(String name) async {
    final key = LogoResolver.normalize(name);
    final all = await getAll();
    all.removeWhere((item) => LogoResolver.normalize(item.name) == key);
    await _save(all);
  }

  Future<void> _save(List<CustomCompany> companies) async {
    final box = await _box();
    await box.put(
      storageKey,
      companies.map((item) => item.toJson()).toList(),
    );
  }
}
