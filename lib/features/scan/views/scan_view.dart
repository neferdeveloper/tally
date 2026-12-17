import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:get/get.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdfx/pdfx.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/transaction.dart';
import '../../../data/repositories/logo_repository.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../services/receipt_ai_service.dart';
import '../services/receipt_barcode_service.dart';
import '../services/receipt_link_service.dart';
import '../utils/receipt_code_parser.dart';
import '../utils/document_edge_detector.dart';
import '../utils/ocr_image_prep.dart';
import '../utils/ocr_line_assembler.dart';
import '../utils/ocr_receipt_layout.dart';
import '../utils/receipt_capture_guard.dart';
import '../utils/receipt_identity.dart';
import '../utils/receipt_parser.dart';
import '../utils/receipt_rectifier.dart';
import '../widgets/dynamic_document_overlay.dart';
import '../widgets/receipt_confirmation_sheet.dart';
import '../widgets/scanner_animation_overlay.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../transactions/widgets/transaction_feedback.dart';

/// Canli belge algilamali fis/fatura tarayici ekrani.
class ScanView extends StatefulWidget {
  const ScanView({super.key});

  static String codeHint(List<String> codes) {
    final invoices = codes
        .map(ReceiptCodeParser.parse)
        .whereType<ReceiptCodeData>()
        .toList();
    if (invoices.length > 1) {
      return 'Birden fazla QR var. Tek faturayı kadraja al.';
    }
    if (invoices.isNotEmpty) {
      final invoice = invoices.first;
      if (!invoice.isSale) {
        return 'QR bir satış faturası değil. Belgeyi kontrol et.';
      }
      if (!invoice.isTry) {
        return 'QR para birimi ${invoice.currency}. TL tutarını elle gir.';
      }
      if (invoice.amount != null) {
        return 'Fatura QR · ${CurrencyFormatter.format(invoice.amount!)}\nKarşılaştırmak için faturanın tamamını çek';
      }
      return 'Fatura QR algılandı · Tutar için belgenin tamamını çek';
    }
    return codes.any((value) => ReceiptCodeParser.invoiceLink(value) != null)
        ? 'QR bağlantısı algılandı · Çekince kaynağı seçebilirsin'
        : 'Barkod okundu · Tutar için fişin tamamını çek';
  }

  /// İkinci deneme daha net görünse bile çelişen tutarlar onay ister.
  static ParsedReceipt reconcileReads(
    ParsedReceipt first,
    ParsedReceipt second,
  ) {
    final a = first.totalAmount;
    final b = second.totalAmount;
    if (first.rawText.trim().isEmpty && a == null) return second;
    if (b == null && a != null) return first;
    final better =
        (a == null && b != null) ||
        second.parseConfidence > first.parseConfidence + 0.05;
    final best = better ? second : first;
    if (a == null || b == null) return best;
    final choices = ParsedReceipt.distinctTotals([
      ...first.readings('İlk okuma'),
      ...second.readings('İkinci okuma'),
    ]);
    if (choices.length < 2) return best;
    return best.copyWith(
      totalChoices: choices,
      parseConfidence: math.min(best.parseConfidence, 0.44),
      warnings: [
        ...best.warnings.where(
          (w) => !w.startsWith('Belgede farklı toplamlar'),
        ),
        choices.length == 2
            ? 'İki farklı tutar okundu. Belgedeki ödenecek toplamı kontrol et.'
            : 'Farklı tutarlar okundu. Belgedeki ödenecek toplamı kontrol et.',
      ],
    );
  }

  @override
  State<ScanView> createState() => _ScanViewState();
}

class _ScanViewState extends State<ScanView> with WidgetsBindingObserver {
  CameraController? _cameraController;
  bool _isCameraInitialized = false;
  bool _isCameraUnavailable = false;
  bool _isProcessing = false;
  bool _isFlashOn = false;
  bool _isFlashSupported = false;
  bool _isStreaming = false;
  final _clock = Stopwatch()..start();
  final _previewKey = GlobalKey();
  final _guard = ReceiptCaptureGuard();
  Timer? _frameExpiry;
  Timer? _focusExpiry;
  Offset? _focusPoint;
  int _streamEpoch = 0;
  Future<void> _streamTransition = Future.value();
  int _lastDetectTime = -130;
  int _lastCodeTime = -800;
  String? _codeHint;
  int _codeHintTime = 0;
  Future<void>? _codeTask;
  Future<void>? _imageTask;
  bool _isDisposed = false;
  bool _externalFlow = false;
  bool _foreground = true;
  ScanStage _stage = ScanStage.prepare;
  bool? _autoOverride;

  bool get _busy =>
      _isDisposed || !_foreground || _externalFlow || _isProcessing;
  bool get _ready => _frameStatus == ReceiptFrameStatus.ready;

  void _resumeScanner({bool retake = false}) {
    if (!mounted || _isDisposed) return;
    _cancelAutoCapture();
    setState(() {
      _externalFlow = false;
      _isProcessing = false;
      _processingImage = null;
      _stage = ScanStage.prepare;
      _codeHint = null;
      _detectedDocument = null;
      // Yeniden çekimde aynı belge hemen tekrar fotoğraflanmasın.
      if (retake) _autoOverride = false;
    });
    unawaited(_startRealtimeStream());
  }

  final ReceiptBarcodeService _barcodes = ReceiptBarcodeService();
  String _processingText = '';
  File? _processingImage;

  final DocumentEdgeDetector _edgeDetector = DocumentEdgeDetector();
  DetectedDocument? _detectedDocument;
  ReceiptFrameStatus _frameStatus = ReceiptFrameStatus.searching;

