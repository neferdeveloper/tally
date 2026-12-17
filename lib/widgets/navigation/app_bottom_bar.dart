import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class AppBottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AppBottomBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GlassTabBar.bottom(
      tabs: const [
        GlassTab(
          icon: Icon(CupertinoIcons.house),
          activeIcon: Icon(CupertinoIcons.house_fill),
          label: 'Özet',
        ),
        GlassTab(
          icon: Icon(CupertinoIcons.square_list),
          activeIcon: Icon(CupertinoIcons.square_list_fill),
          label: 'İşlemler',
        ),
        GlassTab(
          icon: Icon(CupertinoIcons.chart_pie),
          activeIcon: Icon(CupertinoIcons.chart_pie_fill),
          label: 'Raporlar',
        ),
        GlassTab(
          icon: Icon(CupertinoIcons.gear_alt),
          activeIcon: Icon(CupertinoIcons.gear_alt_fill),
          label: 'Ayarlar',
        ),
      ],
      selectedIndex: currentIndex,
      onTabSelected: onTap,
      horizontalPadding: 16,
      verticalPadding: 8,
      barHeight: 62,
    );
  }
}
