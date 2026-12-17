import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'keypad_haptics.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';

class CustomNumpad extends StatefulWidget {
  /// Return true only when the amount actually changed.
  final bool Function(String) onKeyPressed;
  final bool Function() onBackspace;
  final VoidCallback? onDone;

  const CustomNumpad({
    super.key,
    required this.onKeyPressed,
    required this.onBackspace,
    this.onDone,
  });

  @override
  State<CustomNumpad> createState() => _CustomNumpadState();
}

class _CustomNumpadState extends State<CustomNumpad> {
  String? _pressed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark
        ? AppColors.darkPrimary
        : AppColors.lightPrimary;
    final buttonBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;

    final accent = AppColors.accentOf(isDark);
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      [',', '0', '⌫'],
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: rows.map((row) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: row.map((key) {
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: AnimatedScale(
                      scale: _pressed == key ? 0.94 : 1,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : Duration(milliseconds: _pressed == key ? 55 : 115),
                      curve: Curves.easeOut,
                      child: Semantics(
                        button: true,
                        child: Material(
                          color: buttonBg,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            enableFeedback: false,
                            borderRadius: BorderRadius.circular(14),
                            onHighlightChanged: (down) {
                              if (mounted && (down || _pressed == key)) {
                                setState(() => _pressed = down ? key : null);
                              }
                            },
                            highlightColor: accent.withValues(alpha: 0.25),
                            splashColor: accent.withValues(alpha: 0.18),
                            onTap: () {
                              if (MediaQuery.viewInsetsOf(context).bottom > 0) {
                                FocusScope.of(context).unfocus();
                              }
                              final changed = key == '⌫'
                                  ? widget.onBackspace()
                                  : widget.onKeyPressed(key);
                              if (changed) KeypadHaptics.pulse().ignore();
                            },
                            child: Container(
                              height: 52,
                              alignment: Alignment.center,
                              child: key == '⌫'
                                  ? Icon(
                                      CupertinoIcons.delete_left,
                                      semanticLabel: 'Son basamağı sil',
                                      color: primaryColor,
                                      size: 22,
                                    )
                                  : Text(
                                      key,
                                      semanticsLabel: key == ','
                                          ? 'Virgül'
                                          : key,
                                      style: AppTypography.title2(
                                        color: primaryColor,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        }).toList(),
      ),
    );
  }
}
