import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/category_icons.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/transaction.dart';
import '../../../widgets/transaction_card/transaction_card.dart';

/// Kategori satırının hemen altında açılan, uzun listelerde de sınırlı panel.
class ReportCategoryTransactions extends StatefulWidget {
  const ReportCategoryTransactions({
    super.key,
    required this.categoryId,
    required this.transactions,
    required this.total,
    required this.currencySymbol,
    required this.onOpen,
    required this.onDelete,
  });

  final String categoryId;
  final List<Transaction> transactions;
  final double total;
  final String currencySymbol;
  final ValueChanged<Transaction> onOpen;
  final ValueChanged<String> onDelete;

  @override
  State<ReportCategoryTransactions> createState() =>
      _ReportCategoryTransactionsState();
}

class _ReportCategoryTransactionsState
    extends State<ReportCategoryTransactions> {
  // İç liste, sayfanın PageStorage kaydırma konumunu devralmamalıdır.
  final _listController = ScrollController(keepScrollOffset: false);
  final _headerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final headerContext = _headerKey.currentContext;
      if (!mounted || headerContext == null) return;
      Scrollable.ensureVisible(
        headerContext,
        alignment: 0.15,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
      );
    });
  }

  @override
  void dispose() {
    _listController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final category = CategoryConstants.findById(widget.categoryId);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondary = isDark
        ? AppColors.darkSecondary
        : AppColors.lightSecondary;
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            key: _headerKey,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${category.name} Harcamaları',
                    style: AppTypography.headline(color: primary),
                  ),
                  Text(
                    '${widget.transactions.length} işlem • ${CurrencyFormatter.format(widget.total, symbol: widget.currencySymbol)}',
                    style: AppTypography.footnote(color: secondary),
                  ),
                ],
              ),
            ),
          ),
          if (widget.transactions.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Bu kategoride işlem bulunmuyor'),
            )
          else
            SizedBox(
              height: math.min(
                340,
                widget.transactions.length *
                    MediaQuery.textScalerOf(context).scale(100),
              ),
              child: Scrollbar(
                controller: _listController,
                child: ListView.builder(
                  key: ValueKey('category-transactions-${widget.categoryId}'),
                  controller: _listController,
                  primary: false,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  itemCount: widget.transactions.length,
                  itemBuilder: (context, index) {
                    final tx = widget.transactions[index];
                    return TransactionCard(
                      key: ValueKey(tx.id),
                      useGlass: false,
                      transaction: tx,
                      onTap: () => widget.onOpen(tx),
                      onDelete: () => widget.onDelete(tx.id),
                      currencySymbol: widget.currencySymbol,
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
