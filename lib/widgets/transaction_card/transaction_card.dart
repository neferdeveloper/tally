import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:gelir_gider_takip/widgets/ui/app_surfaces.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../core/constants/category_icons.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_helpers.dart';
import '../../data/models/transaction.dart';
import '../brand_avatar.dart';
import '../surface_card.dart';
import '../dialogs/delete_confirmation_dialog.dart';

class TransactionCard extends StatefulWidget {
  final Transaction transaction;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final String currencySymbol;
  /// Rapor listeleri kaydırma sırasında shader gerektirmeyen yüzeyi kullanır.
  final bool useGlass;

  const TransactionCard({
    super.key,
    required this.transaction,
    required this.onTap,
    required this.onDelete,
    this.currencySymbol = '₺',
    this.useGlass = true,
  });

  @override
  State<TransactionCard> createState() => _TransactionCardState();
}

class _TransactionCardState extends State<TransactionCard>
    with SingleTickerProviderStateMixin {
  double _dragExtent = 0.0;
  late final AnimationController _controller;
  Animation<double>? _animation;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 240),
        )..addListener(() {
          if (_animation != null) {
            setState(() {
              _dragExtent = _animation!.value;
            });
          }
        });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    _animation = Tween<double>(
      begin: _dragExtent,
      end: target,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark
        ? AppColors.darkPrimary
        : AppColors.lightPrimary;
    final secondaryColor = isDark
        ? AppColors.darkSecondary
        : AppColors.lightSecondary;
    final category = CategoryConstants.findById(widget.transaction.categoryId);

    final amountColor = widget.transaction.isIncome
        ? (isDark ? AppColors.darkIncome : AppColors.lightIncome)
        : (isDark ? AppColors.darkExpense : AppColors.lightExpense);

    final amountPrefix = widget.transaction.isIncome ? '+' : '-';
    final isDragging = _dragExtent > 0.5;

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (details) {
            if (details.primaryDelta! > 0 || _dragExtent > 0) {
              setState(() {
                _dragExtent = (_dragExtent + details.primaryDelta!).clamp(
                  0.0,
                  160.0,
                );
              });
            }
          },
          onHorizontalDragEnd: (details) async {
            if (_dragExtent > 75) {
              final shouldDelete = await DeleteConfirmationDialog.show(
                context,
                transaction: widget.transaction,
              );
              if (shouldDelete) {
                widget.onDelete();
              } else {
                _animateTo(0.0);
              }
            } else {
              _animateTo(0.0);
            }
          },
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              // Kart kaydırıldığında arka plan düz silme rengiyle dolar;
              // yuvarlatılmış köşelerin arkasında boşluk kalmaz.
              color: isDragging ? const Color(0xFFD93A2B) : null,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                children: [
                  // Arka plandaki Sil İkonu ve Metni
                  if (isDragging)
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 20),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(
                                CupertinoIcons.trash_fill,
                                color: Colors.white,
                                size: 22,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Sil',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // Öndeki Liquid Glass Kart
                  Transform.translate(
                    offset: Offset(_dragExtent, 0),
                    child: _surface(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: widget.onTap,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              // Logo / Avatar / Kategori İkonu
                              _buildLeading(
                                isDark,
                                category.color,
                                category.icon,
                              ),
                              const SizedBox(width: 14),

                              // Başlık ve Kategori Bilgisi
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.transaction.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.headline(
                                        color: primaryColor,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        Text(
                                          category.name,
                                          style: AppTypography.caption(
                                            color: secondaryColor,
                                          ),
                                        ),
                                        if (widget.transaction.companyName !=
                                                null &&
                                            widget
                                                .transaction
                                                .companyName!
                                                .isNotEmpty) ...[
                                          Text(
                                            ' • ',
                                            style: AppTypography.caption(
                                              color: secondaryColor,
                                            ),
                                          ),
                                          Flexible(
                                            child: Text(
                                              widget.transaction.companyName!,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTypography.caption(
                                                color: secondaryColor,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),

                              // Tutar ve Tarih
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '$amountPrefix${CurrencyFormatter.format(widget.transaction.amount, symbol: widget.currencySymbol)}',
                                    style: AppTypography.money(
                                      color: amountColor,
                                      size: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    DateHelpers.formatShort(
                                      widget.transaction.date,
                                    ),
                                    style: AppTypography.caption(
                                      color: secondaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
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

  Widget _surface({required Widget child}) {
    if (!widget.useGlass) {
      return SurfaceCard(
        padding: EdgeInsets.zero,
        borderRadius: 16,
        child: child,
      );
    }
    return AppCard(
      useOwnLayer: false,
      padding: EdgeInsets.zero,
      shape: const AppSuperellipse(borderRadius: 16),
      child: child,
    );
  }

  Widget _buildLeading(
    bool isDark,
    Color categoryColor,
    IconData categoryIcon,
  ) {
    return BrandAvatar(
      companyName: widget.transaction.companyName,
      title: widget.transaction.title,
      logoLocalPath: widget.transaction.logoLocalPath,
      categoryIcon: categoryIcon,
      categoryColor: categoryColor,
    );
  }
}
