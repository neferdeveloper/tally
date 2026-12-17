import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gelir_gider_takip/features/scan/services/receipt_barcode_service.dart';

void main() {
  test('packs strided Y and interleaved UV as NV21 in VU order', () {
    final result = ReceiptBarcodeService.packNv21(
      width: 4,
      height: 2,
      planes: [
        (
          bytes: Uint8List.fromList([1, 2, 3, 4, 99, 99, 5, 6, 7, 8, 99, 99]),
          rowStride: 6,
          pixelStride: 1,
        ),
        (
          bytes: Uint8List.fromList([10, 99, 11, 99]),
          rowStride: 4,
          pixelStride: 2,
        ),
        (
          bytes: Uint8List.fromList([20, 99, 21, 99]),
          rowStride: 4,
          pixelStride: 2,
        ),
      ],
    );
    expect(result, [1, 2, 3, 4, 5, 6, 7, 8, 20, 10, 21, 11]);
  });
}
