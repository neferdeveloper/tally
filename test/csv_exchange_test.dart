import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/core/utils/csv_exchange.dart';
import 'package:gelir_gider_takip/data/models/transaction.dart';

void main() {
  test('çok satırlı ve tırnaklı alanlar geri okunur', () {
    final tx = Transaction(
      id: 'multiline',
      amount: 10,
      title: 'Market, "alışveriş"',
      categoryId: 'market',
      date: DateTime(2026, 10, 22),
      type: TransactionType.expense,
      note: 'Birinci satır\nİkinci "satır", not',
    );
    final parsed = CsvExchange.parse(CsvExchange.export([tx]));
    expect(parsed, hasLength(1));
    expect(parsed.single.title, tx.title);
    expect(parsed.single.note, tx.note);
  });

  test('sonlu olmayan tutarlar, geçersiz tarihler ve türler atlanır', () {
    const raw =
        'ID,Tur,Baslik,Tutar,Kategori,Tarih,Sirket,Not\n'
        '1,Gider,A,NaN,market,2026-01-01,,\n'
        '2,Gider,B,Infinity,market,2026-01-01,,\n'
        '3,Gider,C,10,market,gecersiz,,\n'
        '4,Bilinmeyen,D,10,market,2026-01-01,,\n';
    expect(CsvExchange.parse(raw), isEmpty);
  });

  test('dışa aktarılan csv geri okunur', () {
    final original = Transaction(
      id: 'abc-1',
      amount: 1250.5,
      title: 'Elektrik faturası',
      categoryId: 'faturalar',
      date: DateTime.utc(2026, 3, 12, 10, 30),
      note: 'Mart, 2026',
      type: TransactionType.expense,
      companyName: 'AYEDAŞ',
    );

    final csv = CsvExchange.export([original]);
    final parsed = CsvExchange.parse(csv);

    expect(parsed, hasLength(1));
    expect(parsed.first.id, 'abc-1');
    expect(parsed.first.amount, 1250.5);
    expect(parsed.first.title, 'Elektrik faturası');
    expect(parsed.first.companyName, 'AYEDAŞ');
    expect(parsed.first.note, 'Mart, 2026');
    expect(parsed.first.isExpense, isTrue);
    expect(parsed.first.categoryId, 'faturalar');
  });

  test('bozuk ve tutarsız satırlar atlanır', () {
    const raw =
        'ID,Tur,Baslik,Tutar,Kategori,Tarih,Sirket,Not\n'
        '1,Gelir,Maaş,abc,maas,2026-01-01T00:00:00.000,,\n'
        '2,Gider,,10,market,2026-01-01T00:00:00.000,,\n';
    expect(CsvExchange.parse(raw), isEmpty);
  });

  test('spreadsheet formulas are inert and Tally text round-trips', () {
    final values = [
      '=1+1',
      '+1',
      '-1',
      '@SUM(1)',
      '  =1',
      '\t=1',
      '\n=1',
      '\r=1',
      '\u200b=1',
      '＝1',
      "'=1",
      "'literal",
      'plain',
    ];
    for (final value in values) {
      final tx = Transaction(
        id: 'test',
        amount: 1,
        title: value,
        categoryId: 'market',
        date: DateTime(2026, 1, 1),
        type: TransactionType.expense,
        companyName: value,
        note: value,
      );
      final csv = CsvExchange.export([tx]);
      if (value != 'plain') expect(csv, contains("'$value"));
      final parsed = CsvExchange.parse(csv).single;
      expect(parsed.title, value);
      expect(parsed.companyName, value);
      expect(parsed.note, value);
    }
  });

  test('legacy CSV is not decoded as escaped Tally CSV', () {
    const csv =
        "ID,Tur,Baslik,Tutar,Kategori,Tarih,Sirket,Not\r\n"
        "test,Gider,'=literal,10,market,2026-01-01,,\r\n";
    expect(CsvExchange.parse(csv).single.title, "'=literal");
  });

  test('CSV amounts have a sensible upper bound', () {
    const csv =
        'ID,Tur,Baslik,Tutar,Kategori,Tarih,Sirket,Not\n'
        'id,Gider,A,1000000000001,market,2026-01-01,,\n';
    expect(CsvExchange.parse(csv), isEmpty);
  });
}
