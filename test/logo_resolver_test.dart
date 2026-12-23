import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/core/constants/company_presets.dart';
import 'package:gelir_gider_takip/core/utils/logo_resolver.dart';

void main() {
  test('dağıtımda üçüncü taraf marka logosu yoktur', () {
    expect(LogoResolver.localAssetMap, isEmpty);
    expect(CompanyPresets.all.where((p) => p.logoAsset != null), isEmpty);
    expect(Directory('assets/logos').existsSync(), isFalse);
  });

  test('marka adları baş harfle gösterilir', () {
    expect(LogoResolver.getLocalAssetLogo('Migros'), isNull);
    expect(LogoResolver.getInitials('Migros'), isNotEmpty);
  });
}
