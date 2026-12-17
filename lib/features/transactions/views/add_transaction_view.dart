import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gelir_gider_takip/widgets/ui/app_surfaces.dart';
import 'package:uuid/uuid.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../core/constants/company_presets.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../data/models/custom_company.dart';
import '../../../data/models/transaction.dart';
import '../../../data/repositories/custom_company_repository.dart';
import '../../../data/repositories/logo_repository.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../widgets/category_selector.dart';
import '../widgets/custom_numpad.dart';
import '../widgets/transaction_feedback.dart';

class AddTransactionView extends StatefulWidget {
  const AddTransactionView({super.key});

  @override
  State<AddTransactionView> createState() => _AddTransactionViewState();
}

class _AddTransactionViewState extends State<AddTransactionView> {
  final TransactionRepository _repository = Get.find<TransactionRepository>();
  final LogoRepository _logoRepository = Get.find<LogoRepository>();
  final CustomCompanyRepository _customCompanies = CustomCompanyRepository();

  TransactionType _type = TransactionType.expense;
  String _amountStr = '0';
  late String _selectedCategoryId;
  DateTime _selectedDate = DateTime.now();

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _companyController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  final FocusNode _companyFocusNode = FocusNode();

  List<CompanyPreset> _matchingCompanyPresets = [];
  List<CustomCompany> _savedCompanies = [];
  bool _isCompanyFocused = false;
  bool _isSaving = false;
  bool _amountError = false;

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = CategoryConstants.expenseCategories.first.id;
    _companyController.addListener(_onCompanyTextChanged);
    _companyFocusNode.addListener(_onCompanyFocusChanged);
    _loadSavedCompanies();
  }

  Future<void> _loadSavedCompanies() async {
    final companies = await _customCompanies.getAll();
    if (!mounted) return;
    setState(() => _savedCompanies = companies);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _companyController.removeListener(_onCompanyTextChanged);
    _companyController.dispose();
    _companyFocusNode.removeListener(_onCompanyFocusChanged);
    _companyFocusNode.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _onCompanyTextChanged() {
    final query = _companyController.text;
    setState(() {
      if (query.trim().isEmpty) {
        _matchingCompanyPresets = [];
      } else {
        _matchingCompanyPresets = CompanyPresets.search(query);
      }
    });
  }

  void _onCompanyFocusChanged() {
    setState(() {
      _isCompanyFocused = _companyFocusNode.hasFocus;
    });
  }

  void _selectCompanyPreset(CompanyPreset preset) {
    setState(() {
      _companyController.text = preset.name;
      _matchingCompanyPresets = [];
      final suggested = preset.categoryFor(_type == TransactionType.income);
      if (suggested != null) {
        _selectedCategoryId = suggested;
      }
      if (_titleController.text.trim().isEmpty) {
        _titleController.text = preset.name;
      }
    });
    _companyFocusNode.unfocus();
  }

  void _selectSavedCompany(CustomCompany company) {
    setState(() {
      _companyController.text = company.name;
      _matchingCompanyPresets = [];
      if (_titleController.text.trim().isEmpty) {
        _titleController.text = company.name;
      }
    });
    _companyFocusNode.unfocus();
  }

  List<CustomCompany> get _visibleSavedCompanies {
    final query = _companyController.text.trim().toLowerCase();
    if (query.isEmpty) return _savedCompanies;
    return _savedCompanies
        .where((company) => company.name.toLowerCase().contains(query))
        .toList();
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

  Future<void> _saveTransaction() async {
    if (_isSaving) return;
    final amount = CurrencyFormatter.parse(_amountStr) ?? 0.0;
    if (amount <= 0) {
      FocusScope.of(context).unfocus();
      setState(() => _amountError = true);
      return;
    }

    final title = _titleController.text.trim().isEmpty
        ? CategoryConstants.findById(_selectedCategoryId).name
        : _titleController.text.trim();

    final companyName = _companyController.text.trim().isEmpty
        ? null
        : _companyController.text.trim();

    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);

    final note = _noteController.text.trim();
    final tx = Transaction(
      id: const Uuid().v4(),
      amount: amount,
      title: title,
      categoryId: _selectedCategoryId,
      date: _selectedDate,
      note: note.isEmpty ? null : note,
      type: _type,
      companyName: companyName,
    );

    try {
      if (companyName != null) {
        tx.logoLocalPath = await optionalCompanyLogo(
          _logoRepository,
          companyName,
        );
      }
      await _repository.add(tx);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showTransactionFeedback(
        context,
        'İşlem kaydedilemedi. Bilgileriniz korunuyor, tekrar deneyin.',
        error: true,
      );
      return;
    }
    if (!mounted) return;
    showTransactionFeedback(
      context,
      tx.isIncome ? 'Gelir kaydedildi.' : 'Gider kaydedildi.',
      aboveNavigation: true,
      amount: tx.amount,
      detail: tx.companyName ?? tx.title,
    );
    // Geri geçiş boyunca kilidi açık tut: hızlı ikinci dokunuş yeni kayıt açmasın.
    Navigator.of(context).pop(true);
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

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: Text(
          'Yeni İşlem',
          style: AppTypography.title2(color: primaryColor),
        ),
        leading: IconButton(
          icon: const Icon(CupertinoIcons.xmark),
          tooltip: 'Kapat',
          onPressed: _isSaving ? null : () => Get.back(),
        ),
        actions: [
          TransactionSaveAction(
            label: 'Kaydet',
            saving: _isSaving,
            onSave: _saveTransaction,
          ),
        ],
        bottom: MediaQuery.viewInsetsOf(context).bottom > 0 && !_amountError
            ? null
            : TransactionAmountHeader(
                amount: _amountStr,
                income: _type == TransactionType.income,
                invalid: _amountError,
              ),
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          children: [
            const SizedBox(height: 8),

            // İşlem Türü Seçici (Gider / Gelir - GlassSegmentedControl)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: AppSegmentedControl(
                height: 44,
                segments: const [
                  AppSegment(
                    label: 'Gider',
                    icon: Icon(CupertinoIcons.arrow_up_right),
                  ),
                  AppSegment(
                    label: 'Gelir',
                    icon: Icon(CupertinoIcons.arrow_down_left),
                  ),
                ],
                selectedIndex: _type == TransactionType.expense ? 0 : 1,
                onSegmentSelected: (i) {
                  setState(() {
                    if (i == 0) {
                      _type = TransactionType.expense;
                      _selectedCategoryId =
                          CategoryConstants.expenseCategories.first.id;
                    } else {
                      _type = TransactionType.income;
                      _selectedCategoryId =
                          CategoryConstants.incomeCategories.first.id;
                    }
                  });
                },
              ),
            ),
            const SizedBox(height: 20),

            // Kategori Seçici
            CategorySelector(
              transactionType: _type,
              selectedCategoryId: _selectedCategoryId,
              onSelected: (id) => setState(() => _selectedCategoryId = id),
            ),
            const SizedBox(height: 16),

            // Form Giriş Alanları (Liquid Glass KULLANILMAZ kuralına uygun)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Material(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    TextField(
                      controller: _titleController,
                      textCapitalization: TextCapitalization.sentences,
                      style: AppTypography.body(color: primaryColor),
                      decoration: InputDecoration(
                        hintText: 'Başlık (opsiyonel)',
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
                    ),
                    Divider(
                      color: isDark
                          ? AppColors.darkSurfaceVariant
                          : AppColors.lightSurfaceVariant,
                      height: 1,
                    ),
                    TextField(
                      controller: _companyController,
                      focusNode: _companyFocusNode,
                      textCapitalization: TextCapitalization.words,
                      style: AppTypography.body(color: primaryColor),
                      decoration: InputDecoration(
                        hintText: 'Şirket / Banka (Logo için)',
                        hintStyle: AppTypography.body(color: secondaryColor),
                        prefixIcon: Icon(
                          CupertinoIcons.building_2_fill,
                          color: secondaryColor,
                        ),
                        suffixIcon: _companyController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(
                                  CupertinoIcons.clear_circled_solid,
                                  size: 18,
                                ),
                                color: secondaryColor,
                                onPressed: () {
                                  _companyController.clear();
                                  setState(() {
                                    _matchingCompanyPresets = [];
                                  });
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                    ),

                    if (_visibleSavedCompanies.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(
                                left: 4,
                                bottom: 6,
                              ),
                              child: Text(
                                'Firmalarım',
                                style: AppTypography.caption(
                                  color: secondaryColor,
                                ).copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                            SizedBox(
                              height: 36,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: _visibleSavedCompanies.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (context, index) {
                                  final company = _visibleSavedCompanies[index];
                                  return ActionChip(
                                    avatar: ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: Image.file(
                                        File(company.logoPath),
                                        width: 18,
                                        height: 18,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                    label: Text(
                                      company.name,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: primaryColor,
                                      ),
                                    ),
                                    backgroundColor: isDark
                                        ? AppColors.darkSurfaceVariant
                                        : AppColors.lightSurfaceVariant,
                                    side: BorderSide.none,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    onPressed: () =>
                                        _selectSavedCompany(company),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),

                    // 1. Kullanıcı yazdıkça eşleşen öneriler (Canlı Arama Listesi)
                    if (_matchingCompanyPresets.isNotEmpty)
                      Container(
                        constraints: const BoxConstraints(maxHeight: 200),
                        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurfaceVariant.withValues(
                                  alpha: 0.65,
                                )
                              : AppColors.lightSurfaceVariant.withValues(
                                  alpha: 0.75,
                                ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark ? Colors.white12 : Colors.black12,
                          ),
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          itemCount: _matchingCompanyPresets.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: isDark
                                ? Colors.white10
                                : Colors.black.withValues(alpha: 0.06),
                          ),
                          itemBuilder: (context, index) {
                            final preset = _matchingCompanyPresets[index];
                            final suggestedId = preset.categoryFor(
                              _type == TransactionType.income,
                            );
                            final cat = suggestedId == null
                                ? null
                                : CategoryConstants.findById(suggestedId);
                            return InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => _selectCompanyPreset(preset),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 32,
                                      height: 32,
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? Colors.white.withValues(
                                                alpha: 0.08,
                                              )
                                            : Colors.black.withValues(
                                                alpha: 0.05,
                                              ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: preset.logoAsset == null
                                          ? const SizedBox.shrink()
                                          : ClipRRect(
                                              borderRadius: BorderRadius.circular(6),
                                              child: Image.asset(
                                                preset.logoAsset!,
                                                fit: BoxFit.contain,
                                              ),
                                            ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        preset.name,
                                        style:
                                            AppTypography.body(
                                              color: primaryColor,
                                            ).copyWith(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 15,
                                            ),
                                      ),
                                    ),
                                    if (cat != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: cat.color.withValues(
                                            alpha: 0.16,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          cat.name,
                                          style:
                                              AppTypography.caption(
                                                color: cat.color,
                                              ).copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      )
                    // 2. Kullanıcı alana odaklandığında ve henüz bir şey yazmadıysa: Popüler Hızlı Seçim
                    else if (_isCompanyFocused &&
                        _companyController.text.trim().isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(
                                left: 4,
                                bottom: 6,
                              ),
                              child: Text(
                                'Hızlı Seçim',
                                style: AppTypography.caption(
                                  color: secondaryColor,
                                ).copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                            SizedBox(
                              height: 36,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: CompanyPresets.popular.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (context, index) {
                                  final preset = CompanyPresets.popular[index];
                                  return ActionChip(
                                    avatar: preset.logoAsset == null
                                        ? null
                                        : ClipRRect(
                                            borderRadius: BorderRadius.circular(4),
                                            child: Image.asset(
                                              preset.logoAsset!,
                                              width: 18,
                                              height: 18,
                                              fit: BoxFit.contain,
                                            ),
                                          ),
                                    label: Text(
                                      preset.name,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: primaryColor,
                                      ),
                                    ),
                                    backgroundColor: isDark
                                        ? AppColors.darkSurfaceVariant
                                        : AppColors.lightSurfaceVariant,
                                    side: BorderSide.none,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    onPressed: () =>
                                        _selectCompanyPreset(preset),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    Divider(
                      color: isDark
                          ? AppColors.darkSurfaceVariant
                          : AppColors.lightSurfaceVariant,
                      height: 1,
                    ),
                    ListTile(
                      leading: Icon(
                        CupertinoIcons.calendar,
                        color: secondaryColor,
                      ),
                      title: Text(
                        DateHelpers.formatDateOnly(_selectedDate),
                        style: AppTypography.body(color: primaryColor),
                      ),
                      trailing: Icon(
                        CupertinoIcons.chevron_right,
                        size: 16,
                        color: secondaryColor,
                      ),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                          locale: const Locale('tr', 'TR'),
                        );
                        if (picked != null && mounted) {
                          setState(() => _selectedDate = picked);
                        }
                      },
                    ),
                    Divider(
                      color: isDark
                          ? AppColors.darkSurfaceVariant
                          : AppColors.lightSurfaceVariant,
                      height: 1,
                    ),
                    TextField(
                      controller: _noteController,
                      textCapitalization: TextCapitalization.sentences,
                      style: AppTypography.body(color: primaryColor),
                      decoration: InputDecoration(
                        hintText: 'Not ekle...',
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
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Custom Numpad (Sistem klavyesi yerine)
            CustomNumpad(onKeyPressed: _onNumpadKey, onBackspace: _onBackspace),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
