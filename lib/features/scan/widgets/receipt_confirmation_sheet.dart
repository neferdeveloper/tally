import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../core/constants/company_presets.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../data/models/custom_company.dart';
import '../../../data/models/transaction.dart';
import '../../../data/repositories/custom_company_repository.dart';
import '../../transactions/widgets/category_selector.dart';
import '../../transactions/widgets/thousands_separator_formatter.dart';
import '../services/receipt_ai_service.dart';
import '../utils/receipt_identity.dart';
import '../utils/receipt_parser.dart';

/// Onay ekranının `scan_view`'a döndürdüğü sonuç.
///
/// Kalıcılık (logo indirme, görsel sıkıştırma, Hive yazımı) bilinçli olarak
/// bu widget'ın **dışında** tutulur: form yalnızca doğrulanmış veriyi üretir.
class ReceiptConfirmationResult {
  const ReceiptConfirmationResult({
    required this.amount,
    required this.title,
    required this.categoryId,
    required this.date,
    required this.companyName,
    required this.saveImage,
  });

  final double amount;
  final String title;
  final String categoryId;
  final DateTime date;
  final String? companyName;
  final bool saveImage;
}

/// Taranan fişin ayrıştırma sonucunu gösteren ve kullanıcının düzeltmesine
/// izin veren onay sayfası.
///
/// Tasarım kararları (UI/UX Pro Max kuralları):
/// * **Dokunma hedefleri ≥ 44pt**, bitişik hedefler arasında ≥ 8pt boşluk.
/// * **Her girdinin görünür etiketi var** (yalnızca placeholder/`prefixText` yok).
/// * **Hatalar duyurulur**: yalnızca kırmızı kenarlık değil, ikon + metin +
///   `Semantics(liveRegion)` birlikte kullanılır.
/// * **Güven şeffaflığı**: marka tespitinin güveni, kanıtı ve alternatif adayları
///   kullanıcıya gösterilir; yanlış eşleşme tek dokunuşla düzeltilir.
/// * **Düz yüzeyler**: gradient yok, `AppColors` token'ları kullanılır.
class ReceiptConfirmationSheet extends StatefulWidget {
  final ParsedReceipt receipt;
  final File imageFile;

  /// Perspektif düzeltilmiş görsel (varsa önizlemede bu kullanılır).
  final File? rectifiedImage;

  /// Aynı fiş daha önce kaydedilmişse uyarı bandı için.
  final DuplicateReceipt? duplicate;
  final ReceiptDuplicateFinder? duplicates;

  /// "AI ile düzelt" tetiklendiğinde çalışır; null ise buton gösterilmez.
  final Future<AiSuggestion> Function()? onAiFix;

  /// null dönerse kayıt tamamlanır. Aksi durumda form, düzeltilebilen
  /// alanları kaybetmeden hata metnini gösterir.
  final Future<String?> Function(ReceiptConfirmationResult result)? onSave;

  const ReceiptConfirmationSheet({
    super.key,
    required this.receipt,
    required this.imageFile,
    this.rectifiedImage,
    this.duplicate,
    this.duplicates,
    this.onAiFix,
    this.onSave,
  });

  /// Sayfayı açar; kullanıcı kaydederse [ReceiptConfirmationResult] döner.
  static Future<ReceiptConfirmationResult?> show(
    BuildContext context, {
    required ParsedReceipt receipt,
    required File imageFile,
    File? rectifiedImage,
    DuplicateReceipt? duplicate,
    ReceiptDuplicateFinder? duplicates,
    Future<AiSuggestion> Function()? onAiFix,
    Future<String?> Function(ReceiptConfirmationResult result)? onSave,
  }) {
    return showModalBottomSheet<ReceiptConfirmationResult>(
      context: context,
      isScrollControlled: true,
      isDismissible: onSave == null,
      enableDrag: onSave == null,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReceiptConfirmationSheet(
        receipt: receipt,
        imageFile: imageFile,
        rectifiedImage: rectifiedImage,
        duplicate: duplicate,
        duplicates: duplicates,
        onAiFix: onAiFix,
        onSave: onSave,
      ),
    );
  }

  @override
  State<ReceiptConfirmationSheet> createState() =>
      _ReceiptConfirmationSheetState();
}

class _ReceiptConfirmationSheetState extends State<ReceiptConfirmationSheet> {
  late final TextEditingController _amountController;
  late final TextEditingController _titleController;
  late final TextEditingController _companyController;

  late DateTime _selectedDate;
  late String _selectedCategory;
  bool _saveImage = true;
  bool _showAllItems = false;
  bool _showRawText = false;
  int _rotationTurns = 0;
  bool _amountTouched = false;
  bool _saving = false;
  bool _confirming = false;
  String? _saveError;
  bool _titleEdited = false;
  bool _dateEdited = false;
  final _companyFocus = FocusNode();
  final _amountFocus = FocusNode();
  bool get _correctedAmount =>
      _isAmountValid &&
      (_receipt.totalAmount == null ||
          (_parsedAmount! - _receipt.totalAmount!).abs() >= 0.005);
  bool get _correctedCompany =>
      _isCompanyValid &&
      _companyController.text.trim() != (_receipt.companyName?.trim() ?? '');
  List<CustomCompany> _savedCompanies = [];

  /// AI düzeltmesi uygulandığında değişen kayıt; aksi hâlde widget.receipt.
  late ParsedReceipt _receipt;
  bool _aiBusy = false;
  String? _aiError;
  AiSuggestion? _pendingAi;

  File get _previewImage => widget.rectifiedImage ?? widget.imageFile;

