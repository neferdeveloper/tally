import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../../widgets/ui/app_surfaces.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../transactions/widgets/thousands_separator_formatter.dart';
import '../models/budget_status.dart';
import '../widgets/budget_progress.dart';

/// Kategori başına aylık harcama limiti.
class BudgetsView extends StatelessWidget {
  const BudgetsView({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Get.find<SettingsController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppColors.primaryOf(isDark);
    final secondary = AppColors.secondaryOf(isDark);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text('Bütçe Limitleri', style: AppTypography.title2(color: primary)),
      ),
      body: Obx(() {
        final limits = Map<String, double>.of(settings.budgets);
        final symbol = settings.currencySymbol.value;
        final now = DateTime.now();
        final all = BudgetStatus.forMonth(
          {
            for (final c in CategoryConstants.expenseCategories)
              c.id: limits[c.id] ?? 0,
          },
          Get.find<TransactionRepository>().box.values,
          now,
        );
        final byId = {for (final s in all) s.categoryId: s};

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text(
              'Bir kategoriye dokunup aylık limit gir. Harcaman limitin '
              'yüzde 80\'ine gelince uyarılırsın.',
              style: AppTypography.caption(color: secondary),
            ),
            const SizedBox(height: 12),
            for (final category in CategoryConstants.expenseCategories)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  useOwnLayer: false,
                  padding: EdgeInsets.zero,
                  shape: const AppSuperellipse(borderRadius: 16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _edit(
                      context,
                      settings,
                      category.id,
                      category.name,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: limits.containsKey(category.id)
                          ? BudgetProgress(
                              status: byId[category.id]!,
                              symbol: symbol,
                            )
                          : Row(
                              children: [
                                Icon(category.icon, size: 16, color: category.color),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    category.name,
                                    style: AppTypography.body(color: primary),
                                  ),
                                ),
                                Text(
                                  'Bu ay ${CurrencyFormatter.format(byId[category.id]!.spent, symbol: symbol)}',
                                  style: AppTypography.caption(color: secondary),
                                ),
                                const SizedBox(width: 8),
                                Icon(CupertinoIcons.plus, size: 16, color: secondary),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }

  Future<void> _edit(
    BuildContext context,
    SettingsController settings,
    String categoryId,
    String name,
  ) async {
    final current = settings.budgets[categoryId];
    // Sonuç: yeni limit, 0 = kaldır, null = vazgeç.
    final result = await showDialog<double>(
      context: context,
      builder: (context) => _LimitDialog(name: name, current: current),
    );
    if (result == null) return;
    await settings.setBudget(categoryId, result);
  }
}

class _LimitDialog extends StatefulWidget {
  const _LimitDialog({required this.name, required this.current});

  final String name;
  final double? current;

  @override
  State<_LimitDialog> createState() => _LimitDialogState();
}

class _LimitDialogState extends State<_LimitDialog> {
  late final _text = TextEditingController(
    text: widget.current == null
        ? ''
        : CurrencyFormatter.formatWithoutSymbol(widget.current!),
  );
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final value = CurrencyFormatter.parse(_text.text.trim()) ?? 0;
    if (value <= 0) {
      setState(() => _error = 'Sıfırdan büyük bir tutar gir');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.name} limiti'),
      content: TextField(
        controller: _text,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: const [ThousandsSeparatorFormatter()],
        decoration: InputDecoration(
          labelText: 'Aylık limit',
          errorText: _error,
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        if (widget.current != null)
          TextButton(
            onPressed: () => Navigator.of(context).pop(0.0),
            child: const Text('Limiti kaldır'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        TextButton(onPressed: _save, child: const Text('Kaydet')),
      ],
    );
  }
}
