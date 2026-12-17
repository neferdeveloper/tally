import 'package:flutter/material.dart';

/// Eski lazer kadraj. Canlı overlay [DynamicDocumentOverlay] tarafından
/// karşılanır; sınıf olası dış referansları kırmamak için durur.
@Deprecated('Use DynamicDocumentOverlay')
class ScannerViewfinder extends StatelessWidget {
  final double width;
  final double height;
  final bool isReady;

  const ScannerViewfinder({
    super.key,
    required this.width,
    required this.height,
    this.isReady = false,
  });

  @override
  Widget build(BuildContext context) => SizedBox(width: width, height: height);
}
