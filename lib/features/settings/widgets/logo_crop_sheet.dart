import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';

/// Instagram profil fotoğrafı gibi: görsel kaydırılır, pinch ve kaydırıcıyla
/// büyütülüp küçültülür, daire içine giren kare logo olarak kaydedilir.
class LogoCropSheet extends StatefulWidget {
  final String imagePath;

  const LogoCropSheet({super.key, required this.imagePath});

  static Future<String?> show(String imagePath) async {
    return Get.to<String>(
      () => LogoCropSheet(imagePath: imagePath),
      fullscreenDialog: true,
      transition: Transition.downToUp,
    );
  }

  @override
  State<LogoCropSheet> createState() => _LogoCropSheetState();
}

class _LogoCropSheetState extends State<LogoCropSheet> {
  ui.Image? _image;
  bool _saving = false;
  double _userScale = 1;
  Offset _pan = Offset.zero;
  double _gestureStartScale = 1;

  static const double _minScale = 1;
  static const double _maxScale = 4;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final compressed = await FlutterImageCompress.compressWithFile(
      widget.imagePath,
      minWidth: 2048,
      minHeight: 2048,
      quality: 95,
    );
    final bytes = compressed ?? await File(widget.imagePath).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    if (!mounted) {
      frame.image.dispose();
      return;
    }
    setState(() => _image = frame.image);
  }

  double _cover(ui.Image image, double side) {
    return math.max(side / image.width, side / image.height);
  }

  void _clampPan(ui.Image image, double side) {
    final total = _cover(image, side) * _userScale;
    final limitX = math.max(0.0, (image.width * total - side) / 2);
    final limitY = math.max(0.0, (image.height * total - side) / 2);
    _pan = Offset(_pan.dx.clamp(-limitX, limitX), _pan.dy.clamp(-limitY, limitY));
  }

  void _setScale(double next, ui.Image image, double side) {
    _userScale = next.clamp(_minScale, _maxScale);
    _clampPan(image, side);
    setState(() {});
  }

  Future<void> _save(double side) async {
    final image = _image;
    if (_saving || image == null) return;
    setState(() => _saving = true);
    try {
      final total = _cover(image, side) * _userScale;
      final left = (side - image.width * total) / 2 + _pan.dx;
      final top = (side - image.height * total) / 2 + _pan.dy;
      final src = Rect.fromLTWH(-left / total, -top / total, side / total, side / total);
      const outSize = 768.0;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(image, src, const Rect.fromLTWH(0, 0, outSize, outSize), Paint());
      final picture = recorder.endRecording();
      final shot = await picture.toImage(outSize.toInt(), outSize.toInt());
      final data = await shot.toByteData(format: ui.ImageByteFormat.png);
      shot.dispose();
      if (data == null) return;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/logo_crop_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(data.buffer.asUint8List());
      if (!mounted) return;
      Get.back(result: file.path);
    } catch (_) {
      if (mounted) {
        Get.snackbar('Logo', 'Kırpma kaydedilemedi.', snackPosition: SnackPosition.BOTTOM);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final available = math.max(160.0, constraints.maxHeight - 180);
          final side = math.min(constraints.maxWidth * 0.92, available);
            return Column(
              children: [
                _bar(side),
                const SizedBox(height: 6),
                Text('Kaydır, büyüt veya küçült', style: AppTypography.footnote(color: Colors.white70)),
                Expanded(child: Center(child: _stage(side))),
                _slider(side),
              ],
            );
          },
        ),
      ),
    );
  }
  Widget _bar(double side) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          TextButton(
            onPressed: _saving ? null : () => Get.back(),
            child: Text('Vazgeç', style: AppTypography.body(color: Colors.white)),
          ),
          Expanded(
            child: Text(
              'Logoyu ayarla',
              textAlign: TextAlign.center,
              style: AppTypography.headline(color: Colors.white),
            ),
          ),
          TextButton(
            onPressed: _saving || _image == null ? null : () => _save(side),
            child: _saving
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.darkAccent,
                    ),
                  )
                : Text('Bitti', style: AppTypography.headline(color: AppColors.darkAccent)),
          ),
        ],
      ),
    );
  }

  Widget _picture(ui.Image image, double left, double top, double width, double height) {
    return Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          width: width,
          height: height,
          child: RawImage(image: image, fit: BoxFit.fill),
        ),
      ],
    );
  }

  Widget _stage(double side) {
    final image = _image;
    if (image == null) {
      return const CircularProgressIndicator(color: Colors.white);
    }
    final total = _cover(image, side) * _userScale;
    final left = (side - image.width * total) / 2 + _pan.dx;
    final top = (side - image.height * total) / 2 + _pan.dy;
    Widget picture() => _picture(image, left, top, image.width * total, image.height * total);
    return GestureDetector(
      onScaleStart: (_) => _gestureStartScale = _userScale,
      onScaleUpdate: (details) {
        _userScale = (_gestureStartScale * details.scale).clamp(_minScale, _maxScale);
        _pan += details.focalPointDelta;
        _clampPan(image, side);
        setState(() {});
      },
      child: SizedBox(
        width: side,
        height: side,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipRect(
              child: Opacity(opacity: 0.35, child: SizedBox(width: side, height: side, child: picture())),
            ),
            ClipOval(child: SizedBox(width: side, height: side, child: picture())),
            IgnorePointer(
              child: Container(
                width: side,
                height: side,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _slider(double side) {
    final image = _image;
    final value = ((_userScale - _minScale) / (_maxScale - _minScale)).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 8, 28, 24),
      child: Row(
        children: [
          const Icon(CupertinoIcons.minus, color: Colors.white70, size: 18),
          Expanded(
            child: Slider(
              value: value,
              onChanged: image == null
                  ? null
                  : (next) => _setScale(_minScale + (_maxScale - _minScale) * next, image, side),
              activeColor: Colors.white,
              inactiveColor: Colors.white24,
            ),
          ),
          const Icon(CupertinoIcons.add, color: Colors.white70, size: 18),
        ],
      ),
    );
  }
}

