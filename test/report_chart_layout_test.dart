import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/features/reports/controllers/reports_controller.dart';
import 'package:gelir_gider_takip/features/reports/widgets/trend_line_chart.dart';

void main() {
  testWidgets('yüksek tutarlı grafik dar ekranda ve büyük yazıda taşmaz', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(20),
              child: TrendLineChart(
                data: [
                  TrendPointData(
                    expense: 1000000,
                    income: 2000000,
                    label: '1. Hft',
                  ),
                  TrendPointData(
                    expense: 1234567,
                    income: 2345678,
                    label: '2. Hft',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Gelir:'), findsOneWidget);
    expect(find.text('Gider:'), findsOneWidget);
  });
}
