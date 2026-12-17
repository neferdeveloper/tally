import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gelir_gider_takip/widgets/ui/app_surfaces.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/utils/logo_resolver.dart';
import '../../../data/models/transaction.dart';
import '../../../data/repositories/logo_repository.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../../widgets/brand_avatar.dart';
import '../widgets/category_selector.dart';
import '../widgets/custom_numpad.dart';
import '../widgets/transaction_feedback.dart';
import '../../../widgets/dialogs/delete_confirmation_dialog.dart';

class TransactionDetailView extends StatefulWidget {
  const TransactionDetailView({super.key});

  @override
  State<TransactionDetailView> createState() => _TransactionDetailViewState();
}

class _TransactionDetailViewState extends State<TransactionDetailView> {
  final TransactionRepository _repository = Get.find<TransactionRepository>();
  final LogoRepository _logoRepository = Get.find<LogoRepository>();

  late Transaction _transaction;
  bool _isEditing = false;
  bool _isSaving = false;
  bool _amountError = false;
  bool _showOcrExpanded = false;

  // Düzenleme Değişkenleri
  late String _amountStr;
  late String _selectedCategoryId;
  late TextEditingController _titleController;
  late TextEditingController _companyController;
  late TextEditingController _noteController;

  /// Düzenlemede seçilen özel logo. null = mevcut logo kalsın, '' = logo kaldırılsın.
  String? _customLogoOverride;

