import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';

/// Shares the existing camera instead of opening a competing camera session.
class ReceiptBarcodeService {
  final BarcodeScanner _scanner = BarcodeScanner(
    formats: [
      BarcodeFormat.qrCode,
      BarcodeFormat.dataMatrix,
      BarcodeFormat.pdf417,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upca,
      BarcodeFormat.upce,
    ],
  );

  Future<List<String>> fromFile(String path) =>
      _read(InputImage.fromFilePath(path));

  Future<List<String>> fromFrame(CameraImage frame, int rotation) async {
    final input = frameInput(frame, rotation);
    return input == null ? const [] : _read(input);
  }

  Future<List<String>> _read(InputImage image) async {
    final codes = await _scanner.processImage(image);
    return codes
        .map((code) => code.rawValue)
        .whereType<String>()
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList();
  }

  Future<void> close() => _scanner.close();

  /// Packs padded CameraX YUV420 planes as NV21. Simply concatenating planes
  /// produces invalid barcode images on devices with interleaved chroma.
  static InputImage? frameInput(CameraImage frame, int rotation) {
    if (frame.planes.isEmpty) return null;
    if (Platform.isIOS && frame.format.group == ImageFormatGroup.bgra8888) {
      return InputImage.fromBytes(
        bytes: frame.planes.first.bytes,
        metadata: InputImageMetadata(
          size: Size(frame.width.toDouble(), frame.height.toDouble()),
          rotation: InputImageRotation.rotation0deg,
          format: InputImageFormat.bgra8888,
          bytesPerRow: frame.planes.first.bytesPerRow,
        ),
      );
    }
    if (!Platform.isAndroid) return null;
    Uint8List bytes;
    if (frame.format.group == ImageFormatGroup.nv21 &&
        frame.planes.length == 1) {
      bytes = frame.planes.first.bytes;
    } else if (frame.planes.length == 3 &&
        frame.width.isEven &&
        frame.height.isEven) {
      bytes = packNv21(
        width: frame.width,
        height: frame.height,
        planes: frame.planes
            .map(
              (plane) => (
                bytes: plane.bytes,
                rowStride: plane.bytesPerRow,
                pixelStride: plane.bytesPerPixel ?? 1,
              ),
            )
            .toList(),
      );
    } else {
      return null;
    }
    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(frame.width.toDouble(), frame.height.toDouble()),
        rotation:
            InputImageRotationValue.fromRawValue(rotation) ??
            InputImageRotation.rotation0deg,
        format: InputImageFormat.nv21,
        bytesPerRow: frame.width,
      ),
    );
  }

  static Uint8List packNv21({
    required int width,
    required int height,
    required List<({Uint8List bytes, int rowStride, int pixelStride})> planes,
  }) {
    final bytes = Uint8List(width * height * 3 ~/ 2);
    var out = 0;
    final y = planes[0];
    for (var row = 0; row < height; row++) {
      for (var col = 0; col < width; col++) {
        bytes[out++] = y.bytes[row * y.rowStride + col * y.pixelStride];
      }
    }
    final u = planes[1];
    final v = planes[2];
    for (var row = 0; row < height ~/ 2; row++) {
      for (var col = 0; col < width ~/ 2; col++) {
        bytes[out++] = v.bytes[row * v.rowStride + col * v.pixelStride];
        bytes[out++] = u.bytes[row * u.rowStride + col * u.pixelStride];
      }
    }
    return bytes;
  }
}