  final TextRecognizer _textRecognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );
  final ImagePicker _picker = ImagePicker();
  DocumentScanner? _documentScanner;

  bool get _autoCaptureEnabled {
    if (_autoOverride case final value?) return value;
    if (!Get.isRegistered<SettingsController>()) return true;
    return Get.find<SettingsController>().autoCapture.value;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  void _cancelAutoCapture() {
    _frameExpiry?.cancel();
    _guard.reset();
    _edgeDetector.reset();
    _detectedDocument = null;
    _frameStatus = ReceiptFrameStatus.searching;
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _cancelAutoCapture();
    unawaited(_disposeResources());
    super.dispose();
  }

  Future<void> _disposeResources() async {
    await _stopRealtimeStream();
    await _codeTask;
    await _imageTask;
    for (final close in <Future<void> Function()>[
      if (_cameraController != null) _cameraController!.dispose,
      _barcodes.close,
      _textRecognizer.close,
      if (_documentScanner != null) _documentScanner!.close,
    ]) {
      try {
        await close();
      } on PlatformException {
        // Bir eklenti kapatılmazsa diğer kaynaklar yine serbest bırakılsın.
      } on MissingPluginException {
        // Kamerası veya metin okuyucusu olmayan platform.
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      unawaited(_stopRealtimeStream());
    } else if (!_busy) {
      unawaited(_startRealtimeStream());
    }
  }

  int get _rotationDegrees {
    final controller = _cameraController;
    if (controller == null) return 90;
    final device = switch (controller.value.deviceOrientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    final sensor = controller.description.sensorOrientation;
    final front =
        controller.description.lensDirection == CameraLensDirection.front;
    return (sensor + (front ? device : -device) + 360) % 360;
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) {
        if (mounted) setState(() => _isCameraUnavailable = true);
        return;
      }

      final backCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      _cameraController = CameraController(
        backCamera,
        ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup: Platform.isIOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.yuv420,
      );

      await _cameraController!.initialize();
      if (!mounted) return;
      try {
        await _cameraController!.setFocusMode(FocusMode.auto);
        await _cameraController!.setExposureMode(ExposureMode.auto);
      } on CameraException {
        // Some fixed-focus cameras do not expose these controls.
      }
      if (!mounted) return;
      setState(() {
        _isCameraInitialized = true;
        _isCameraUnavailable = false;
      });

      try {
        await _cameraController!.setFlashMode(FlashMode.off);
        if (mounted) setState(() => _isFlashSupported = true);
      } catch (_) {
        if (mounted) setState(() => _isFlashSupported = false);
      }
      unawaited(_startRealtimeStream());
    } catch (e) {
      debugPrint('Kamera baslatma hatasi: $e');
      if (mounted) setState(() => _isCameraUnavailable = true);
    }
  }

  // Start / stop may overlap during camera permission dialogs or a quick
  // background/resume. Serialise native calls; invalidate old callbacks now.
  Future<void> _startRealtimeStream() {
    final controller = _cameraController;
    if (!mounted ||
        _busy ||
        !_isCameraInitialized ||
        controller == null ||
        !controller.value.isInitialized ||
        _isStreaming) {
      return _streamTransition;
    }
    final epoch = ++_streamEpoch;
    _isStreaming = true;
    return _streamTransition = _streamTransition.then((_) async {
      if (!mounted || _busy || epoch != _streamEpoch) return;
      try {
        await controller.startImageStream((image) {
          if (_busy || !mounted || !_isStreaming || epoch != _streamEpoch) {
            return;
          }
          final viewport = _previewKey.currentContext?.size;
          if (viewport == null || viewport.isEmpty) return;
          final now = _clock.elapsedMilliseconds;
          if (now - _lastDetectTime < 130) return;
          _lastDetectTime = now;
          _detectFrame(image, viewport, now, epoch);
        });
      } catch (error) {
        debugPrint('Image stream hatası: $error');
        if (!mounted || epoch != _streamEpoch) return;
        _isStreaming = false;
        _autoOverride = false;
        _cancelAutoCapture();
      }
      if (mounted && epoch == _streamEpoch) setState(() {});
    });
  }

  void _detectFrame(CameraImage image, Size viewport, int now, int epoch) {
    final rotation = _rotationDegrees;
    DetectedDocument? doc;
    try {
      doc = _edgeDetector.detect(
        image,
        viewport,
        rotationDegrees: rotation,
        mirror:
            _cameraController?.description.lensDirection ==
            CameraLensDirection.front,
      );
    } catch (error) {
      _edgeDetector.reset();
      debugPrint('Belge çerçevesi: $error');
    }
    // The timeout only clears stale UI. A timer never triggers a photo.
    _frameExpiry?.cancel();
    if (doc != null) {
      _frameExpiry = Timer(
        const Duration(milliseconds: ReceiptCaptureGuard.maxGapMs),
        () {
          if (mounted && epoch == _streamEpoch) setState(_cancelAutoCapture);
        },
      );
    }
    final status = ReceiptFrameStatus.of(doc, viewport: viewport);
    final trigger = _guard.submit(
      status,
      now,
      enabled: _autoCaptureEnabled && _focusPoint == null,
    );
    setState(() {
      _detectedDocument = doc;
      _frameStatus = status;
    });
    if (trigger) {
      unawaited(_captureAndProcess(autoFrameAt: now));
      return;
    }

    // ML Kit can take longer than the shutter dwell time. Only one barcode
    // job runs at a time and it never stalls the live edge detector.
    if (_codeTask == null && now - _lastCodeTime >= 800) {
      _lastCodeTime = now;
      _codeTask = _readLiveCodes(
        image,
        rotation,
        epoch,
      ).whenComplete(() => _codeTask = null);
    }
  }

  Future<void> _readLiveCodes(
    CameraImage image,
    int rotation,
    int epoch,
  ) async {
    try {
      final codes = await _barcodes.fromFrame(image, rotation);
      if (!mounted || _busy || !_isStreaming || epoch != _streamEpoch) return;
      final now = _clock.elapsedMilliseconds;
      if (codes.isNotEmpty) {
        final hint = ScanView.codeHint(codes.toSet().toList());
        _codeHintTime = now;
        if (hint != _codeHint) {
          if (_codeHint == null) HapticFeedback.selectionClick().ignore();
          setState(() => _codeHint = hint);
        }
      } else if (_codeHint != null && now - _codeHintTime > 2400) {
        setState(() => _codeHint = null);
      }
    } catch (error) {
      debugPrint('Canlı barkod: $error');
    }
  }

  Future<void> _stopRealtimeStream() {
    _cancelAutoCapture();
    _focusExpiry?.cancel();
    _focusPoint = null;
    _codeHint = null;
    ++_streamEpoch;
    if (!_isStreaming) return _streamTransition;
    _isStreaming = false;
    final controller = _cameraController;
    return _streamTransition = _streamTransition.then((_) async {
      if (controller == null || !controller.value.isStreamingImages) return;
      try {
        await controller.stopImageStream();
      } catch (error) {
        debugPrint('Image stream durdurma hatası: $error');
      }
    });
  }

  Future<void> _focusAt(Offset point) async {
    final controller = _cameraController;
    if (_busy || controller == null || !controller.value.focusPointSupported) {
      return;
    }
    _focusExpiry?.cancel();
    setState(() {
      _cancelAutoCapture();
      _focusPoint = point;
    });
    _focusExpiry = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _focusPoint = null);
    });
    try {
      await controller.setFocusPoint(point);
    } catch (error) {
      // Manual capture and the camera's continuous autofocus still work.
      debugPrint('Odak noktası değiştirilemedi: $error');
    }
  }

  Future<void> _toggleFlash() async {
    if (_busy ||
        _cameraController == null ||
        !_cameraController!.value.isInitialized) {
      return;
    }
    setState(_cancelAutoCapture);
    try {
      if (_isFlashOn) {
        await _cameraController!.setFlashMode(FlashMode.off);
        if (mounted) setState(() => _isFlashOn = false);
      } else {
        await _cameraController!.setFlashMode(FlashMode.torch);
        if (mounted) setState(() => _isFlashOn = true);
      }
    } catch (e) {
      debugPrint('Flas hatasi: $e');
      if (mounted) setState(() => _isFlashSupported = false);
    }
  }

  Future<void> _captureAndProcess({int? autoFrameAt}) async {
    if (_busy) return;
    final auto = autoFrameAt != null;
    if (auto && (!_isStreaming || !_autoCaptureEnabled || !_ready)) return;
    _cancelAutoCapture();

    try {
      setState(() {
        _isProcessing = true;
        _processingImage = null;
        _stage = ScanStage.prepare;
        _processingText = auto
            ? 'Belge algılandı, sabit tut…'
            : 'Fotoğraf çekiliyor…';
      });

      final stopped = _stopRealtimeStream();
      final epoch = _streamEpoch;
      await stopped;
      if (!mounted) return;
      if (!_foreground ||
          epoch != _streamEpoch ||
          (auto &&
              _clock.elapsedMilliseconds - autoFrameAt >
                  ReceiptCaptureGuard.maxGapMs)) {
        _resumeScanner();
        return;
      }
      String? imagePath;
      if (_cameraController != null && _cameraController!.value.isInitialized) {
        try {
          imagePath = (await _cameraController!.takePicture()).path;
        } catch (camErr) {
          debugPrint(
            'takePicture hatasi ($camErr), sistem kamerasina geciliyor.',
          );
          imagePath = (await _picker.pickImage(
            source: ImageSource.camera,
            imageQuality: 95,
          ))?.path;
        }
      } else {
        imagePath = (await _picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 95,
        ))?.path;
      }

      if (imagePath != null && mounted) {
        HapticFeedback.mediumImpact().ignore();
        await _processImage(imagePath, isAlreadyProcessing: true);
      } else if (mounted) {
        _resumeScanner();
      }
    } catch (e) {
      debugPrint('Çekim hatası: $e');
      if (mounted) {
        await _showError(
          'Görüntü yakalanamadı',
          'Kamerayı tekrar dene veya galeriden net bir fiş fotoğrafı seç.',
        );
      }
    }
  }

  Future<void> _scanWithDocumentScanner() async {
    if (_busy) return;
    _externalFlow = true;
    try {
      await _stopRealtimeStream();
      if (!mounted) return;
      HapticFeedback.mediumImpact();

      await _documentScanner?.close();
      _documentScanner = DocumentScanner(
        options: DocumentScannerOptions(
          pageLimit: 1,
          mode: ScannerMode.full,
          isGalleryImport: true,
          documentFormats: {DocumentFormat.jpeg},
        ),
      );

      final images = (await _documentScanner!.scanDocument()).images;
      _externalFlow = false;
      if (images == null || images.isEmpty) {
        _startRealtimeStream();
        return;
      }

      var path = images.first;
      if (path.startsWith('file://')) path = Uri.parse(path).toFilePath();
      if (mounted) await _processImage(path);
    } catch (e) {
      _externalFlow = false;
      debugPrint('Document scanner hatasi: $e');
      if (mounted) {
        if (e is PlatformException &&
            (e.code.toLowerCase().contains('cancel') ||
                (e.message?.toLowerCase().contains('cancel') ?? false))) {
          _resumeScanner();
          return;
        }
        await _showError(
          'Belge tarayıcı açılamadı',
          'Bu cihazda kenar kırpma yok. Deklanşörle çek veya galeriden seç.',
        );
      }
    }
  }

  Future<void> _pickFromGallery() async {
    if (_busy) return;
    _externalFlow = true;
    try {
      await _stopRealtimeStream();
      if (!mounted) return;
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 95,
      );
      _externalFlow = false;
      if (file != null) {
        await _processImage(file.path);
      } else {
        _startRealtimeStream();
      }
    } catch (e) {
      _externalFlow = false;
      await _showError(
        'Görsel seçilemedi',
        'Galeriden başka bir fotoğraf dene.',
      );
    }
  }

  Future<void> _pickPdfFile() async {
    if (_busy) return;
    _externalFlow = true;
    try {
      await _stopRealtimeStream();
      if (!mounted) return;
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      final path = result?.files.single.path;
      _externalFlow = false;
      if (!mounted) return;
      if (path != null) {
        await _processPdf(path);
      } else {
        _startRealtimeStream();
      }
    } catch (e) {
      _externalFlow = false;
      await _showError(
        'PDF seçilemedi',
        'Dosyayı tekrar seç veya görsel olarak yükle.',
      );
    }
  }

  Future<int?> _choosePdfPage(int count) async {
    if (!mounted) return null;
    return showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('Hangi sayfayı tarayalım?'),
              subtitle: Text('Ödenecek tutarın bulunduğu sayfayı seç.'),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: count,
                itemBuilder: (context, i) => ListTile(
                  leading: const Icon(CupertinoIcons.doc_text),
                  title: Text('Sayfa ${i + 1}'),
                  trailing: const Icon(CupertinoIcons.chevron_right, size: 16),
                  onTap: () => Navigator.of(sheet).pop(i + 1),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<File> _renderPdf(String pdfPath, {bool choosePage = false}) async {
    final document = await PdfDocument.openFile(pdfPath);
    try {
      final pageNumber = choosePage && document.pagesCount > 1
          ? await _choosePdfPage(document.pagesCount)
          : 1;
      if (pageNumber == null) throw const _PageSelectionCancelled();
      final page = await document.getPage(pageNumber);
      try {
        final scale = math.min(3.0, 3200.0 / math.max(page.width, page.height));
        final pageImage = await page.render(
          width: page.width * scale,
          height: page.height * scale,
          format: PdfPageImageFormat.jpeg,
        );
        if (pageImage == null) throw const FormatException('empty-pdf');
        final temp = await getTemporaryDirectory();
        return await File(
          '${temp.path}/${const Uuid().v4()}.jpg',
        ).writeAsBytes(pageImage.bytes);
      } finally {
        await page.close();
      }
    } finally {
      await document.close();
    }
  }

  Future<void> _processPdf(String pdfPath) async {
    setState(() {
      _isProcessing = true;
      _stage = ScanStage.prepare;
      _processingImage = null;
      _processingText = 'PDF sayfası hazırlanıyor…';
    });

    File? tempFile;
    try {
      tempFile = await _renderPdf(pdfPath, choosePage: true);
      if (!mounted) return;
      await _processImage(tempFile.path, isAlreadyProcessing: true);
    } on _PageSelectionCancelled {
      _resumeScanner();
    } catch (e) {
      await _showError(
        'PDF okunamadı',
        'Dosyayı kontrol et veya belgenin net bir fotoğrafını seç.',
      );
    } finally {
      await _removeTemporary(tempFile);
    }
  }

  Future<void> _processImage(String path, {bool isAlreadyProcessing = false}) {
    if (!mounted) return Future.value();
    return _imageTask = _analyzeImage(
      path,
      isAlreadyProcessing: isAlreadyProcessing,
    );
  }

  Future<void> _analyzeImage(
    String path, {
    bool isAlreadyProcessing = false,
  }) async {
    if (!isAlreadyProcessing && _isProcessing) return;
    setState(() {
      _isProcessing = true;
      _stage = ScanStage.prepare;
      _processingText = 'Görüntü netleştiriliyor…';
      _processingImage = File(path);
    });
    final temporary = <File>[];
    try {
      final preparedPath = await OcrImagePrep.prepare(path);
      if (preparedPath != path) temporary.add(File(preparedPath));
      if (!mounted) return;
      setState(() => _processingText = 'Perspektif düzeltiliyor…');

      // Fişi dört köşesinden düzleştir. Başarısız olursa (belge bulunamadı,
      // görüntü bozuk) OCR hazırlanmış orijinalle devam eder.
      RectifiedReceipt? rectified;
      try {
        rectified = await ReceiptRectifier.rectify(path);
      } catch (error) {
        debugPrint('Perspektif düzeltme atlandı: $error');
      }
      final ocrPath = rectified?.path ?? preparedPath;
      final rectifiedFile = rectified == null ? null : File(rectified.path);
      if (rectifiedFile != null && rectifiedFile.path != path) {
        temporary.add(rectifiedFile);
      }
      if (!mounted) return;
      setState(() {
        _stage = ScanStage.read;
        _processingImage = rectifiedFile ?? File(ocrPath);
        _processingText = 'Yazılar okunuyor…';
      });

      // Decode the original high-resolution image before JPEG preparation can
      // lose the small modules of a dense invoice QR.
      List<String> codes = const [];
      try {
        await _codeTask;
        if (!mounted) return;
        codes = await _barcodes.fromFile(path);
      } catch (error) {
        debugPrint('Barkod okunamadı, OCR ile devam: $error');
      }
      final localCodes = codes
          .map(ReceiptCodeParser.parse)
          .whereType<ReceiptCodeData>()
          .toList();
      final identities = localCodes
          .map((code) => '${code.taxNumber}/${code.invoiceNumber}')
          .toSet();
      ReceiptCodeData? code = identities.length == 1 ? localCodes.first : null;
      String? onlineText;
      String? codeNote = identities.length > 1
          ? 'Fotoğrafta birden fazla fatura QR kodu var; tek belgeyle tekrar deneyin.'
          : null;
      File? downloadedPdf;
      File? downloadedImage;
      if (code == null && identities.isEmpty) {
        final links = codes
            .map(ReceiptCodeParser.invoiceLink)
            .whereType<Uri>()
            .toSet();
        if (links.length == 1 && await _mayReadLink(links.first)) {
          if (!mounted) return;
          setState(
            () => _processingText = 'QR bağlantısındaki fatura okunuyor…',
          );
          final service = ReceiptLinkService();
          try {
            final online = await service.read(links.first);
            code = online?.code;
            onlineText = online?.text;
            if (online?.pdfBytes != null) {
              final temp = await getTemporaryDirectory();
              downloadedPdf = File(
                '${temp.path}/invoice_${const Uuid().v4()}.pdf',
              );
              temporary.add(downloadedPdf);
              await downloadedPdf.writeAsBytes(online!.pdfBytes!);
              downloadedImage = await _renderPdf(downloadedPdf.path);
              temporary.add(downloadedImage);
            }
            if (online == null) {
              codeNote =
                  'QR bağlantısı doğrudan okunamadı; fotoğraftaki bilgiler kullanıldı.';
            }
          } catch (_) {
            codeNote =
                'QR bağlantısına erişilemedi. İnternet veya giriş gerekebilir; fotoğraf okundu.';
          } finally {
            service.close();
          }
        } else if (codes.isNotEmpty && links.length != 1) {
          codeNote =
              'Kod okundu; fatura tutarı içermiyor. Fotoğraftaki bilgiler kullanıldı.';
        }
      }
      if (!mounted) return;
      String sourceText = '';
      OcrReceiptLayout? layout;
      try {
        final recognizedText = await _textRecognizer.processImage(
          InputImage.fromFilePath(ocrPath),
        );
        // Kelime kutuları varsa ad/tutar sütunları geometriyle eşleşir.
        layout = OcrReceiptLayout.fromRecognizedText(recognizedText);
        final assembled = OcrLineAssembler.fromRecognizedText(recognizedText);
        sourceText =
            layout?.text ??
            (assembled.trim().isEmpty ? recognizedText.text : assembled);
        if (downloadedImage != null) {
          final remote = await _textRecognizer.processImage(
            InputImage.fromFilePath(downloadedImage.path),
          );
          onlineText = OcrLineAssembler.fromRecognizedText(remote);
        }
      } catch (error) {
        // Yerel metin okuyucu başarısızsa ikinci geçiş veya elle giriş mümkün.
        debugPrint('İlk OCR geçişi tamamlanamadı.');
      }
      if (!mounted) return;
      var parsed = sourceText.trim().isEmpty
          ? const ParsedReceipt(rawText: '', parseConfidence: 0)
          : ReceiptParser.parse(sourceText, layout: layout);

      // Barkod kimliği: fiş numarası boşsa doldur; ürün barkodu yok sayılır.
      final identity = ReceiptIdentityResolver.resolve(codes);
      // Düşük güvenli ilk geçişte kontrast + yön düzeltmeli ikinci OCR.
      // Yalnızca gerçekten zayıf sonuçlarda çalışır; normal akışı yavaşlatmaz.
      if (parsed.totalAmount == null || parsed.parseConfidence < 0.45) {
        if (mounted) {
          setState(() => _processingText = 'Fiş ikinci geçişte okunuyor...');
        }
        final recoveryPath = await OcrImagePrep.prepareRecovery(preparedPath);
        if (recoveryPath != null) {
          if (recoveryPath != path) temporary.add(File(recoveryPath));
          if (!mounted) return;
          try {
            final recovery = await _textRecognizer.processImage(
              InputImage.fromFilePath(recoveryPath),
            );
            final recoveryText = OcrLineAssembler.fromRecognizedText(recovery);
            if (recoveryText.trim().isNotEmpty) {
              final recoveryParsed = ReceiptParser.parse(recoveryText);
              parsed = ScanView.reconcileReads(parsed, recoveryParsed);
            }
          } catch (error) {
            debugPrint('İkinci OCR geçişi başarısız: $error');
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _stage = ScanStage.review;
        _processingText = 'Tutar, tarih ve firma karşılaştırılıyor…';
      });
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      if (onlineText != null && onlineText.trim().isNotEmpty) {
        final onlineParsed = ReceiptParser.parse(onlineText);
        // Only replace photo OCR if the linked page really contains a receipt.
        final differentIssuer =
            parsed.taxNumber != null &&
            onlineParsed.taxNumber != null &&
            parsed.taxNumber != onlineParsed.taxNumber;
        final differentInvoice =
            parsed.receiptNumber?.length == 16 &&
            onlineParsed.receiptNumber?.length == 16 &&
            parsed.receiptNumber != onlineParsed.receiptNumber;
        if (differentIssuer || differentInvoice) {
          codeNote =
              'QR bağlantısındaki belge fotoğrafla eşleşmiyor; fotoğraftaki bilgiler korundu.';
        } else if (onlineParsed.totalAmount != null &&
            onlineParsed.date != null) {
          final offline = parsed;
          final offlineTotal = offline.totalAmount;
          parsed = onlineParsed;
          if (offlineTotal != null &&
              (offlineTotal - onlineParsed.totalAmount!).abs() >= 0.005) {
            parsed = parsed.copyWith(
              totalChoices: ParsedReceipt.distinctTotals([
                ...offline.readings('Fotoğraf'),
                ...onlineParsed.readings('Bağlantı'),
              ]),
              parseConfidence: math.min(parsed.parseConfidence, 0.44),
              warnings: [
                ...parsed.warnings,
                'Fotoğraf ile bağlantıdaki toplam farklı. Belgedeki ödenecek tutarı kontrol et.',
              ],
            );
          }
        } else {
          codeNote =
              'Bağlantıda okunabilir fatura bulunamadı; fotoğraftaki bilgiler kullanıldı.';
        }
      }
      if (code != null) {
        parsed = code.merge(parsed);
      }
      if (identity.receiptNumber != null && parsed.receiptNumber == null) {
        parsed = parsed.copyWith(receiptNumber: identity.receiptNumber);
      }
      if (parsed.rawText.trim().isEmpty && parsed.totalAmount == null) {
        parsed = parsed.withWarnings([
          ...parsed.warnings,
          'Belge okunamadı. Tutarı ve firmayı elle gir veya ışığı düzeltip yeniden tara.',
        ]);
      }
      if (codeNote != null) {
        parsed = parsed.withWarnings([...parsed.warnings, codeNote]);
      }

      // Aynı fiş daha önce kaydedilmiş mi? (barkod no veya satıcı+tutar+gün)
      ReceiptDuplicateFinder? duplicates;
      try {
        if (Get.isRegistered<TransactionRepository>()) {
          duplicates = ReceiptDuplicateFinder(
            Get.find<TransactionRepository>().box.values,
            parsed.receiptNumber ?? identity.receiptNumber,
          );
        }
      } catch (error) {
        debugPrint('Mükerrer kontrolü atlandı: $error');
      }

      // "AI ile düzelt" yalnızca ayar + anahtar varsa sunulur. Görüntü,
      // kullanıcı butona bastığında tek seferlik olarak okunur.
      Future<AiSuggestion> Function()? aiFix;
      final settings = Get.isRegistered<SettingsController>()
          ? Get.find<SettingsController>()
          : null;
      if (settings != null && settings.aiFixAvailable) {
        final aiSource = rectified?.path ?? path;
        final snapshot = parsed;
        aiFix = () async {
          final bytes = await File(aiSource).readAsBytes();
          return ReceiptAiService.suggest(
            imageBytes: bytes,
            current: snapshot,
            apiKey: settings.aiApiKey.value,
          );
        };
      }

      if (!mounted) return;
      setState(() {
        _externalFlow = true;
        _isProcessing = false;
        _processingImage = null;
      });
      HapticFeedback.selectionClick();
      await _confirmAndSave(
        parsed,
        File(path),
        rectified: rectifiedFile,
        duplicates: duplicates,
        onAiFix: aiFix,
      );
    } catch (_) {
      await _showError(
        'Belge okunamadı',
        'Dört köşe de görünecek şekilde tekrar çek veya galeriden bir fotoğraf seç.',
      );
    } finally {
      for (final file in temporary) {
        await _removeTemporary(file);
      }
    }
  }

  Future<void> _removeTemporary(File? file) async {
    if (file == null) return;
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Temizlik hatası tamamlanmış kaydı başarısız göstermemeli.
    }
  }

  Future<bool> _mayReadLink(Uri uri) async {
    if (!mounted) return false;
    final allow = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('Fatura bağlantısı bulundu'),
        content: Text(
          'Faturayı ${uri.host} üzerinden okumak ister misin? '
          'Fotoğrafın gönderilmez. İnternet kullanmadan da devam edebilirsin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Fotoğraftan oku'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Bağlantıdan oku'),
          ),
        ],
      ),
    );
    return allow == true;
  }

  Future<void> _showError(String title, String message) async {
    if (!mounted) return;
    _externalFlow = true;
    _cancelAutoCapture();
    final gallery = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppColors.scannerSurface,
          surfaceTintColor: Colors.transparent,
          title: Row(
            children: [
              const Icon(
                CupertinoIcons.exclamationmark_circle,
                color: AppColors.scannerDanger,
                size: 22,
              ),
              const SizedBox(width: AppColors.minTouchSpacing),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.headline(
                    color: AppColors.scannerOnSurface,
                  ),
                ),
              ),
            ],
          ),
          content: Semantics(
            liveRegion: true,
            label: '$title. $message',
            child: Text(
              message,
              style: AppTypography.callout(color: AppColors.scannerMuted),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.scannerMuted,
              ),
              child: const Text('Galeriden seç'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              style: TextButton.styleFrom(
                minimumSize: const Size(
                  AppColors.minTouchTarget,
                  AppColors.minTouchTarget,
                ),
                foregroundColor: AppColors.scannerAccent,
              ),
              child: const Text('Yeniden tara'),
            ),
          ],
        );
      },
    );
    if (!mounted) return;
    _resumeScanner(retake: true);
    if (gallery == true) await _pickFromGallery();
  }

  Future<void> _confirmAndSave(
    ParsedReceipt receipt,
    File imageFile, {
    File? rectified,
    ReceiptDuplicateFinder? duplicates,
    Future<AiSuggestion> Function()? onAiFix,
  }) async {
    final transactionId = const Uuid().v4();
    final result = await ReceiptConfirmationSheet.show(
      context,
      receipt: receipt,
      imageFile: imageFile,
      rectifiedImage: rectified,
      duplicates: duplicates,
      onAiFix: onAiFix,
      onSave: (data) => _saveReceipt(
        data,
        transactionId: transactionId,
        image: rectified ?? imageFile,
        rawText:
            receipt.receiptNumber != null &&
                !receipt.rawText.contains(receipt.receiptNumber!)
            ? '${receipt.rawText}\n[Belge No] ${receipt.receiptNumber}'
            : receipt.rawText,
      ),
    );
    if (!mounted) return;
    if (result == null) {
      _resumeScanner(retake: true);
      return;
    }

    showTransactionFeedback(
      context,
      'Gider kaydedildi.',
      aboveNavigation: true,
      amount: result.amount,
      detail: result.companyName,
    );
    Get.back(result: true);
  }

  Future<String?> _saveReceipt(
    ReceiptConfirmationResult result, {
    required String transactionId,
    required File image,
    required String rawText,
  }) async {
    final repository = Get.find<TransactionRepository>();
    final companyName = result.companyName;
    String? logoPath;
    if (Get.isRegistered<LogoRepository>() &&
        companyName != null &&
        companyName.isNotEmpty) {
      try {
        logoPath = await Get.find<LogoRepository>()
            .getOrDownloadLogo(companyName)
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        // Logo alınamadığında harcama yine kaydedilebilir.
      }
    }

    File? copy;
    if (result.saveImage) {
      try {
        final appDir = await getApplicationDocumentsDirectory();
        copy = File('${appDir.path}/receipts_${const Uuid().v4()}.jpg');
        final compressed = await FlutterImageCompress.compressAndGetFile(
          image.absolute.path,
          copy.path,
          quality: 60,
        );
        if (compressed == null || await copy.length() == 0) {
          throw const FormatException('empty-image');
        }
      } catch (_) {
        await _removeTemporary(copy);
        return 'Görsel saklanamadı. Tekrar dene veya “Fiş görselini kaydet” seçeneğini kapat.';
      }
    }

    try {
      await repository.add(
        Transaction(
          id: transactionId,
          amount: result.amount,
          title: result.title,
          categoryId: result.categoryId,
          date: result.date,
          type: TransactionType.expense,
          companyName: companyName,
          logoLocalPath: logoPath,
          rawOcrText: rawText,
          receiptLocalPath: copy?.path,
        ),
      );
      return null;
    } catch (_) {
      await _removeTemporary(copy);
      return 'Harcama kaydedilemedi. Bilgilerin burada, tekrar dene.';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isProcessing) {
      return Scaffold(
        backgroundColor: AppColors.scannerBackdrop,
        body: ScannerAnimationOverlay(
          isScanning: true,
          stage: _stage,
          scanningText: _processingText,
          child: _processingImage == null
              ? const SizedBox.expand()
              : Image.file(
                  _processingImage!,
                  cacheWidth: 960,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const SizedBox.expand(),
                ),
        ),
      );
    }

    final controller = _cameraController;
    final live = _isCameraInitialized && controller != null;

    return Scaffold(
      backgroundColor: AppColors.scannerBackdrop,
      body: !live
          ? Stack(
              fit: StackFit.expand,
              children: [
                _buildCameraPlaceholder(context),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(bottom: false, child: _buildTopBar(context)),
                ),
              ],
            )
          : SafeArea(
              child: Column(
                children: [
                  _buildTopBar(context),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, constraints) {
                        final preview = Expanded(
                          child: _buildPreview(controller),
                        );
                        final controls = Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_isStreaming) _buildModeToggle(),
                            _buildBottomBar(context, _ready),
                          ],
                        );
                        // Landscape: don't squash a whole portrait receipt between
                        // the top bar and the shutter.
                        if (constraints.maxWidth >= 500 &&
                            constraints.maxHeight < 420) {
                          return Row(
                            children: [
                              preview,
                              SizedBox(
                                width: 252,
                                child: SingleChildScrollView(child: controls),
                              ),
                            ],
                          );
                        }
                        return Column(children: [preview, controls]);
                      },
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildPreview(CameraController controller) {
    // Let CameraPreview preserve the entire sensor aspect ratio. Measuring
    // its actual child (not the screen) keeps the frame, tap-to-focus and
    // visible-corner checks aligned and never hides edges under the controls.
    return Center(
      child: CameraPreview(
        controller,
        child: LayoutBuilder(
          builder: (_, constraints) {
            final size = constraints.biggest;
            final width = math.min(size.width * .76, size.height * .46);
            final fallback = Rect.fromCenter(
              center: Offset(size.width / 2, size.height * .54),
              width: width,
              height: width * 1.6,
            );
            final focus = _focusPoint;
            final canFocus = controller.value.focusPointSupported;
            return Stack(
              key: _previewKey,
              fit: StackFit.expand,
              children: [
                DynamicDocumentOverlay(
                  detectedDocument: _detectedDocument,
                  frameStatus: _frameStatus,
                  fallbackFrame: fallback,
                  autoCaptureEnabled: _autoCaptureEnabled,
                  liveDetection: _isStreaming,
                  canFocus: canFocus,
                  isProcessing: _isProcessing,
                ),
                if (_codeHint != null)
                  Positioned(
                    bottom: 8,
                    left: 8,
                    right: 8,
                    child: Semantics(
                      liveRegion: true,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.scannerSurface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          _codeHint!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppTypography.footnote(
                            color: AppColors.scannerOnSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (focus != null)
                  Positioned(
                    left: focus.dx * size.width - 22,
                    top: focus.dy * size.height - 22,
                    child: const Icon(
                      Icons.center_focus_strong,
                      color: Colors.white,
                      size: 44,
                      shadows: [Shadow(blurRadius: 4)],
                    ),
                  ),
                if (canFocus)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTapUp: (tap) {
                      final p = tap.localPosition;
                      if (size.isEmpty || !(Offset.zero & size).contains(p)) {
                        return;
                      }
                      unawaited(
                        _focusAt(Offset(p.dx / size.width, p.dy / size.height)),
                      );
                    },
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildModeToggle() {
    return Semantics(
      toggled: _autoCaptureEnabled,
      child: TextButton.icon(
        onPressed: () {
          if (_busy) return;
          HapticFeedback.selectionClick().ignore();
          setState(() {
            _autoOverride = !_autoCaptureEnabled;
            _cancelAutoCapture();
          });
        },
        style: TextButton.styleFrom(
          minimumSize: const Size(0, AppColors.minTouchTarget),
          backgroundColor: AppColors.scannerSurface,
          foregroundColor: _autoCaptureEnabled
              ? AppColors.scannerAccent
              : AppColors.scannerOnSurface,
        ),
        icon: Icon(
          _autoCaptureEnabled
              ? CupertinoIcons.bolt_circle_fill
              : CupertinoIcons.hand_raised,
          size: 18,
        ),
        label: Text(_autoCaptureEnabled ? 'Otomatik çekim açık' : 'Elle çekim'),
      ),
    );
  }

  Widget _buildCameraPlaceholder(BuildContext context) {
    if (!_isCameraUnavailable) {
      return const ColoredBox(
        color: AppColors.scannerBackdrop,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CupertinoActivityIndicator(
                radius: 16,
                color: AppColors.scannerAccent,
              ),
              SizedBox(height: 14),
              Text(
                'Kamera hazırlanıyor…',
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: 15,
                  color: AppColors.scannerMuted,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: 64),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  CupertinoIcons.camera_fill,
                  size: 28,
                  color: AppColors.scannerMuted,
                ),
                const SizedBox(height: 20),
                Text(
                  'Kameraya erişilemiyor',
                  textAlign: TextAlign.center,
                  style: AppTypography.title2(
                    color: AppColors.scannerOnSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Fişi galeriden veya PDF olarak da ekleyebilirsin.',
                  textAlign: TextAlign.center,
                  style: AppTypography.footnote(color: AppColors.scannerMuted),
                ),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    _buildSecondaryButton(
                      icon: CupertinoIcons.photo_on_rectangle,
                      label: 'Galeriden seç',
                      onPressed: _pickFromGallery,
                    ),
                    _buildSecondaryButton(
                      icon: CupertinoIcons.crop,
                      label: 'Kenar kırp',
                      onPressed: _scanWithDocumentScanner,
                    ),
                    _buildSecondaryButton(
                      icon: CupertinoIcons.doc_text_fill,
                      label: 'PDF yükle',
                      onPressed: _pickPdfFile,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSecondaryButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.scannerOnSurface,
        side: const BorderSide(color: AppColors.scannerHairline),
        minimumSize: const Size(0, AppColors.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: 18),
      ),
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          _buildControlButton(
            icon: CupertinoIcons.xmark,
            label: 'Kapat',
            onPressed: () => Get.back(),
          ),
          Expanded(
            child: Text(
              'Fiş veya fatura tara',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.headline(color: AppColors.scannerOnSurface),
            ),
          ),
          if (!_isCameraUnavailable)
            _buildControlButton(
              icon: CupertinoIcons.doc_text_fill,
              label: 'PDF yükle',
              onPressed: _isProcessing ? null : _pickPdfFile,
            ),
          const SizedBox(width: AppColors.minTouchSpacing),
          if (_isFlashSupported)
            _buildControlButton(
              icon: _isFlashOn
                  ? CupertinoIcons.bolt_fill
                  : CupertinoIcons.bolt_slash,
              label: _isFlashOn ? 'Flaşı kapat' : 'Flaşı aç',
              onPressed: _toggleFlash,
            ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context, bool isReady) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _buildLabeledAction(
            icon: CupertinoIcons.photo_on_rectangle,
            label: 'Galeri',
            onPressed: _isProcessing ? null : _pickFromGallery,
          ),
          _buildShutter(isReady),
          _buildLabeledAction(
            icon: CupertinoIcons.crop,
            label: 'Kırp',
            onPressed: _isProcessing ? null : _scanWithDocumentScanner,
          ),
        ],
      ),
    );
  }

  Widget _buildShutter(bool isReady) {
    final autoEnabled = _autoCaptureEnabled;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: _isProcessing ? null : () => _captureAndProcess(),
          child: Semantics(
            button: true,
            label: isReady && autoEnabled
                ? 'Otomatik çekim hazır. Şimdi çekmek için dokun.'
                : 'Belgeyi çek',
            child: SizedBox(
              width: 92,
              height: 92,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (isReady && autoEnabled)
                    CustomPaint(
                      size: const Size(92, 92),
                      painter: _CaptureRingPainter(
                        progress: _guard.progress,
                        color: AppColors.scannerReady,
                      ),
                    ),
                  Container(
                    width: 74,
                    height: 74,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isReady
                            ? AppColors.scannerReady
                            : AppColors.scannerOnSurface,
                        width: 3,
                      ),
                    ),
                    child: Center(
                      child: Container(
                        width: 58,
                        height: 58,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isReady && autoEnabled ? 'Şimdi çek' : 'Belgeyi çek',
          style: const TextStyle(
            color: AppColors.scannerOnSurface,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildLabeledAction({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildControlButton(icon: icon, label: label, onPressed: onPressed),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(color: AppColors.scannerMuted, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) {
    return Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onPressed,
        radius: 28,
        child: Container(
          width: AppColors.minTouchTarget,
          height: AppColors.minTouchTarget,
          decoration: const BoxDecoration(
            color: AppColors.scannerSurface,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: AppColors.scannerOnSurface, size: 22),
        ),
      ),
    );
  }
}

class _PageSelectionCancelled implements Exception {
  const _PageSelectionCancelled();
}

/// Otomatik çekim halkası yalnız doğrulanmış karelerle ilerler.
class _CaptureRingPainter extends CustomPainter {
  _CaptureRingPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final rect = Offset.zero & size;
    final radius = size.shortestSide / 2 - 2;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: rect.center, radius: radius),
      -1.5707963267948966,
      6.283185307179586 * progress.clamp(0.0, 1.0),
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CaptureRingPainter old) =>
      old.progress != progress || old.color != color;
}
