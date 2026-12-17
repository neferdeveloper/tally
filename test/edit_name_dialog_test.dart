import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/app/theme/app_colors.dart';
import 'package:gelir_gider_takip/features/settings/widgets/edit_name_dialog.dart';

void main() {
  testWidgets('açık pencerenin yazıları tema değişince güncellenir', (
    tester,
  ) async {
    final mode = ValueNotifier(ThemeMode.light);
    addTearDown(mode.dispose);
    String? saved;
    await tester.pumpWidget(
      ValueListenableBuilder<ThemeMode>(
        valueListenable: mode,
        builder: (_, themeMode, _) => MaterialApp(
          theme: ThemeData.light(),
          darkTheme: ThemeData.dark(),
          themeMode: themeMode,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                child: const Text('Aç'),
                onPressed: () async {
                  saved = await EditNameDialog.show(
                    context,
                    currentName: 'Alex',
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text('Daktilo Metni')).style!.color,
      AppColors.lightPrimary,
    );
    mode.value = ThemeMode.dark;
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text('Daktilo Metni')).style!.color,
      AppColors.darkPrimary,
    );
    await tester.enterText(find.byType(CupertinoTextField), 'Yeni ad');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(saved, 'Yeni ad');
    expect(tester.takeException(), isNull);
  });
}
