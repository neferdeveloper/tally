import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../data/repositories/logo_repository.dart';
import '../../../core/utils/currency_formatter.dart';

/// Logo isteğe bağlıdır. Yavaş ağ, para kaydını süresiz bekletmemeli.
Future<String?> optionalCompanyLogo(
  LogoRepository logos,
  String company,
) async {
  try {
    return await logos
        .getOrDownloadLogo(company)
        .timeout(const Duration(seconds: 2), onTimeout: () => null);
  } on Exception {
    return null;
  }
}

/// Kaydın hemen ardından ikinci bir dokunuşu ve geri gitmeyi engeller.
class TransactionFormGuard extends StatelessWidget {
  const TransactionFormGuard({
    super.key,
    required this.saving,
    required this.child,
  });

  final bool saving;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: AbsorbPointer(
      absorbing: saving,
      child: ExcludeFocus(excluding: saving, child: child),
    ),
  );
}

/// Ekran tuşlarına kadar kaydırıldığında tutar görünür ve okunur kalır.
class TransactionAmountHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const TransactionAmountHeader({
    super.key,
    required this.amount,
    required this.income,
    required this.invalid,
  });

  final String amount;
  final bool income;
  final bool invalid;

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = income ? AppColors.incomeOf(dark) : AppColors.expenseOf(dark);
    return SizedBox(
      height: preferredSize.height,
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Semantics(
            liveRegion: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '₺ $amount',
                  semanticsLabel: 'Tutar: $amount Türk lirası',
                  style: AppTypography.money(
                    color: invalid ? AppColors.dangerOf(dark) : ink,
                    size: 42,
                  ),
                ),
                if (invalid)
                  Text(
                    'Sıfırdan büyük bir tutar girin.',
                    style: AppTypography.subhead(
                      color: AppColors.dangerOf(dark),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TransactionSaveAction extends StatelessWidget {
  const TransactionSaveAction({
    super.key,
    required this.saving,
    required this.label,
    required this.onSave,
  });

  final bool saving;
  final String label;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppColors.accentOf(dark);
    final foreground = accent.computeLuminance() > 0.179
        ? Colors.black
        : Colors.white;
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: SizedBox(
        height: 48,
        width: 92,
        child: FilledButton(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            backgroundColor: accent,
            foregroundColor: foreground,
            disabledBackgroundColor: accent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: saving ? null : onSave,
          child: saving
              ? Semantics(
                  liveRegion: true,
                  child: SizedBox.square(
                    dimension: 21,
                    child: CircularProgressIndicator(
                      color: foreground,
                      strokeWidth: 2.5,
                      semanticsLabel: 'Kaydediliyor',
                    ),
                  ),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: AppTypography.headline(color: foreground),
                  ),
                ),
        ),
      ),
    );
  }
}

void showTransactionFeedback(
  BuildContext context,
  String message, {
  bool error = false,
  bool aboveNavigation = false,
  double? amount,
  String? detail,
}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final foreground = AppColors.surfaceOf(dark);
  if (error) {
    HapticFeedback.lightImpact().ignore();
  } else {
    HapticFeedback.mediumImpact().ignore();
  }
  final summary = [
    if (amount != null) CurrencyFormatter.format(amount),
    if (detail != null && detail.trim().isNotEmpty) detail.trim(),
  ].join(' · ');
  ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        margin: aboveNavigation
            ? const EdgeInsets.fromLTRB(16, 8, 16, 92)
            : null,
        duration: Duration(seconds: error ? 4 : 3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        backgroundColor: AppColors.primaryOf(dark),
        behavior: SnackBarBehavior.floating,
        content: Row(
          children: [
            Icon(
              error ? Icons.error_outline_rounded : Icons.check_circle_rounded,
              color: foreground,
              size: 26,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message,
                    style: AppTypography.headline(color: foreground),
                  ),
                  if (summary.isNotEmpty)
                    Text(
                      summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.subhead(
                        color: foreground.withValues(alpha: 0.85),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
}
