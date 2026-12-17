import 'package:flutter/cupertino.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';

/// Aşamalar, tahminî bir yüzde veya süre yerine gerçek işlemle ilerler.
enum ScanStage {
  prepare('Belge hazırlanıyor'),
  read('Belge okunuyor'),
  review('Alanlar denetleniyor');

  const ScanStage(this.title);
  final String title;
}

class ScannerAnimationOverlay extends StatelessWidget {
  final Widget child;
  final bool isScanning;
  final String scanningText;
  final ScanStage stage;

  const ScannerAnimationOverlay({
    super.key,
    required this.child,
    required this.isScanning,
    this.scanningText = 'Fiş okunuyor…',
    this.stage = ScanStage.read,
  });

  @override
  Widget build(BuildContext context) {
    if (!isScanning) return child;
    final step = '${stage.index + 1} / ${ScanStage.values.length}';
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(child: child),
        const ColoredBox(color: AppColors.scannerScrim),
        SafeArea(
          minimum: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Semantics(
                liveRegion: true,
                excludeSemantics: true,
                label: '${stage.title}, $step. $scanningText',
                child: SingleChildScrollView(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.scannerSurface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.scannerHairline),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const CupertinoActivityIndicator(
                              radius: 9,
                              color: AppColors.scannerAccent,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                stage.title,
                                style: AppTypography.headline(
                                  color: AppColors.scannerOnSurface,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              step,
                              style: AppTypography.caption(
                                color: AppColors.scannerMuted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            for (final item in ScanStage.values) ...[
                              if (item.index > 0) const SizedBox(width: 6),
                              Expanded(
                                child: AnimatedContainer(
                                  duration: AppColors.uiTransition,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(4),
                                    color: item.index < stage.index
                                        ? AppColors.scannerReady
                                        : item == stage
                                        ? AppColors.scannerAccent
                                        : AppColors.scannerSurfaceRaised,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          scanningText,
                          style: AppTypography.footnote(
                            color: AppColors.scannerMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
