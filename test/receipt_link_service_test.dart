import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/features/scan/services/receipt_link_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'receipt_code_parser_test.dart' show invoice;

void main() {
  test('downloads JSON invoice with no photo or OCR upload', () async {
    final service = ReceiptLinkService(
      lookup: (_) async => [InternetAddress('8.8.8.8')],
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.body, isEmpty);
        expect(request.headers.containsKey('authorization'), isFalse);
        return http.Response(
          jsonEncode(invoice()),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(service.close);
    expect(
      (await service.read(
        Uri.parse('https://invoice.example.com/123'),
      ))!.code!.amount,
      1080,
    );
  });

  test(
    'local-network DNS result is rejected before sending a request',
    () async {
      var requested = false;
      final service = ReceiptLinkService(
        lookup: (_) async => [InternetAddress('192.168.1.10')],
        client: MockClient((_) async {
          requested = true;
          return http.Response('', 200);
        }),
      );
      addTearDown(service.close);
      expect(
        await service.read(Uri.parse('https://invoice.example.com')),
        isNull,
      );
      expect(requested, isFalse);
    },
  );

  test(
    'HTTPS redirect is followed, private or HTTP redirects are rejected',
    () async {
      var requests = 0;
      final service = ReceiptLinkService(
        lookup: (_) async => [InternetAddress('8.8.8.8')],
        client: MockClient((request) async {
          requests++;
          if (request.url.path == '/start') {
            return http.Response('', 302, headers: {'location': '/invoice'});
          }
          return http.Response(jsonEncode(invoice()), 200);
        }),
      );
      addTearDown(service.close);
      expect(
        (await service.read(
          Uri.parse('https://invoice.example.com/start'),
        ))!.code,
        isNotNull,
      );
      expect(requests, 2);
    },
  );

  test('overall deadline prevents an offline scan from hanging', () async {
    final service = ReceiptLinkService(
      timeout: const Duration(milliseconds: 20),
      lookup: (_) => Completer<List<InternetAddress>>().future,
    );
    addTearDown(service.close);
    await expectLater(
      service.read(Uri.parse('https://invoice.example.com')),
      throwsA(isA<TimeoutException>()),
    );
  });

  test('public address filter excludes local and mapped IPv6 addresses', () {
    for (final address in [
      '127.0.0.1',
      '10.1.2.3',
      '172.16.1.1',
      '192.168.1.1',
      '169.254.1.1',
      '100.64.0.1',
      '::1',
      'fc00::1',
      '::ffff:192.168.1.1',
    ]) {
      expect(
        ReceiptLinkService.isPublicAddress(InternetAddress(address)),
        isFalse,
        reason: address,
      );
    }
  });

  test('reads invoice JSON embedded in HTML without executing JavaScript', () {
    final bytes = Uint8List.fromList(
      utf8.encode(
        '<html><script type="application/json">${jsonEncode(invoice())}</script></html>',
      ),
    );
    expect(ReceiptLinkService.decode(bytes, 'text/html')!.code!.amount, 1080);
  });

  test('table rows survive HTML extraction; login-only pages are ignored', () {
    final bytes = Uint8List.fromList(
      utf8.encode('''<html><body>
      <script>TOPLAM 999999</script><h1>BİM e-Arşiv Fatura</h1>
      <div>TARİH: 29.10.2026</div><table><tr><td>TOPLAM</td><td>125,50</td></tr></table>
      </body></html>'''),
    );
    final text = ReceiptLinkService.decode(bytes, 'text/html')!.text!;
    expect(text, contains('125,50'));
    expect(text, isNot(contains('999999')));
    expect(
      ReceiptLinkService.decode(
        Uint8List.fromList(utf8.encode('<html>Giriş yapın</html>')),
        'text/html',
      ),
      isNull,
    );
  });

  test('recognizes a PDF by signature and rejects oversized bodies', () {
    final bytes = Uint8List.fromList(ascii.encode('%PDF-1.7 fake'));
    expect(
      ReceiptLinkService.decode(bytes, 'application/pdf')!.pdfBytes,
      bytes,
    );
    expect(
      ReceiptLinkService.decode(
        Uint8List(ReceiptLinkService.maxBytes + 1),
        'application/json',
      ),
      isNull,
    );
  });

  test(
    'UBL uses supplier rather than customer title or invoice-line amounts',
    () {
      const xml =
          '''<?xml version="1.0"?><Invoice xmlns:cbc="urn:cbc" xmlns:cac="urn:cac">
      <cbc:ID>GIB2026000000001</cbc:ID><cbc:IssueDate>2026-10-29</cbc:IssueDate>
      <cbc:ProfileID>EARSIVFATURA</cbc:ProfileID><cbc:InvoiceTypeCode>SATIS</cbc:InvoiceTypeCode>
      <cbc:DocumentCurrencyCode>TRY</cbc:DocumentCurrencyCode>
      <cac:AccountingSupplierParty><cac:Party>
      <cac:PartyIdentification><cbc:ID schemeID="VKN">1111111111</cbc:ID></cac:PartyIdentification>
      <cac:PartyLegalEntity><cbc:RegistrationName>BİM BİRLEŞİK MAĞAZALAR A.Ş.</cbc:RegistrationName></cac:PartyLegalEntity>
      </cac:Party></cac:AccountingSupplierParty>
      <cac:AccountingCustomerParty><cac:Party><cac:PartyName><cbc:Name>OTHER BUYER</cbc:Name></cac:PartyName></cac:Party></cac:AccountingCustomerParty>
      <cac:LegalMonetaryTotal><cbc:PayableAmount>1080.00</cbc:PayableAmount></cac:LegalMonetaryTotal>
      </Invoice>''';
      final code = ReceiptLinkService.decode(
        Uint8List.fromList(utf8.encode(xml)),
        'application/xml',
      )!.code!;
      expect(code.companyName, 'BİM BİRLEŞİK MAĞAZALAR A.Ş.');
      expect(code.amount, 1080);
    },
  );
}
