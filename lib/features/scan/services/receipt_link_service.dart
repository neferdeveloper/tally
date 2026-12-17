import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:html/parser.dart' as html;
import 'package:html/dom.dart' as dom;
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:xml/xml.dart';

import '../utils/receipt_code_parser.dart';

class ReceiptLinkResult {
  const ReceiptLinkResult({this.code, this.text, this.pdfBytes});
  final ReceiptCodeData? code;
  final String? text;
  final Uint8List? pdfBytes;
}

/// Reads public HTTPS invoice links. Login, CAPTCHA and JavaScript-only pages
/// fall back to the receipt photo; no OCR/photo data is uploaded.
class ReceiptLinkService {
  ReceiptLinkService({
    http.Client? client,
    Future<List<InternetAddress>> Function(String)? lookup,
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? _publicClient(),
       _lookup = lookup ?? InternetAddress.lookup;

  final http.Client _client;
  final Future<List<InternetAddress>> Function(String) _lookup;
  final Duration timeout;
  static const maxBytes = 10 * 1024 * 1024;

  static http.Client _publicClient() {
    final native = HttpClient();
    native.findProxy = (_) => 'DIRECT';
    native.connectionFactory = (uri, proxyHost, proxyPort) async {
      final addresses = await InternetAddress.lookup(uri.host);
      if (addresses.isEmpty ||
          addresses.any((address) => !isPublicAddress(address))) {
        throw const SocketException('Invoice link is not a public address');
      }
      // Pin the actual connection to the address checked here, so a second
      // DNS resolution cannot redirect the request onto a local network.
      return Socket.startConnect(addresses.first, uri.port);
    };
    return IOClient(native);
  }

  void close() => _client.close();

  Future<ReceiptLinkResult?> read(Uri uri) async {
    // The caller creates a service per scan and closes it in finally, which
    // also cancels an outstanding HTTP request after the overall timeout.
    return _read(uri).timeout(timeout);
  }

  Future<ReceiptLinkResult?> _read(Uri uri) async {
    for (var redirect = 0; redirect <= 3; redirect++) {
      if (ReceiptCodeParser.invoiceLink(uri.toString()) == null) return null;
      final addresses = await _lookup(uri.host);
      if (addresses.isEmpty ||
          addresses.any((address) => !isPublicAddress(address))) {
        return null;
      }
      final request = http.Request('GET', uri)
        ..followRedirects = false
        ..headers['Accept'] =
            'application/json, application/xml, text/html, application/pdf';
      final response = await _client.send(request);
      if ([301, 302, 303, 307, 308].contains(response.statusCode)) {
        final location = response.headers['location'];
        // Cancel the old response rather than retaining an unbounded stream.
        await response.stream.listen((_) {}).cancel();
        if (location == null || redirect == 3) return null;
        uri = uri.resolve(location);
        continue;
      }
      if (response.statusCode != 200 ||
          (response.contentLength ?? 0) > maxBytes) {
        await response.stream.listen((_) {}).cancel();
        return null;
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.stream) {
        if (bytes.length + chunk.length > maxBytes) {
          throw const FormatException('invoice-too-large');
        }
        bytes.add(chunk);
      }
      return decode(bytes.takeBytes(), response.headers['content-type'] ?? '');
    }
    return null;
  }

  static bool isPublicAddress(InternetAddress address) {
    if (address.isLoopback || address.isLinkLocal || address.isMulticast) {
      return false;
    }
    final b = address.rawAddress;
    if (address.type == InternetAddressType.IPv6) {
      // Only global-unicast IPv6. Reject mapped IPv4 and local/reserved ranges.
      return (b[0] & 0xe0) == 0x20 &&
          !(b[0] == 0x20 && b[1] == 1 && b[2] == 0x0d && b[3] == 0xb8);
    }
    return b[0] != 0 &&
        b[0] != 10 &&
        b[0] != 127 &&
        !(b[0] == 169 && b[1] == 254) &&
        !(b[0] == 172 && b[1] >= 16 && b[1] <= 31) &&
        !(b[0] == 192 && b[1] == 168) &&
        !(b[0] == 100 && b[1] >= 64 && b[1] <= 127) &&
        b[0] < 224;
  }

  /// Does not execute scripts or follow links embedded in a downloaded page.
  static ReceiptLinkResult? decode(Uint8List bytes, String contentType) {
    if (bytes.length > maxBytes) return null;
    if (bytes.length >= 5 &&
        ascii.decode(bytes.sublist(0, 5), allowInvalid: true) == '%PDF-') {
      return ReceiptLinkResult(pdfBytes: bytes);
    }
    final text = utf8.decode(bytes, allowMalformed: true).trim();
    final code = ReceiptCodeParser.parse(text);
    if (code != null) return ReceiptLinkResult(code: code);
    if (text.startsWith('<?xml') ||
        RegExp(r'^<(?:\w+:)?Invoice\b').hasMatch(text)) {
      return _decodeUbl(text);
    }
    if (contentType.contains('html') ||
        RegExp(r'^<(?:!doctype|html)', caseSensitive: false).hasMatch(text)) {
      final document = html.parse(text);
      for (final element in document.querySelectorAll(
        'script[type="application/json"]',
      )) {
        final data = ReceiptCodeParser.parse(element.text);
        if (data != null) return ReceiptLinkResult(code: data);
      }
      for (final element in document.querySelectorAll(
        'script, style, nav, noscript',
      )) {
        element.remove();
      }
      // Preserve table rows and block boundaries for the existing OCR parser.
      for (final element in document.querySelectorAll('br')) {
        element.replaceWith(html.parseFragment('\n'));
      }
      for (final element in document.querySelectorAll('td, th, span')) {
        element.nodes.add(dom.Text(' '));
      }
      for (final element in document.querySelectorAll(
        'tr, p, div, section, h1, h2, li',
      )) {
        element.nodes.add(dom.Text('\n'));
      }
      final visible = (document.body?.text ?? '').replaceAll(
        RegExp(r'[ \t\r]+'),
        ' ',
      );
      if (RegExp(
            r'fatura|e-arşiv|e-arsiv',
            caseSensitive: false,
          ).hasMatch(visible) &&
          RegExp(
            r'toplam|ödenecek|odenecek',
            caseSensitive: false,
          ).hasMatch(visible)) {
        return ReceiptLinkResult(text: visible);
      }
    }
    return null;
  }

  static ReceiptLinkResult? _decodeUbl(String text) {
    try {
      // Do not process external entities or DTDs.
      if (text.contains('<!DOCTYPE') || text.contains('<!ENTITY')) return null;
      final root = XmlDocument.parse(text).rootElement;
      if (root.name.local != 'Invoice') return null;
      XmlElement? child(XmlElement? parent, String name) =>
          parent?.childElements.where((e) => e.name.local == name).firstOrNull;
      String? value(XmlElement? parent, String name) =>
          child(parent, name)?.innerText.trim();
      final party = child(child(root, 'AccountingSupplierParty'), 'Party');
      final name =
          value(child(party, 'PartyLegalEntity'), 'RegistrationName') ??
          value(child(party, 'PartyName'), 'Name');
      final tax = party?.descendants
          .whereType<XmlElement>()
          .where(
            (e) =>
                e.name.local == 'ID' &&
                ['VKN', 'TCKN'].contains(e.getAttribute('schemeID')),
          )
          .firstOrNull
          ?.innerText
          .trim();
      final monetary = child(root, 'LegalMonetaryTotal');
      final data = <String, dynamic>{
        'vkntckn': tax,
        'no': value(root, 'ID'),
        'tarih': value(root, 'IssueDate'),
        'senaryo': value(root, 'ProfileID'),
        'tip': value(root, 'InvoiceTypeCode'),
        'parabirimi': value(root, 'DocumentCurrencyCode'),
        'odenecek': value(monetary, 'PayableAmount'),
        'malhizmettoplam': value(monetary, 'LineExtensionAmount'),
        'hesaplanankdv': value(child(root, 'TaxTotal'), 'TaxAmount'),
        'unvan': name,
      };
      final code = ReceiptCodeParser.parse(jsonEncode(data));
      return code == null ? null : ReceiptLinkResult(code: code);
    } on XmlException {
      return null;
    }
  }
}