  @override
  void initState() {
    super.initState();
    _transaction = Get.arguments as Transaction;
    _amountStr = CurrencyFormatter.formatEntry(
      _transaction.amount.toStringAsFixed(2).replaceAll('.', ','),
    );
    _selectedCategoryId = _transaction.categoryId;
    _titleController = TextEditingController(text: _transaction.title);
    _companyController = TextEditingController(
      text: _transaction.companyName ?? '',
    );
    _noteController = TextEditingController(text: _transaction.note ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _companyController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  bool _onNumpadKey(String key) {
    final next = CurrencyFormatter.appendDigit(_amountStr, key);
    if (next == _amountStr) return false;
    setState(() {
      _amountStr = next;
      if (_amountError && (CurrencyFormatter.parse(_amountStr) ?? 0) > 0) {
        _amountError = false;
      }
    });
    return true;
  }

  bool _onBackspace() {
    final next = CurrencyFormatter.backspace(_amountStr);
    if (next == _amountStr) return false;
    setState(() => _amountStr = next);
    return true;
  }

  Future<void> _saveChanges() async {
    if (_isSaving) return;
    final amount = CurrencyFormatter.parse(_amountStr);
    if (amount == null || amount <= 0) {
      FocusScope.of(context).unfocus();
      setState(() => _amountError = true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);
    try {
      final company = _companyController.text.trim().isEmpty
          ? null
          : _companyController.text.trim();

      String? logoPath = _customLogoOverride ?? _transaction.logoLocalPath;
      if (_customLogoOverride == null && company != _transaction.companyName) {
        logoPath = company == null
            ? null
            : await optionalCompanyLogo(_logoRepository, company);
        if (!mounted) return;
      }
      if (logoPath != null && logoPath.isEmpty) logoPath = null;

      final updated = _transaction.copyWith(
        amount: amount,
        title: _titleController.text.trim().isEmpty
            ? _transaction.title
            : _titleController.text.trim(),
        categoryId: _selectedCategoryId,
        companyName: company,
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
        logoLocalPath: logoPath,
      );

      await _repository.update(updated);
      if (!mounted) return;
      setState(() {
        _transaction = updated;
        _isEditing = false;
        _customLogoOverride = null;
      });
    } catch (_) {
      if (mounted) {
        showTransactionFeedback(
          context,
          'Değişiklikler kaydedilemedi. Tekrar deneyin.',
          error: true,
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
    if (mounted) {
      showTransactionFeedback(
        context,
        'İşlem güncellendi.',
        amount: _transaction.amount,
        detail: _transaction.companyName ?? _transaction.title,
      );
    }
  }

  Future<void> _pickCustomLogo() async {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );
    final path = result?.files.single.path;
    if (path == null) return;
    final name = _companyController.text.trim().isNotEmpty
        ? _companyController.text.trim()
        : _titleController.text.trim();
    final saved = await LogoResolver.importCustomLogo(
      path,
      name.isEmpty ? 'logo' : name,
    );
    if (saved == null || !mounted) return;
    setState(() => _customLogoOverride = saved);
  }

  Future<void> _deleteTransaction() async {
    final confirm = await DeleteConfirmationDialog.show(
      context,
      transaction: _transaction,
    );

    if (confirm) {
      await _repository.delete(_transaction.id);
      Get.back();
    }
  }

  @override
  Widget build(BuildContext context) =>
      TransactionFormGuard(saving: _isSaving, child: _buildScaffold(context));

  Widget _buildScaffold(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark
        ? AppColors.darkPrimary
        : AppColors.lightPrimary;
    final secondaryColor = isDark
        ? AppColors.darkSecondary
        : AppColors.lightSecondary;
    final surfaceColor = isDark
        ? AppColors.darkSurface
        : AppColors.lightSurface;
    final category = CategoryConstants.findById(_transaction.categoryId);

    final amountColor = _transaction.isIncome
        ? (isDark ? AppColors.darkIncome : AppColors.lightIncome)
        : AppColors.expenseOf(isDark);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing ? 'İşlemi Düzenle' : 'İşlem Detayı',
          style: AppTypography.title2(color: primaryColor),
        ),
        bottom:
            !_isEditing ||
                (MediaQuery.viewInsetsOf(context).bottom > 0 && !_amountError)
            ? null
            : TransactionAmountHeader(
                amount: _amountStr,
                income: _transaction.isIncome,
                invalid: _amountError,
              ),
        actions: [
          if (!_isEditing) ...[
            Padding(
              padding: const EdgeInsets.only(right: 6.0),
              child: AppIconButton(
                useOwnLayer: true,
                size: 48,
                iconSize: 18,
                icon: const Icon(CupertinoIcons.pencil),
                onPressed: () => setState(() => _isEditing = true),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12.0),
              child: AppIconButton(
                useOwnLayer: true,
                size: 48,
                iconSize: 18,
                icon: Icon(
                  CupertinoIcons.delete,
                  color: isDark
                      ? AppColors.darkExpense
                      : AppColors.lightExpense,
                ),
                onPressed: _deleteTransaction,
              ),
            ),
          ] else ...[
            TransactionSaveAction(
              label: 'Bitti',
              saving: _isSaving,
              onSave: _saveChanges,
            ),
          ],
        ],
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          children: [
            const SizedBox(height: 16),

            // Şirket Logosu (büyük, merkezde) veya Kategori İkonu
            Center(
              child: Column(
                children: [
                  _buildLargeLogoOrIcon(isDark, category.color, category.icon),
                  if (_isEditing) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: _pickCustomLogo,
                          icon: Icon(
                            CupertinoIcons.photo,
                            size: 16,
                            color: isDark
                                ? AppColors.darkAccent
                                : AppColors.lightAccent,
                          ),
                          label: Text(
                            'Logo değiştir',
                            style: AppTypography.callout(
                              color: isDark
                                  ? AppColors.darkAccent
                                  : AppColors.lightAccent,
                            ),
                          ),
                        ),
                        if ((_customLogoOverride ??
                                _transaction.logoLocalPath) !=
                            null)
                          TextButton(
                            onPressed: () =>
                                setState(() => _customLogoOverride = ''),
                            child: Text(
                              'Kaldır',
                              style: AppTypography.callout(
                                color: isDark
                                    ? AppColors.darkExpense
                                    : AppColors.lightExpense,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (!_isEditing) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${_transaction.isIncome ? '+' : '-'}₺ ${CurrencyFormatter.formatWithoutSymbol(_transaction.amount)}',
                    style: AppTypography.money(color: amountColor, size: 38),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _transaction.title,
                style: AppTypography.title2(color: primaryColor),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                category.name,
                style: AppTypography.subhead(color: secondaryColor),
              ),
              const SizedBox(height: 24),
            ] else ...[
              const SizedBox(height: 12),
              CategorySelector(
                transactionType: _transaction.type,
                selectedCategoryId: _selectedCategoryId,
                onSelected: (id) => setState(() => _selectedCategoryId = id),
              ),
              const SizedBox(height: 16),
            ],

            // Detay / Düzenleme Alanları
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Material(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    if (_isEditing) ...[
                      TextField(
                        controller: _titleController,
                        style: AppTypography.body(color: primaryColor),
                        decoration: InputDecoration(
                          hintText: 'Başlık',
                          hintStyle: AppTypography.body(color: secondaryColor),
                          prefixIcon: Icon(
                            CupertinoIcons.text_quote,
                            color: secondaryColor,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                        ),
                        textCapitalization: TextCapitalization.sentences,
                      ),
                      Divider(
                        color: isDark
                            ? AppColors.darkSurfaceVariant
                            : AppColors.lightSurfaceVariant,
                        height: 1,
                      ),
                      TextField(
                        controller: _companyController,
                        style: AppTypography.body(color: primaryColor),
                        decoration: InputDecoration(
                          hintText: 'Şirket / Banka Adı',
                          hintStyle: AppTypography.body(color: secondaryColor),
                          prefixIcon: Icon(
                            CupertinoIcons.building_2_fill,
                            color: secondaryColor,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                        ),
                        textCapitalization: TextCapitalization.words,
                      ),
                      Divider(
                        color: isDark
                            ? AppColors.darkSurfaceVariant
                            : AppColors.lightSurfaceVariant,
                        height: 1,
                      ),
                      TextField(
                        controller: _noteController,
                        style: AppTypography.body(color: primaryColor),
                        decoration: InputDecoration(
                          hintText: 'Not',
                          hintStyle: AppTypography.body(color: secondaryColor),
                          prefixIcon: Icon(
                            CupertinoIcons.pencil,
                            color: secondaryColor,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                        ),
                        textCapitalization: TextCapitalization.sentences,
                      ),
                    ] else ...[
                      ListTile(
                        leading: Icon(
                          CupertinoIcons.calendar,
                          color: secondaryColor,
                        ),
                        title: Text(
                          'Tarih & Saat',
                          style: AppTypography.subhead(color: secondaryColor),
                        ),
                        subtitle: Text(
                          DateHelpers.formatFull(_transaction.date),
                          style: AppTypography.body(color: primaryColor),
                        ),
                      ),
                      if (_transaction.companyName != null &&
                          _transaction.companyName!.isNotEmpty) ...[
                        Divider(
                          color: isDark
                              ? AppColors.darkSurfaceVariant
                              : AppColors.lightSurfaceVariant,
                          height: 1,
                        ),
                        ListTile(
                          leading: Icon(
                            CupertinoIcons.building_2_fill,
                            color: secondaryColor,
                          ),
                          title: Text(
                            'Kurum / Şirket',
                            style: AppTypography.subhead(color: secondaryColor),
                          ),
                          subtitle: Text(
                            _transaction.companyName!,
                            style: AppTypography.body(color: primaryColor),
                          ),
                        ),
                      ],
                      if (_transaction.note != null &&
                          _transaction.note!.isNotEmpty) ...[
                        Divider(
                          color: isDark
                              ? AppColors.darkSurfaceVariant
                              : AppColors.lightSurfaceVariant,
                          height: 1,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                CupertinoIcons.pencil,
                                color: secondaryColor,
                                size: 20,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Not',
                                      style: AppTypography.caption(
                                        color: secondaryColor,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _transaction.note!,
                                      style: AppTypography.body(
                                        color: primaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),

            // Fiş Görseli (Eğer kaydedilmişse)
            if (_transaction.receiptLocalPath != null &&
                _transaction.receiptLocalPath!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Material(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(
                          CupertinoIcons.photo_on_rectangle,
                          color: secondaryColor,
                        ),
                        title: Text(
                          'Fiş Görseli',
                          style: AppTypography.headline(color: primaryColor),
                        ),
                      ),
                      Divider(
                        color: isDark
                            ? AppColors.darkSurfaceVariant
                            : AppColors.lightSurfaceVariant,
                        height: 1,
                      ),
                      Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(maxHeight: 300),
                        child: Image.file(
                          File(_transaction.receiptLocalPath!),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            // Ham OCR Metni (varsa, genişletilebilir section)
            if (_transaction.rawOcrText != null &&
                _transaction.rawOcrText!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Material(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(
                          CupertinoIcons.doc_text_search,
                          color: secondaryColor,
                        ),
                        title: Text(
                          'Fatura OCR Metni',
                          style: AppTypography.headline(color: primaryColor),
                        ),
                        trailing: Icon(
                          _showOcrExpanded
                              ? CupertinoIcons.chevron_up
                              : CupertinoIcons.chevron_down,
                          color: secondaryColor,
                          size: 18,
                        ),
                        onTap: () => setState(
                          () => _showOcrExpanded = !_showOcrExpanded,
                        ),
                      ),
                      if (_showOcrExpanded) ...[
                        Divider(
                          color: isDark
                              ? AppColors.darkSurfaceVariant
                              : AppColors.lightSurfaceVariant,
                          height: 1,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: SelectableText(
                            _transaction.rawOcrText!,
                            style: AppTypography.footnote(
                              color: secondaryColor,
                            ).copyWith(fontFamily: 'monospace'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],

            // Düzenleme Açıkken Custom Numpad
            if (_isEditing) ...[
              const SizedBox(height: 16),
              CustomNumpad(
                onKeyPressed: _onNumpadKey,
                onBackspace: _onBackspace,
              ),
            ],

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildLargeLogoOrIcon(
    bool isDark,
    Color categoryColor,
    IconData categoryIcon,
  ) {
    final override = _customLogoOverride;
    final path = override == ''
        ? null
        : (override ?? _transaction.logoLocalPath);
    final lookupName = _isEditing && _companyController.text.trim().isNotEmpty
        ? _companyController.text.trim()
        : (_transaction.companyName ?? _transaction.title);

    return BrandAvatar(
      companyName: lookupName,
      title: _isEditing ? _titleController.text : _transaction.title,
      logoLocalPath: path,
      categoryIcon: categoryIcon,
      categoryColor: categoryColor,
      size: 80,
    );
  }
}