  @override
  void initState() {
    super.initState();
    _receipt = widget.receipt;

    final amount = _receipt.totalAmount;
    _amountController = TextEditingController(
      text: amount != null ? CurrencyFormatter.formatWithoutSymbol(amount) : '',
    );
    _selectedDate = _receipt.date ?? DateTime.now();
    _selectedCategory = _receipt.suggestedCategoryId ?? 'market';

    final company = _receipt.companyName?.trim() ?? '';
    _companyController = TextEditingController(text: company);
    _titleController = TextEditingController(
      text: company.isEmpty ? 'Fatura Harcaması' : '$company Fişi',
    );
    _loadSavedCompanies();
  }

  Future<void> _loadSavedCompanies() async {
    final companies = await CustomCompanyRepository().getAll();
    if (!mounted) return;
    setState(() => _savedCompanies = companies);
  }

  @override
  void dispose() {
    _companyFocus.dispose();
    _amountFocus.dispose();
    _amountController.dispose();
    _titleController.dispose();
    _companyController.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // Doğrulama
  // ------------------------------------------------------------------

  double? get _parsedAmount => CurrencyFormatter.parse(_amountController.text);

  bool get _isAmountValid => (_parsedAmount ?? 0) > 0;

  String? get _amountError {
    final text = _amountController.text.trim();
    if (text.isEmpty) return 'Tutar girin.';
    if (_parsedAmount == null) return 'Geçerli bir tutar girin (örn. 125,50).';
    if (_parsedAmount! <= 0) return 'Tutar sıfırdan büyük olmalı.';
    return null;
  }

  bool get _isCompanyValid => _companyController.text.trim().length >= 2;

  String? get _companyError =>
      _isCompanyValid ? null : 'Mağaza adı en az 2 karakter olmalı.';

  DuplicateReceipt? get _duplicate =>
      widget.duplicate ??
      widget.duplicates?.lookup(
        _companyController.text,
        _parsedAmount,
        _selectedDate,
      );

  bool get _canSave => _isAmountValid && _isCompanyValid;

  void _applyMerchant(String name, String? categoryId) {
    setState(() {
      _companyController.text = name;
      if (!_titleEdited) _titleController.text = '$name Fişi';
      if (categoryId != null) {
        _selectedCategory = categoryId;
      }
    });
  }

  Future<void> _submit() async {
    if (_saving || _confirming || _aiBusy || !_canSave) return;
    FocusScope.of(context).unfocus();
    final result = ReceiptConfirmationResult(
      amount: _parsedAmount!,
      title: _titleController.text.trim().isEmpty
          ? '${_companyController.text.trim()} Fişi'
          : _titleController.text.trim(),
      categoryId: _selectedCategory,
      date: _selectedDate,
      companyName: _companyController.text.trim(),
      saveImage: _saveImage,
    );
    final duplicate = _duplicate != null;
    final uncertain = !_correctedAmount && _receipt.parseConfidence < 0.45;
    if (duplicate || uncertain) {
      _confirming = true;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(
            duplicate ? 'Aynı fiş olabilir' : 'Toplam tutar doğru mu?',
          ),
          scrollable: true,
          content: Text(
            '${result.companyName} · ${DateHelpers.formatDateOnly(result.date)}\n'
            '${CurrencyFormatter.format(result.amount)}\n\n'
            '${duplicate ? "Benzer bir kayıt var. Bu ayrı bir harcamaysa kaydet." : "Tutar net okunamadı. Belgedeki ödenecek toplamla karşılaştır."}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: const Text('Geri dön'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: Text(duplicate ? 'Ayrı olarak kaydet' : 'Tutar doğru'),
            ),
          ],
        ),
      );
      _confirming = false;
      if (!mounted || accepted != true) return;
    }
    final save = widget.onSave;
    if (save != null) {
      setState(() {
        _saving = true;
        _saveError = null;
      });
      String? error;
      try {
        error = await save(result);
      } catch (_) {
        error =
            'Kayıt tamamlanamadı. Bilgilerin burada, tekrar deneyebilirsin.';
      }
      if (!mounted) return;
      if (error != null) {
        setState(() {
          _saving = false;
          _saveError = error;
        });
        HapticFeedback.lightImpact();
        return;
      }
    }
    Navigator.of(context).pop(result);
  }

  // ------------------------------------------------------------------
  // Görünüm
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = isDark
        ? AppColors.darkBackground
        : AppColors.lightBackground;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondary = isDark
        ? AppColors.darkSecondary
        : AppColors.lightSecondary;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;

    return PopScope<ReceiptConfirmationResult>(
      canPop: !_saving,
      child: AbsorbPointer(
        absorbing: _saving,
        child: Padding(
          padding: EdgeInsets.only(bottom: keyboardInset),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: ColoredBox(
              color: background,
              child: SafeArea(
                top: false,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxHeight),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.onSave == null) _buildGrabber(isDark),
                      _buildHeader(context, primary, secondary),
                      Flexible(
                        child: SingleChildScrollView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildPreviewCard(context, isDark, surface),
                              const SizedBox(height: 16),
                              if (_receipt.totalChoices.length > 1)
                                _buildTotalChoices(isDark),
                              _buildDuplicateBanner(isDark, primary, secondary),
                              _buildWarnings(context, isDark),
                              _buildAiSection(
                                context,
                                isDark,
                                primary,
                                secondary,
                              ),
                              _buildMerchantSection(
                                context,
                                isDark,
                                primary,
                                secondary,
                                surface,
                              ),
                              const SizedBox(height: 16),
                              _buildAmountField(
                                context,
                                isDark,
                                primary,
                                secondary,
                                surface,
                              ),
                              const SizedBox(height: 16),
                              _buildTitleField(
                                context,
                                isDark,
                                primary,
                                secondary,
                                surface,
                              ),
                              const SizedBox(height: 16),
                              _buildCategorySection(
                                context,
                                primary,
                                secondary,
                              ),
                              const SizedBox(height: 12),
                              _buildDateRow(
                                context,
                                isDark,
                                primary,
                                secondary,
                                surface,
                              ),
                              const SizedBox(height: 12),
                              _buildSummaryChips(context, isDark, secondary),
                              _buildItemsSection(
                                context,
                                isDark,
                                primary,
                                secondary,
                                surface,
                              ),
                              _buildRawTextSection(
                                context,
                                isDark,
                                primary,
                                secondary,
                                surface,
                              ),
                              _buildSaveImageSwitch(
                                context,
                                isDark,
                                primary,
                                secondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      _buildPrimaryAction(context, isDark, primary),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Sürükleme kulpu — sayfanın kapatılabilir olduğunu görsel olarak belirtir.
  Widget _buildGrabber(bool isDark) {
    return Semantics(
      excludeSemantics: true,
      child: Center(
        child: Container(
          width: 36,
          height: 5,
          margin: const EdgeInsets.only(top: 10, bottom: 6),
          decoration: BoxDecoration(
            color: (isDark ? Colors.white : Colors.black).withValues(
              alpha: 0.24,
            ),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Color primary, Color secondary) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(switch (_receipt.documentType) {
                  ReceiptDocumentType.eInvoice ||
                  ReceiptDocumentType.eArchiveInvoice ||
                  ReceiptDocumentType.invoice => 'Faturayı doğrula',
                  _ => 'Fişi doğrula',
                }, style: AppTypography.title2(color: primary)),
                const SizedBox(height: 2),
                Text(
                  _receipt.documentTypeLabel,
                  style: AppTypography.footnote(color: secondary),
                ),
              ],
            ),
          ),
          if (widget.onSave != null)
            TextButton.icon(
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                foregroundColor: primary,
                minimumSize: const Size(0, AppColors.minTouchTarget),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              icon: const Icon(CupertinoIcons.camera_viewfinder, size: 18),
              label: const Text('Yeniden tara'),
            )
          else
            Semantics(
              button: true,
              label: 'Kapat',
              child: IconButton(
                tooltip: 'Kapat',
                iconSize: 20,
                constraints: const BoxConstraints(
                  minWidth: AppColors.minTouchTarget,
                  minHeight: AppColors.minTouchTarget,
                ),
                icon: Icon(CupertinoIcons.xmark, color: primary),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
        ],
      ),
    );
  }

  /// Ortak bölüm etiketi. Her girdinin görünür bir etiketi olmalıdır.
  Widget _sectionLabel(String text, Color secondary) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: AppTypography.caption(color: secondary)),
    );
  }

  /// Ortak girdi yüzeyi: düz renk, 12pt köşe, ince ayraç.
  Widget _fieldSurface(
    Widget child,
    Color surface,
    bool isDark, {
    Color? borderColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor ?? AppColors.scannerHairline),
      ),
      child: child,
    );
  }

  /// Fiş görseli önizlemesi; dokununca yakınlaştırma/döndürme iletişim kutusu.
  Widget _buildPreviewCard(BuildContext context, bool isDark, Color surface) {
    return Material(
      color: surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.hairlineOf(isDark)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: 'Fiş görselini büyüt',
              child: GestureDetector(
                onTap: () => _openImageDialog(context),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 64,
                    height: 84,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        RotatedBox(
                          quarterTurns: _rotationTurns,
                          child: Image.file(
                            _previewImage,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const ColoredBox(
                              color: AppColors.darkSurfaceVariant,
                              child: Center(
                                child: Icon(
                                  CupertinoIcons.photo,
                                  size: 20,
                                  color: AppColors.darkSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        ColoredBox(color: Colors.black.withValues(alpha: 0.18)),
                        const Center(
                          child: Icon(
                            CupertinoIcons.search,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _reviewRow(
                    isDark,
                    value: _isAmountValid
                        ? CurrencyFormatter.format(_parsedAmount!)
                        : 'Tutar ekle',
                    hint: !_isAmountValid
                        ? null
                        : !_correctedAmount && _receipt.parseConfidence < 0.45
                        ? 'Tutarı incele'
                        : null,
                    attention:
                        !_isAmountValid ||
                        (!_correctedAmount && _receipt.parseConfidence < 0.45),
                    prominent: true,
                    onTap: _amountFocus.requestFocus,
                  ),
                  _reviewRow(
                    isDark,
                    value: _isCompanyValid
                        ? _companyController.text.trim()
                        : 'Firma ekle',
                    attention:
                        !_isCompanyValid ||
                        (!_correctedCompany &&
                            _receipt.merchantConfidence < 0.45),
                    onTap: _companyFocus.requestFocus,
                  ),
                  _reviewRow(
                    isDark,
                    value: DateHelpers.formatDateOnly(_selectedDate),
                    hint: _receipt.date == null && !_dateEdited
                        ? 'Bugünün tarihini kontrol et'
                        : null,
                    attention: _receipt.date == null && !_dateEdited,
                    onTap: _pickDate,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _reviewRow(
    bool dark, {
    required String value,
    required bool attention,
    required VoidCallback onTap,
    String? hint,
    bool prominent = false,
  }) {
    final ink = AppColors.primaryOf(dark);
    final color = attention
        ? (dark ? AppColors.scannerAttention : const Color(0xFF8A6100))
        : AppColors.actionOf(dark);
    return Semantics(
      button: true,
      hint: attention ? 'Kontrol et' : 'Düzenle',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          HapticFeedback.selectionClick().ignore();
          onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppColors.minTouchTarget,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (prominent)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          value,
                          style: AppTypography.title2(color: ink),
                        ),
                      )
                    else
                      Text(
                        value,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.subhead(color: ink),
                      ),
                    if (hint != null)
                      Text(hint, style: AppTypography.caption(color: color)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                attention ? Icons.error_outline_rounded : CupertinoIcons.pencil,
                size: 18,
                color: color,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTotalChoices(bool dark) {
    final action = AppColors.actionOf(dark);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionLabel('ÖDENECEK TUTARI SEÇ', AppColors.secondaryOf(dark)),
          LayoutBuilder(
            builder: (context, space) {
              final narrow =
                  space.maxWidth < MediaQuery.textScalerOf(context).scale(270);
              final width = narrow ? space.maxWidth : (space.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final choice in _receipt.totalChoices)
                    SizedBox(
                      width: width,
                      child: _totalOption(choice, dark, action),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _totalOption(ReceiptTotal choice, bool dark, Color action) {
    final selected = _parsedAmount == choice.amount;
    final surface = AppColors.surfaceOf(dark);
    final radius = BorderRadius.circular(14);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? Color.alphaBlend(action.withValues(alpha: 0.12), surface)
            : surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? action : AppColors.hairlineOf(dark),
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: () {
            if (selected) return;
            FocusScope.of(context).unfocus();
            HapticFeedback.lightImpact().ignore();
            setState(() {
              _amountTouched = true;
              _amountController.text = CurrencyFormatter.formatWithoutSymbol(
                choice.amount,
              );
            });
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        choice.source,
                        style: AppTypography.caption(
                          color: AppColors.secondaryOf(dark),
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          CurrencyFormatter.format(choice.amount),
                          style: AppTypography.headline(
                            color: AppColors.primaryOf(dark),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: selected ? action : AppColors.secondaryOf(dark),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openImageDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        child: StatefulBuilder(
          builder: (dialogContext, setDialogState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    const Spacer(),
                    IconButton(
                      tooltip: '90 derece döndür',
                      color: Colors.white,
                      constraints: const BoxConstraints(
                        minWidth: AppColors.minTouchTarget,
                        minHeight: AppColors.minTouchTarget,
                      ),
                      icon: const Icon(CupertinoIcons.rotate_right),
                      onPressed: () => setDialogState(() {
                        _rotationTurns = (_rotationTurns + 1) % 4;
                        setState(() {});
                      }),
                    ),
                    IconButton(
                      tooltip: 'Kapat',
                      color: Colors.white,
                      constraints: const BoxConstraints(
                        minWidth: AppColors.minTouchTarget,
                        minHeight: AppColors.minTouchTarget,
                      ),
                      icon: const Icon(CupertinoIcons.xmark),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: InteractiveViewer(
                  maxScale: 6,
                  child: RotatedBox(
                    quarterTurns: _rotationTurns,
                    child: Image.file(
                      _previewImage,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox(
                        width: 240,
                        height: 320,
                        child: Center(
                          child: Icon(
                            CupertinoIcons.photo,
                            size: 40,
                            color: AppColors.scannerMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'İki parmağınla yakınlaştırabilirsin',
                  style: AppTypography.caption(color: AppColors.scannerMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Ayrıştırıcının ürettiği uyarılar. Yalnızca renkle değil ikon + metinle
  /// verilir ve `liveRegion` ile ekran okuyucuya duyurulur.
  /// Aynı fiş zaten kayıtlıysa uyarı bandı.
  Widget _buildDuplicateBanner(bool isDark, Color primary, Color secondary) {
    final duplicate = _duplicate;
    if (duplicate == null) return const SizedBox.shrink();

    final warning = isDark
        ? AppColors.scannerAttention
        : const Color(0xFF8A6100);
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final transaction = duplicate.transaction;
    final reason = duplicate.reason == 'receipt_number'
        ? 'Fiş numarası aynı'
        : 'Satıcı, tutar ve gün aynı';

    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Color.alphaBlend(warning.withValues(alpha: 0.10), surface),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            CupertinoIcons.exclamationmark_triangle_fill,
            size: 18,
            color: warning,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Benzer bir harcama bulundu',
                  style: AppTypography.footnote(
                    color: primary,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  '${DateHelpers.formatFull(transaction.date)} · '
                  '${CurrencyFormatter.format(transaction.amount)} · $reason',
                  style: AppTypography.caption(color: secondary),
                ),
                const SizedBox(height: 2),
                Text(
                  'Aynı harcamaysa tekrar kaydetme.',
                  style: AppTypography.caption(color: secondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// "AI ile düzelt" — yalnızca ayarlarda açık + anahtar varsa görünür.
  ///
  /// Hiçbir alan sessizce değişmez: AI farkları satır satır gösterilir ve
  /// kullanıcı "Uygula" demeden forma yazılmaz.
  Widget _buildAiSection(
    BuildContext context,
    bool isDark,
    Color primary,
    Color secondary,
  ) {
    final trigger = widget.onAiFix;
    if (trigger == null) return const SizedBox.shrink();

    final action = isDark ? AppColors.darkAction : AppColors.lightAction;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final suggestion = _pendingAi;

    if (suggestion != null) {
      return Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Color.alphaBlend(action.withValues(alpha: 0.06), surface),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: action.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(CupertinoIcons.sparkles, size: 16, color: action),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    suggestion.hasChanges ? 'AI önerisi' : 'AI OCR’ı doğruladı',
                    style: AppTypography.footnote(
                      color: primary,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '%${(suggestion.confidence * 100).round()}',
                  style: AppTypography.caption(color: secondary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (suggestion.changes.isEmpty)
              Text(
                'AI, okunan tutar ve satıcıyla aynı sonucu verdi. Uygulanacak '
                'bir değişiklik yok.',
                style: AppTypography.caption(color: secondary),
              )
            else
              for (final change in suggestion.changes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• $change',
                    style: AppTypography.caption(color: primary),
                  ),
                ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (suggestion.hasChanges)
                  Expanded(
                    child: FilledButton(
                      onPressed: _applyAi,
                      style: FilledButton.styleFrom(
                        backgroundColor: action,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, AppColors.minTouchTarget),
                      ),
                      child: const Text('Uygula'),
                    ),
                  ),
                if (suggestion.hasChanges) const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _pendingAi = null),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, AppColors.minTouchTarget),
                      side: BorderSide(
                        color: isDark
                            ? AppColors.scannerHairline
                            : AppColors.lightSurfaceVariant,
                      ),
                      foregroundColor: secondary,
                    ),
                    child: const Text('Yoksay'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: _aiBusy ? null : () => _runAi(trigger),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, AppColors.minTouchTarget),
              foregroundColor: action,
              side: BorderSide(color: action.withValues(alpha: 0.45)),
            ),
            icon: _aiBusy
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(action),
                    ),
                  )
                : const Icon(CupertinoIcons.sparkles, size: 16),
            label: Text(_aiBusy ? 'AI fişi okuyor…' : 'AI ile düzelt'),
          ),
          if (_aiError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _aiError!,
                style: AppTypography.caption(
                  color: isDark
                      ? AppColors.scannerDanger
                      : AppColors.lightDanger,
                ),
              ),
            ),
          if (!_aiBusy && _aiError == null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Kırpılmış fiş görseli tek seferlik olarak AI servisine gönderilir.',
                style: AppTypography.caption(color: secondary),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _runAi(Future<AiSuggestion> Function() trigger) async {
    setState(() {
      _aiBusy = true;
      _aiError = null;
    });
    try {
      final suggestion = await trigger();
      if (!mounted) return;
      setState(() {
        _pendingAi = suggestion;
        _aiBusy = false;
      });
    } on AiScanException catch (error) {
      if (!mounted) return;
      setState(() {
        _aiError = error.message;
        _aiBusy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _aiError = 'AI düzeltmesi tamamlanamadı. Tekrar deneyin.';
        _aiBusy = false;
      });
    }
  }

  /// AI alanlarını forma ve yerel kayda uygular.
  void _applyAi() {
    final suggestion = _pendingAi;
    if (suggestion == null) return;

    final updated = suggestion.applyTo(_receipt);
    setState(() {
      _receipt = updated;
      _pendingAi = null;
      if (updated.totalAmount != null) {
        _amountController.text = CurrencyFormatter.formatWithoutSymbol(
          updated.totalAmount!,
        );
      }
      if (updated.companyName != null && updated.companyName!.isNotEmpty) {
        _companyController.text = updated.companyName!;
        if (!_titleEdited) {
          _titleController.text = '${updated.companyName} Fişi';
        }
      }
      if (updated.suggestedCategoryId != null) {
        _selectedCategory = updated.suggestedCategoryId!;
      }
      if (updated.date != null && !_dateEdited) _selectedDate = updated.date!;
    });
    HapticFeedback.lightImpact();
  }

  Widget _buildWarnings(BuildContext context, bool isDark) {
    final warnings = _receipt.warnings.where((warning) {
      if (_dateEdited && warning.startsWith('Fiş tarihi okunamadı')) {
        return false;
      }
      if (_correctedCompany &&
          (warning.startsWith('Fişte okunabilir') ||
              warning.startsWith('Marka veritabanında'))) {
        return false;
      }
      if (_correctedAmount &&
          (warning.startsWith('Toplam tutar okunamadı') ||
              warning.startsWith('İki farklı tutar') ||
              warning.startsWith('Farklı tutarlar okundu') ||
              warning.startsWith('Belgede farklı toplamlar'))) {
        return false;
      }
      return true;
    }).toList();
    if (warnings.isEmpty) return const SizedBox.shrink();

    final color = isDark ? AppColors.scannerAttention : const Color(0xFF8A6100);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Semantics(
        liveRegion: true,
        label: 'Dikkat: ${warnings.join('. ')}',
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                CupertinoIcons.exclamationmark_triangle,
                size: 18,
                color: color,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final warning in warnings)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          warning,
                          style: AppTypography.caption(
                            color: color,
                          ).copyWith(fontWeight: FontWeight.w500),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Mağaza adı + tespit güveni + kanıt + alternatif adaylar.
  ///
  /// Kullanıcının bildirdiği "VIP GSM → ŞOK Market" hatasının arayüz tarafındaki
  /// karşılığı: ayrıştırıcı artık ne kadar emin olduğunu söylüyor, kanıtını
  /// gösteriyor ve emin olmadığında alternatifleri tek dokunuşla sunuyor.
  Widget _buildMerchantSection(
    BuildContext context,
    bool isDark,
    Color primary,
    Color secondary,
    Color surface,
  ) {
    final companyError = _amountTouched ? _companyError : null;
    final borderColor = companyError != null
        ? AppColors.darkExpense
        : (isDark ? AppColors.scannerHairline : AppColors.lightSurfaceVariant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _sectionLabel('MAĞAZA / FİRMA', secondary)),
            if (_correctedCompany)
              Text('Düzenlendi', style: AppTypography.caption(color: secondary))
            else
              _buildConfidenceBadge(isDark),
          ],
        ),
        _fieldSurface(
          TextField(
            controller: _companyController,
            focusNode: _companyFocus,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            style: AppTypography.body(color: primary),
            decoration: InputDecoration(
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              hintText: 'Örn: VIP GSM, ŞOK Market, Migros',
              hintStyle: AppTypography.body(color: secondary),
            ),
            onChanged: (name) => setState(() {
              if (!_titleEdited) {
                final trimmed = name.trim();
                _titleController.text = trimmed.isEmpty
                    ? 'Fatura Harcaması'
                    : '$trimmed Fişi';
              }
            }),
          ),
          surface,
          isDark,
          borderColor: borderColor,
        ),
        if (companyError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  const Icon(
                    CupertinoIcons.exclamationmark_circle,
                    size: 14,
                    color: AppColors.darkExpense,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      companyError,
                      style: AppTypography.caption(
                        color: AppColors.darkExpense,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_receipt.merchantEvidence != null &&
            _receipt.merchantConfidence >= 0.3) ...[
          const SizedBox(height: 6),
          Text(
            'Fişte okunan kanıt: “${_receipt.merchantEvidence}”',
            style: AppTypography.caption(color: secondary),
          ),
        ],
        if (_receipt.merchantAlternatives.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            'Başka bir marka mı?',
            style: AppTypography.caption(color: secondary),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: AppColors.minTouchSpacing,
            runSpacing: AppColors.minTouchSpacing,
            children: [
              for (final alternative in _receipt.merchantAlternatives)
                _buildSelectableChip(
                  label: alternative,
                  selected: false,
                  isDark: isDark,
                  primary: primary,
                  onTap: () =>
                      _applyMerchant(alternative, _lookupCategory(alternative)),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        if (_savedCompanies.isNotEmpty) ...[
          Text('Firmalarım', style: AppTypography.caption(color: secondary)),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.zero,
              itemCount: _savedCompanies.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(width: AppColors.minTouchSpacing),
              itemBuilder: (context, index) {
                final company = _savedCompanies[index];
                final isSelected =
                    _companyController.text.trim().toLowerCase() ==
                    company.name.toLowerCase();
                return _buildSelectableChip(
                  label: company.name,
                  selected: isSelected,
                  isDark: isDark,
                  primary: primary,
                  onTap: () => _applyMerchant(company.name, null),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
        Text('Hızlı seçim', style: AppTypography.caption(color: secondary)),
        const SizedBox(height: 8),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            itemCount: CompanyPresets.popular.length,
            separatorBuilder: (_, _) =>
                const SizedBox(width: AppColors.minTouchSpacing),
            itemBuilder: (context, index) {
              final preset = CompanyPresets.popular[index];
              final isSelected =
                  _companyController.text.trim().toLowerCase() ==
                  preset.name.toLowerCase();
              return _buildSelectableChip(
                label: preset.name,
                selected: isSelected,
                isDark: isDark,
                primary: primary,
                onTap: () =>
                    _applyMerchant(preset.name, preset.categoryFor(false)),
              );
            },
          ),
        ),
      ],
    );
  }

  String? _lookupCategory(String merchantName) {
    for (final preset in CompanyPresets.all) {
      if (preset.name.toLowerCase() == merchantName.toLowerCase()) {
        return preset.categoryFor(false);
      }
    }
    return _selectedCategory;
  }

  /// Tutarın etiket, konum ve aritmetik doğrulamayla ne kadar güvenilir
  /// okunduğunu gösteren rozet.
  Widget _buildParseConfidenceBadge(bool isDark) {
    final confidence = _receipt.parseConfidence;
    final (String label, IconData icon, Color color) = switch (confidence) {
      >= 0.75 => (
        'Tutar doğrulandı',
        CupertinoIcons.checkmark_seal_fill,
        isDark ? AppColors.darkIncome : AppColors.lightIncome,
      ),
      >= 0.5 => (
        'Kontrol edin',
        CupertinoIcons.info_circle_fill,
        isDark ? AppColors.scannerAccent : AppColors.lightAccent,
      ),
      _ => (
        'Düşük güven',
        CupertinoIcons.exclamationmark_triangle_fill,
        isDark ? AppColors.scannerAttention : const Color(0xFF8A6100),
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.caption(
              color: color,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  /// Marka tespitinin güven rozeti: renk + ikon + metin birlikte (renk tek
  /// başına anlam taşımaz).
  Widget _buildConfidenceBadge(bool isDark) {
    final confidence = _receipt.merchantConfidence;
    final (String label, IconData icon, Color color) = switch (confidence) {
      >= 0.85 => (
        'Yüksek güven',
        CupertinoIcons.checkmark_seal_fill,
        isDark ? AppColors.darkIncome : AppColors.lightIncome,
      ),
      >= 0.45 => (
        'Orta güven',
        CupertinoIcons.info_circle_fill,
        isDark ? AppColors.scannerAccent : AppColors.lightAccent,
      ),
      > 0 => (
        'Düşük güven',
        CupertinoIcons.question_circle_fill,
        isDark ? AppColors.scannerAttention : const Color(0xFF8A6100),
      ),
      _ => (
        'Bulunamadı',
        CupertinoIcons.exclamationmark_circle_fill,
        isDark ? AppColors.darkSecondary : AppColors.lightSecondary,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.caption(
              color: color,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectableChip({
    required String label,
    required bool selected,
    required bool isDark,
    required Color primary,
    required VoidCallback onTap,
  }) {
    final accent = isDark ? AppColors.scannerAccent : AppColors.lightAccent;
    final background = selected
        ? accent.withValues(alpha: 0.18)
        : (isDark
              ? AppColors.darkSurfaceVariant
              : AppColors.lightSurfaceVariant);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: selected ? accent : Colors.transparent),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  Icon(CupertinoIcons.checkmark_alt, size: 14, color: accent),
                  const SizedBox(width: 4),
                ],
                Text(
                  label,
                  style:
                      AppTypography.footnote(
                        color: selected ? accent : primary,
                      ).copyWith(
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Fişten okunan ikincil alanlar (fiş no, KDV, ödeme, kart, şube, vergi).
  Widget _buildSummaryChips(
    BuildContext context,
    bool isDark,
    Color secondary,
  ) {
    final entries = <(IconData, String)>[
      if (_receipt.legalCompanyName != null &&
          _receipt.legalCompanyName != _receipt.companyName)
        (
          CupertinoIcons.building_2_fill,
          'Firma unvanı: ${_receipt.legalCompanyName}',
        ),
      if (_receipt.receiptNumber != null)
        (CupertinoIcons.number, 'Fiş no: ${_receipt.receiptNumber}'),
      if (_receipt.vatAmount != null)
        (
          CupertinoIcons.percent,
          'KDV: ${CurrencyFormatter.format(_receipt.vatAmount!)}',
        ),
      if (_receipt.subtotalAmount != null)
        (
          CupertinoIcons.tray,
          'Ara toplam: ${CurrencyFormatter.format(_receipt.subtotalAmount!)}',
        ),
      if (_receipt.paymentMethod != null)
        (CupertinoIcons.creditcard, _receipt.paymentMethod!),
      if (_receipt.cardSummary != null)
        (CupertinoIcons.creditcard_fill, _receipt.cardSummary!),
      if (_receipt.branch != null)
        (CupertinoIcons.building_2_fill, 'Şube: ${_receipt.branch}'),
      if (_receipt.taxOffice != null)
        (CupertinoIcons.doc_text, 'V.D.: ${_receipt.taxOffice}'),
      if (_receipt.taxNumber != null)
        (CupertinoIcons.number, 'VKN: ${_receipt.taxNumber}'),
    ];

    if (entries.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel('FİŞTEN OKUNANLAR', secondary),
        Wrap(
          spacing: AppColors.minTouchSpacing,
          runSpacing: AppColors.minTouchSpacing,
          children: [
            for (final entry in entries)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceVariant
                      : AppColors.lightSurfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(entry.$1, size: 12, color: secondary),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        entry.$2,
                        style: AppTypography.caption(color: secondary),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Toplam tutar girişi.
  ///
  /// Görünür etiket + ondalık sayı klavyesi + canlı biçimlendirilmiş önizleme +
  /// duyurulan hata metni. Hata yalnızca kırmızı kenarlıkla verilmez.
  Widget _buildAmountField(
    BuildContext context,
    bool isDark,
    Color primary,
    Color secondary,
    Color surface,
  ) {
    final error = _amountTouched ? _amountError : null;
    final danger = AppColors.dangerOf(isDark);
    final borderColor = error != null
        ? danger
        : (isDark ? AppColors.scannerHairline : AppColors.lightSurfaceVariant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _sectionLabel('TOPLAM TUTAR', secondary)),
            if (_correctedAmount)
              Text('Düzenlendi', style: AppTypography.caption(color: secondary))
            else if (_isAmountValid)
              _buildParseConfidenceBadge(isDark),
          ],
        ),
        _fieldSurface(
          Row(
            children: [
              Text('₺', style: AppTypography.title2(color: secondary)),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  textField: true,
                  label: 'Toplam tutar, Türk Lirası',
                  value: _amountController.text,
                  child: TextField(
                    controller: _amountController,
                    focusNode: _amountFocus,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      const ThousandsSeparatorFormatter(),
                      LengthLimitingTextInputFormatter(16),
                    ],
                    style: AppTypography.title2(color: primary),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      hintText: '0,00',
                      hintStyle: AppTypography.title2(color: secondary),
                    ),
                    onChanged: (_) {
                      HapticFeedback.lightImpact().ignore();
                      setState(() => _amountTouched = true);
                    },
                    onTap: () => setState(() => _amountTouched = true),
                  ),
                ),
              ),
              if (_correctedAmount && _receipt.totalAmount != null)
                IconButton(
                  tooltip: 'Okunan tutarı geri al',
                  onPressed: () => setState(() {
                    _amountController.text =
                        CurrencyFormatter.formatWithoutSymbol(
                          _receipt.totalAmount!,
                        );
                  }),
                  icon: Icon(
                    CupertinoIcons.arrow_counterclockwise,
                    color: secondary,
                    size: 18,
                  ),
                ),
            ],
          ),
          surface,
          isDark,
          borderColor: borderColor,
        ),
        AnimatedSize(
          duration: AppColors.uiTransition,
          curve: Curves.easeOut,
          alignment: Alignment.topLeft,
          child: error == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Semantics(
                    liveRegion: true,
                    child: Row(
                      children: [
                        Icon(
                          CupertinoIcons.exclamationmark_circle,
                          size: 14,
                          color: danger,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            error,
                            style: AppTypography.caption(color: danger),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildTitleField(
    BuildContext context,
    bool isDark,
    Color primary,
    Color secondary,
    Color surface,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel('AÇIKLAMA', secondary),
        _fieldSurface(
          TextField(
            controller: _titleController,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            style: AppTypography.body(color: primary),
            decoration: InputDecoration(
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              hintText: 'İşlem listesinde görünecek ad',
              hintStyle: AppTypography.body(color: secondary),
            ),
            onChanged: (_) => _titleEdited = true,
          ),
          surface,
          isDark,
        ),
      ],
    );
  }

  Widget _buildCategorySection(
    BuildContext context,
    Color primary,
    Color secondary,
  ) {
    final selected = CategoryConstants.findById(_selectedCategory);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _sectionLabel('KATEGORİ', secondary)),
            Text(
              selected.name,
              style: AppTypography.caption(color: selected.color),
            ),
          ],
        ),
        CategorySelector(
          transactionType: TransactionType.expense,
          selectedCategoryId: _selectedCategory,
          onSelected: (id) => setState(() => _selectedCategory = id),
        ),
      ],
    );
  }

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _selectedDate.isBefore(DateTime(2015)) ||
              _selectedDate.isAfter(DateTime(now.year + 1, 12, 31))
          ? now
          : _selectedDate,
      firstDate: DateTime(2015),
      lastDate: DateTime(now.year + 1, 12, 31),
      locale: const Locale('tr', 'TR'),
    );
    if (mounted && picked != null) {
      setState(() {
        _selectedDate = picked;
        _dateEdited = true;
      });
    }
  }

  Widget _buildDateRow(
    BuildContext context,
    bool isDark,
    Color primary,
    Color secondary,
    Color surface,
  ) {
    return Semantics(
      button: true,
      label:
          'Tarih: ${DateHelpers.formatDateOnly(_selectedDate)}. Değiştirmek için dokunun.',
      child: Material(
        color: surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _pickDate,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppColors.minTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(CupertinoIcons.calendar, size: 18, color: secondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    DateHelpers.formatFull(_selectedDate),
                    style: AppTypography.body(color: primary),
                  ),
                ),
                Text(
                  'Değiştir',
                  style: AppTypography.footnote(color: secondary),
                ),
                Icon(CupertinoIcons.chevron_right, size: 14, color: secondary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Okunan ürün kalemleri — varsayılan olarak ilk 4 satır, kalanı açılır.
  Widget _buildItemsSection(
    BuildContext context,
    bool isDark,
    Color primary,
    Color secondary,
    Color surface,
  ) {
    final items = _receipt.items;
    if (items.isEmpty) return const SizedBox.shrink();

    const previewCount = 4;
    final visible = _showAllItems ? items : items.take(previewCount).toList();

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _sectionLabel(
                  'OKUNAN KALEMLER (${items.length})',
                  secondary,
                ),
              ),
              if (items.length > previewCount)
                TextButton(
                  onPressed: () =>
                      setState(() => _showAllItems = !_showAllItems),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, AppColors.minTouchTarget),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(
                    _showAllItems ? 'Daha az göster' : 'Tümünü göster',
                    style: AppTypography.footnote(color: secondary),
                  ),
                ),
            ],
          ),
          Container(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 0.5,
                      indent: 14,
                      endIndent: 14,
                      color: isDark
                          ? AppColors.scannerHairline
                          : AppColors.lightSurfaceVariant,
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            visible[i].name,
                            style: AppTypography.subhead(color: primary),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          CurrencyFormatter.format(visible[i].price),
                          style: AppTypography.subhead(
                            color: primary,
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Ham OCR metni — şeffaflık ve hata ayıklama için açılır/kapanır alan.
  Widget _buildRawTextSection(
    BuildContext context,
    bool isDark,
    Color primary,
    Color secondary,
    Color surface,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () => setState(() => _showRawText = !_showRawText),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, AppColors.minTouchTarget),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.centerLeft,
                  ),
                  icon: Icon(
                    _showRawText
                        ? CupertinoIcons.chevron_down
                        : CupertinoIcons.doc_text_search,
                    size: 16,
                    color: secondary,
                  ),
                  label: Text(
                    _showRawText ? 'Ham metni gizle' : 'Ham fiş metnini gör',
                    style: AppTypography.footnote(color: secondary),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Metni panoya kopyala',
                iconSize: 16,
                color: secondary,
                constraints: const BoxConstraints(
                  minWidth: AppColors.minTouchTarget,
                  minHeight: AppColors.minTouchTarget,
                ),
                icon: const Icon(CupertinoIcons.doc_on_clipboard),
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: _receipt.sanitizedText),
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Fiş metni panoya kopyalandı'),
                    ),
                  );
                },
              ),
            ],
          ),
          if (_showRawText)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkSurfaceVariant
                    : AppColors.lightSurfaceVariant,
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                _receipt.sanitizedText,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  height: 1.45,
                ).copyWith(color: primary.withValues(alpha: 0.85)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSaveImageSwitch(
    BuildContext context,
    bool isDark,
    Color primary,
    Color secondary,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Semantics(
        toggled: _saveImage,
        label: 'Fiş görselini kaydet',
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fiş görselini kaydet',
                    style: AppTypography.subhead(color: primary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Görsel %60 kaliteye sıkıştırılarak cihaza kaydedilir.',
                    style: AppTypography.caption(color: secondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppColors.minTouchSpacing),
            CupertinoSwitch(
              value: _saveImage,
              activeTrackColor: isDark
                  ? AppColors.darkIncome
                  : AppColors.lightIncome,
              onChanged: (value) => setState(() => _saveImage = value),
            ),
          ],
        ),
      ),
    );
  }

  /// Birincil eylem: düz yüzey, tema birincil rengi, geçersiz girdide devre dışı.
  ///
  /// [FilledButton] kullanılır; devre dışı durumu Flutter tarafından hem görsel
  /// hem semantik olarak doğru biçimde iletilir (gradient yok).
  Widget _buildPrimaryAction(BuildContext context, bool isDark, Color primary) {
    final onPrimary = isDark
        ? AppColors.darkBackground
        : AppColors.lightBackground;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
        border: const Border(top: BorderSide(color: AppColors.scannerHairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_saveError != null || !_canSave)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _canSave
                      ? _saveError!
                      : (_isAmountValid ? _companyError! : _amountError!),
                  textAlign: TextAlign.center,
                  style: AppTypography.caption(
                    color: AppColors.dangerOf(isDark),
                  ),
                ),
              ),
            ),
          FilledButton(
            onPressed: _canSave && !_saving && !_aiBusy ? _submit : null,
            style: FilledButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: onPrimary,
              disabledBackgroundColor: primary.withValues(alpha: 0.28),
              disabledForegroundColor: onPrimary.withValues(alpha: 0.6),
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_saving) ...[
                  SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: onPrimary,
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(
                    _saving
                        ? 'Kaydediliyor…'
                        : _saveError != null
                        ? 'Tekrar kaydet'
                        : 'Onayla ve kaydet',
                    style: AppTypography.headline(
                      color: _canSave ? onPrimary : primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
