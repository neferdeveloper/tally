import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:gelir_gider_takip/widgets/ui/app_surfaces.dart';
import 'package:uuid/uuid.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../core/constants/company_presets.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/subscription.dart';
import '../../../data/models/transaction.dart';
import '../models/subscription_preset.dart';
import '../../transactions/widgets/thousands_separator_formatter.dart';

class AddEditSubscriptionSheet extends StatefulWidget {
  final Subscription? initialSubscription;
  final TransactionType initialType;

  const AddEditSubscriptionSheet({
    super.key,
    this.initialSubscription,
    this.initialType = TransactionType.expense,
  });

  static Future<Subscription?> show(
    BuildContext context, {
    Subscription? subscription,
    TransactionType initialType = TransactionType.expense,
  }) {
    return showModalBottomSheet<Subscription>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddEditSubscriptionSheet(
        initialSubscription: subscription,
        initialType: initialType,
      ),
    );
  }

  @override
  State<AddEditSubscriptionSheet> createState() => _AddEditSubscriptionSheetState();
}

class _AddEditSubscriptionSheetState extends State<AddEditSubscriptionSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  late final FocusNode _nameFocusNode;
  late final ScrollController _dayScrollController;

  String? _selectedCompanyName;
  late String _selectedCategoryId;
  late int _billingDay;
  late TransactionType _type;
  late bool _isInstallment;
  late final TextEditingController _countController;
  late final TextEditingController _nextController;
  bool _showAllPresets = false;

  static const int _collapsedPresetCount = 8;

  List<SubscriptionPreset> _matchingPresets = [];
  List<CompanyPreset> _matchingCompanies = [];

  @override
  void initState() {
    super.initState();
    final init = widget.initialSubscription;
    _nameController = TextEditingController(text: init?.name ?? '');
    _amountController = TextEditingController(
      text: init != null ? CurrencyFormatter.formatWithoutSymbol(init.amount) : '',
    );
    _nameFocusNode = FocusNode();
    _type = init?.type ?? widget.initialType;
    _selectedCompanyName = init?.companyName;
    _selectedCategoryId = init?.categoryId ??
        (_type == TransactionType.income
            ? CategoryConstants.incomeCategories.first.id
            : CategoryConstants.expenseCategories.first.id);
    _billingDay = init?.billingDay ?? DateTime.now().day;

    _isInstallment = init?.isInstallment ?? false;
    _countController = TextEditingController(
      text: init?.installmentCount?.toString() ?? '',
    );
    _nextController = TextEditingController(
      text: init?.isInstallment == true ? '${init!.installmentsPaid + 1}' : '1',
    );

    // Seçili güne yatay listede doğrudan kaydır
    final initialOffset = ((_billingDay - 1) * 52.0 - 40.0).clamp(0.0, 31 * 52.0);
    _dayScrollController = ScrollController(initialScrollOffset: initialOffset);

    _nameController.addListener(_onNameChanged);
  }

  @override
  void dispose() {
    _nameController.removeListener(_onNameChanged);
    _nameController.dispose();
    _amountController.dispose();
    _countController.dispose();
    _nextController.dispose();
    _nameFocusNode.dispose();
    _dayScrollController.dispose();
    super.dispose();
  }

  void _onNameChanged() {
    final query = _nameController.text.trim().toLowerCase();
    if (query.isEmpty) {
      if (_matchingPresets.isNotEmpty || _matchingCompanies.isNotEmpty) {
        setState(() {
          _matchingPresets = [];
          _matchingCompanies = [];
        });
      }
      return;
    }

    // Şablon ve şirket araması
    final matchedPresets = SubscriptionPreset.forType(_type).where((p) {
      if (p.name == 'Diğer' || p.name == 'Diğer Abonelik') return false;
      return p.name.toLowerCase().contains(query) ||
          (p.companyName?.toLowerCase().contains(query) ?? false);
    }).toList();

    final matchedCompanies = _type == TransactionType.expense
        ? CompanyPresets.search(query).take(4).toList()
        : <CompanyPreset>[];

    setState(() {
      _matchingPresets = matchedPresets;
      _matchingCompanies = matchedCompanies;
    });
  }

  void _setType(TransactionType type) {
    if (_type == type) return;
    final categories = type == TransactionType.income
        ? CategoryConstants.incomeCategories
        : CategoryConstants.expenseCategories;
    setState(() {
      _type = type;
      _selectedCategoryId = categories.first.id;
      _matchingPresets = [];
      _matchingCompanies = [];
    });
  }

  void _applyPreset(SubscriptionPreset preset) {
    if (preset.name == 'Diğer' || preset.name == 'Diğer Abonelik') {
      setState(() {
        _nameController.clear();
        _amountController.clear();
        _selectedCompanyName = null;
        _selectedCategoryId = _type == TransactionType.income
            ? 'diger_gelir'
            : 'diger_gider';
        _matchingPresets = [];
        _matchingCompanies = [];
      });
      _nameFocusNode.requestFocus();
      return;
    }

    setState(() {
      _nameController.text = preset.name;
      _selectedCompanyName = preset.companyName ?? preset.name;
      _selectedCategoryId = preset.defaultCategoryId;
      _matchingPresets = [];
      _matchingCompanies = [];
    });
    _nameFocusNode.unfocus();
  }

  void _applyCompanyPreset(CompanyPreset company) {
    setState(() {
      _nameController.text = company.name;
      _selectedCompanyName = company.name;
      final suggested = company.categoryFor(false);
      if (suggested != null) {
        _selectedCategoryId = suggested;
      }
      _matchingPresets = [];
      _matchingCompanies = [];
    });
    _nameFocusNode.unfocus();
  }

  void _onSave() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      Get.snackbar(
        'Eksik Bilgi',
        'Lütfen abonelik veya hizmet adı girin',
        snackPosition: SnackPosition.TOP,
        backgroundColor: const Color(0xFFFF3B30).withValues(alpha: 0.95),
        colorText: Colors.white,
        icon: const Icon(CupertinoIcons.exclamationmark_triangle_fill, color: Colors.white),
        margin: const EdgeInsets.all(12),
        borderRadius: 12,
        duration: const Duration(seconds: 3),
      );
      return;
    }

    final amount = CurrencyFormatter.parse(_amountController.text.trim()) ?? 0.0;
    if (amount <= 0) {
      Get.snackbar(
        'Geçersiz Tutar',
        'Lütfen aylık ödeme tutarını girin (örn: 149,90)',
        snackPosition: SnackPosition.TOP,
        backgroundColor: const Color(0xFFFF3B30).withValues(alpha: 0.95),
        colorText: Colors.white,
        icon: const Icon(CupertinoIcons.exclamationmark_triangle_fill, color: Colors.white),
        margin: const EdgeInsets.all(12),
        borderRadius: 12,
        duration: const Duration(seconds: 3),
      );
      return;
    }

    final installment = _isInstallment && _type == TransactionType.expense;
    final count = int.tryParse(_countController.text);
    final next = int.tryParse(_nextController.text);
    if (installment &&
        (count == null ||
            count < 2 ||
            count > 120 ||
            next == null ||
            next < 1 ||
            next > count + 1)) {
      Get.snackbar(
        'Taksit bilgisi eksik',
        'Toplam taksit 2 ile 120 arasında olmalı; sıradaki taksit toplamı geçemez.',
        snackPosition: SnackPosition.TOP,
        backgroundColor: const Color(0xFFFF3B30).withValues(alpha: 0.95),
        colorText: Colors.white,
        icon: const Icon(CupertinoIcons.exclamationmark_triangle_fill, color: Colors.white),
        margin: const EdgeInsets.all(12),
        borderRadius: 12,
        duration: const Duration(seconds: 3),
      );
      return;
    }
    final paid = installment ? next! - 1 : 0;
    final finished = installment && paid >= count!;
    final wasCompleted = widget.initialSubscription?.isCompleted ?? false;

    // İsme göre eşleşen hazır şablon varsa şirket adını otomatik ilişkilendir
    final matchedPreset = SubscriptionPreset.presets.firstWhereOrNull(
      (p) =>
          p.name != 'Diğer' &&
          p.name != 'Diğer Abonelik' &&
          (p.name.toLowerCase() == name.toLowerCase() ||
              (p.companyName?.toLowerCase() == name.toLowerCase())),
    );
    final finalCompanyName = _selectedCompanyName ?? matchedPreset?.companyName ?? name;

    final sub = Subscription(
      id: widget.initialSubscription?.id ?? const Uuid().v4(),
      name: name,
      amount: amount,
      billingDay: _billingDay,
      categoryId: _selectedCategoryId,
      companyName: finalCompanyName,
      isActive: !finished &&
          (wasCompleted || (widget.initialSubscription?.isActive ?? true)),
      installmentCount: installment ? count : null,
      installmentsPaid: paid,
      lastProcessedDate: widget.initialSubscription?.lastProcessedDate,
      createdDate: widget.initialSubscription?.createdDate ?? DateTime.now(),
      type: _type,
    );

    Navigator.of(context).pop(sub);
  }

  Widget _numberField(
    TextEditingController controller,
    String label,
    Color color,
  ) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(3),
      ],
      style: AppTypography.body(color: color),
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondaryColor = isDark ? AppColors.darkSecondary : AppColors.lightSecondary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final surfaceVariant = isDark ? AppColors.darkSurfaceVariant : AppColors.lightSurfaceVariant;
    final accentColor = isDark ? AppColors.darkAccent : AppColors.lightAccent;

    final isEdit = widget.initialSubscription != null;
    final mediaQuery = MediaQuery.of(context);
    final bottomInset = mediaQuery.viewInsets.bottom;
    final screenHeight = mediaQuery.size.height;
    final availableHeight = (screenHeight - bottomInset).clamp(300.0, screenHeight);

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          constraints: BoxConstraints(maxHeight: availableHeight * 0.90),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF161622) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Üst Tutamaç Çubuğu
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: secondaryColor.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // Başlık Satırı (Taşmayı önlemek için Expanded eklendi)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          isEdit
                              ? (_type == TransactionType.income
                                  ? 'Düzenli Geliri Düzenle'
                                  : 'Aboneliği Düzenle')
                              : (_type == TransactionType.income
                                  ? 'Yeni Düzenli Gelir'
                                  : 'Yeni Abonelik'),
                          style: AppTypography.title2(color: primaryColor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      AppIconButton(
                        useOwnLayer: false,
                        size: 32,
                        iconSize: 16,
                        icon: Icon(CupertinoIcons.xmark, color: secondaryColor),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Gelir / Gider türü
                  SizedBox(
                    height: 40,
                    child: AppSegmentedControl(
                      segments: const [
                        AppSegment(label: 'Düzenli Gider'),
                        AppSegment(label: 'Düzenli Gelir'),
                      ],
                      selectedIndex:
                          _type == TransactionType.income ? 1 : 0,
                      onSegmentSelected: (index) => _setType(
                        index == 1
                            ? TransactionType.income
                            : TransactionType.expense,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Popüler Hazır Şablonlar Çipleri (Yalnızca yeni eklerken)
                  if (!isEdit) ...[
                    Text(
                      'Popüler Hazır Şablonlar',
                      style: AppTypography.caption(color: secondaryColor).copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final preset in SubscriptionPreset.forType(_type).take(
                          _showAllPresets
                              ? SubscriptionPreset.forType(_type).length
                              : _collapsedPresetCount,
                        ))
                          Builder(builder: (context) {
                          final isOther = preset.name == 'Diğer' || preset.name == 'Diğer Abonelik';
                          final isSelected = isOther
                              ? (_nameController.text.isEmpty &&
                                  _selectedCategoryId ==
                                      (_type == TransactionType.income
                                          ? 'diger_gelir'
                                          : 'diger_gider'))
                              : _nameController.text == preset.name;

                          return ActionChip(
                            avatar: preset.logoAsset != null
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: Image.asset(preset.logoAsset!, width: 18, height: 18, fit: BoxFit.contain),
                                  )
                                : Icon(
                                    preset.fallbackIcon ?? CupertinoIcons.repeat,
                                    size: 16,
                                    color: isSelected ? Colors.white : (isOther ? accentColor : primaryColor),
                                  ),
                            label: Text(
                              preset.name,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected ? Colors.white : primaryColor,
                              ),
                            ),
                            backgroundColor: isSelected
                                ? accentColor
                                : (isOther
                                    ? accentColor.withValues(alpha: 0.12)
                                    : surfaceVariant),
                            side: isOther && !isSelected
                                ? BorderSide(color: accentColor.withValues(alpha: 0.35), width: 1)
                                : BorderSide.none,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            onPressed: () => _applyPreset(preset),
                          );
                          }),
                        if (SubscriptionPreset.forType(_type).length >
                            _collapsedPresetCount)
                          TextButton.icon(
                            onPressed: () => setState(
                              () => _showAllPresets = !_showAllPresets,
                            ),
                            icon: Icon(
                              _showAllPresets
                                  ? CupertinoIcons.chevron_up
                                  : CupertinoIcons.chevron_down,
                              size: 14,
                            ),
                            label: Text(
                              _showAllPresets
                                  ? 'Daha az'
                                  : 'Tümü (${SubscriptionPreset.forType(_type).length})',
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],

                  // İsim ve Tutar Giriş Kartı (Liquid GlassCard)
                  AppCard(
                    useOwnLayer: false,
                    padding: EdgeInsets.zero,
                    shape: const AppSuperellipse(borderRadius: 16),
                    child: Column(
                      children: [
                        TextField(
                          controller: _nameController,
                          focusNode: _nameFocusNode,
                          style: AppTypography.body(color: primaryColor),
                          decoration: InputDecoration(
                            labelText: _type == TransactionType.income
                                ? 'Gelir Adı'
                                : 'Abonelik / Ödeme Adı',
                            labelStyle: AppTypography.subhead(color: secondaryColor),
                            hintText: _type == TransactionType.income
                                ? 'Örn: Maaş, Kira Geliri, Freelance'
                                : 'Örn: Disney+, Netflix, Ev Kirası',
                            hintStyle: AppTypography.body(color: secondaryColor.withValues(alpha: 0.4)),
                            prefixIcon: Icon(CupertinoIcons.repeat, color: secondaryColor),
                            suffixIcon: _nameController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(CupertinoIcons.clear_circled_solid, size: 18),
                                    color: secondaryColor,
                                    onPressed: () {
                                      _nameController.clear();
                                      setState(() {
                                        _matchingPresets = [];
                                        _matchingCompanies = [];
                                      });
                                    },
                                  )
                                : null,
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          textCapitalization: TextCapitalization.words,
                        ),

                        // Yazdıkça beliren canlı öneri listesi
                        if (_matchingPresets.isNotEmpty || _matchingCompanies.isNotEmpty)
                          Container(
                            constraints: const BoxConstraints(maxHeight: 180),
                            margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                            decoration: BoxDecoration(
                              color: surfaceVariant.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isDark ? Colors.white12 : Colors.black12,
                              ),
                            ),
                            child: ListView(
                              shrinkWrap: true,
                              physics: const ClampingScrollPhysics(),
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              children: [
                                ..._matchingPresets.map((p) => InkWell(
                                      onTap: () => _applyPreset(p),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        child: Row(
                                          children: [
                                            if (p.logoAsset != null)
                                              Image.asset(p.logoAsset!, width: 22, height: 22, fit: BoxFit.contain)
                                            else
                                              Icon(p.fallbackIcon ?? CupertinoIcons.repeat, size: 20, color: accentColor),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                p.name,
                                                style: AppTypography.body(color: primaryColor).copyWith(fontWeight: FontWeight.w600),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )),
                                ..._matchingCompanies.map((c) => InkWell(
                                      onTap: () => _applyCompanyPreset(c),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        child: Row(
                                          children: [
                                            if (c.logoAsset != null)
                                              ClipRRect(
                                                borderRadius: BorderRadius.circular(4),
                                                child: Image.asset(c.logoAsset!, width: 22, height: 22, fit: BoxFit.contain),
                                              ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                c.name,
                                                style: AppTypography.body(color: primaryColor).copyWith(fontWeight: FontWeight.w600),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (c.categoryFor(false) != null) ...[
                                              const SizedBox(width: 8),
                                              Text(
                                                CategoryConstants.findById(c.categoryFor(false)!).name,
                                                style: AppTypography.caption(color: secondaryColor),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    )),
                              ],
                            ),
                          ),

                        Divider(color: surfaceVariant, height: 1),
                        TextField(
                          controller: _amountController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: const [ThousandsSeparatorFormatter()],
                          style: AppTypography.body(color: primaryColor).copyWith(fontWeight: FontWeight.w600),
                          decoration: InputDecoration(
                            labelText: _type == TransactionType.income
                                ? 'Aylık Gelir Tutarı'
                                : (_isInstallment ? 'Aylık Taksit Tutarı' : 'Aylık Tutar'),
                            labelStyle: AppTypography.subhead(color: secondaryColor),
                            hintText: '0,00',
                            hintStyle: AppTypography.body(color: secondaryColor.withValues(alpha: 0.4)),
                            prefixIcon: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              child: Text(
                                '₺',
                                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: accentColor),
                              ),
                            ),
                            suffixIcon: _amountController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(CupertinoIcons.clear_circled_solid, size: 18),
                                    color: secondaryColor,
                                    onPressed: () {
                                      _amountController.clear();
                                      setState(() {});
                                    },
                                  )
                                : null,
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          onChanged: (_) {
                            HapticFeedback.lightImpact().ignore();
                            setState(() {});
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (_type == TransactionType.expense) ...[
                    Material(
                      type: MaterialType.transparency,
                      child: SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Taksitli ödeme',
                        style: AppTypography.body(color: primaryColor),
                      ),
                      subtitle: Text(
                        'Son taksitten sonra kendiliğinden durur',
                        style: AppTypography.caption(color: secondaryColor),
                      ),
                      value: _isInstallment,
                      activeTrackColor: accentColor,
                      onChanged: (value) => setState(() => _isInstallment = value),
                    ),
                    ),
                    if (_isInstallment)
                      Row(
                        children: [
                          Expanded(
                            child: _numberField(_countController, 'Toplam taksit', primaryColor),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _numberField(_nextController, 'Sıradaki taksit', primaryColor),
                          ),
                        ],
                      ),
                  ],
                  const SizedBox(height: 20),

                  // Ödeme Günü Başlığı & Rozeti
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          _type == TransactionType.income
                              ? 'Yatış Günü'
                              : 'Ödeme Günü',
                          style: AppTypography.headline(color: primaryColor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      AppCard(
                        useOwnLayer: false,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        shape: const AppSuperellipse(borderRadius: 8),
                        child: Text(
                          'Her ayın $_billingDay. günü',
                          style: AppTypography.callout(color: accentColor).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _type == TransactionType.income
                        ? 'Gelirinizin hesabınıza yattığı günü seçin. O gün geldiğinde gelir otomatik olarak eklenir.'
                        : 'Kartınızdan veya hesabınızdan para hangi gün çekiliyorsa seçin. O gün geldiğinde harcamanız otomatik olarak eklenir.',
                    style: AppTypography.caption(color: secondaryColor),
                  ),
                  const SizedBox(height: 12),

                  // Gün Kaydırıcısı / Seçicisi (1 - 31)
                  SizedBox(
                    height: 48,
                    child: ListView.builder(
                      controller: _dayScrollController,
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: 31,
                      itemBuilder: (context, index) {
                        final day = index + 1;
                        final isSelected = day == _billingDay;
                        return GestureDetector(
                          onTap: () => setState(() => _billingDay = day),
                          child: AppCard(
                            useOwnLayer: false,
                            margin: const EdgeInsets.only(right: 8),
                            padding: EdgeInsets.zero,
                            shape: const AppSuperellipse(borderRadius: 12),
                            child: Container(
                              width: 44,
                              decoration: BoxDecoration(
                                color: isSelected ? accentColor : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '$day',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                  color: isSelected ? Colors.white : primaryColor,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Kategori Seçimi
                  Text(
                    'Kategori',
                    style: AppTypography.headline(color: primaryColor),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: (_type == TransactionType.income
                            ? CategoryConstants.incomeCategories
                            : CategoryConstants.expenseCategories)
                        .map((cat) {
                      final isSelected = cat.id == _selectedCategoryId;
                      return ChoiceChip(
                        showCheckmark: false,
                        avatar: Icon(cat.icon, size: 16, color: isSelected ? Colors.white : cat.color),
                        label: Text(cat.name),
                        selected: isSelected,
                        selectedColor: cat.color,
                        backgroundColor: surfaceColor,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : primaryColor,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                        ),
                        onSelected: (selected) {
                          if (selected) setState(() => _selectedCategoryId = cat.id);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),

                  // Kaydet Butonu (Liquid GlassCard & GlassButton)
                  AppButton.custom(
                    useOwnLayer: false,
                    shape: const AppSuperellipse(borderRadius: 16),
                    onTap: _onSave,
                    child: Container(
                      width: double.infinity,
                      height: 52,
                      decoration: BoxDecoration(
                        color: _type == TransactionType.income
                            ? AppColors.darkIncome
                            : accentColor,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isEdit ? CupertinoIcons.checkmark_alt : CupertinoIcons.add,
                              color: Colors.white,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isEdit
                                  ? 'Değişiklikleri Kaydet'
                                  : (_type == TransactionType.income
                                      ? 'Düzenli Geliri Başlat'
                                      : 'Aboneliği Başlat'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
