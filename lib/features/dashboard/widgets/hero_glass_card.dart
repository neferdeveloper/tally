import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../widgets/ui/app_motion.dart';
import '../../../widgets/ui/app_surfaces.dart';

/// Özet ekranında, seçili dönemin net bakiyesi ve gelir/gider dökümü.
class HeroGlassCard extends StatelessWidget {
  final double balance;
  final double income;
  final double expense;
  final String periodTitle;
  final String currencySymbol;

  /// Bugün dahil, seçili dönemin bitimine kalan takvim günü sayısı.
  final int daysRemaining;

  const HeroGlassCard({
    super.key,
    required this.balance,
    required this.income,
    required this.expense,
    required this.periodTitle,
    this.daysRemaining = 1,
    this.currencySymbol = '₺',
  });

  String _amount(double value) =>
      CurrencyFormatter.format(value, symbol: currencySymbol);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final secondary = AppColors.secondaryOf(dark);
    // Yuvarlama kalıntısı eksi sıfır veya sahte bir aşım göstermemeli.
    final net = (balance * 100).round() / 100;
    final negative = net < 0;
    final ink = negative ? AppColors.dangerOf(dark) : AppColors.primaryOf(dark);
    final String? detail;
    if (negative) {
      detail = income == 0
          ? 'Bu dönemde gelir kaydı yok.'
          : 'Giderler geliri ${_amount(-net)} aştı.';
    } else if (net > 0 && daysRemaining > 1) {
      detail =
          'Kalan $daysRemaining gün için günlük pay: ${_amount(net / daysRemaining)}';
    } else {
      detail = null;
    }

    return AppEntrance(
      child: AppCard(
        shape: const AppSuperellipse(borderRadius: 24),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  'Dönem bakiyesi',
                  style: AppTypography.footnote(
                    color: secondary,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  periodTitle,
                  style: AppTypography.footnote(color: secondary),
                ),
              ],
            ),
            const SizedBox(height: 4),
            // Ekran okuyucu, sayacın ara değerleri yerine sonucu bir kez okur.
            Semantics(
              label: _amount(net),
              excludeSemantics: true,
              child: AppCountUp(
                value: net,
                builder: (context, animated) => FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _amount(animated),
                    style: AppTypography.money(color: ink, size: 40),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1, color: AppColors.hairlineOf(dark)),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final incoming = _Metric(
                  label: 'Gelir',
                  value: _amount(income),
                  color: AppColors.incomeOf(dark),
                  icon: CupertinoIcons.arrow_down_left,
                );
                final outgoing = _Metric(
                  label: 'Gider',
                  value: _amount(expense),
                  color: AppColors.expenseOf(dark),
                  icon: CupertinoIcons.arrow_up_right,
                );
                if (constraints.maxWidth <
                    14 * MediaQuery.textScalerOf(context).scale(17)) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [incoming, const SizedBox(height: 12), outgoing],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: incoming),
                    const SizedBox(width: 12),
                    Expanded(child: outgoing),
                  ],
                );
              },
            ),
            if (detail != null) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(
                    negative
                        ? CupertinoIcons.exclamationmark_circle
                        : CupertinoIcons.calendar_today,
                    size: 16,
                    color: negative ? ink : secondary,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      detail,
                      style: AppTypography.footnote(
                        color: negative ? ink : secondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .10),
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(icon, size: 14, color: color),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.footnote(
                    color: AppColors.secondaryOf(dark),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTypography.money(color: color, size: 17),
            ),
          ),
        ],
      ),
    );
  }
}
