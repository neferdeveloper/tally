import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../../../app/routes/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../widgets/ui/app_surfaces.dart';
import '../controllers/home_shell_controller.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../dashboard/views/dashboard_view.dart';
import '../../reports/views/reports_view.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../settings/views/settings_view.dart';
import '../../settings/widgets/edit_name_dialog.dart';
import '../../transactions/views/transactions_list_view.dart';

class HomeShellView extends StatefulWidget {
  const HomeShellView({super.key});

  @override
  State<HomeShellView> createState() => _HomeShellViewState();
}

class _HomeShellViewState extends State<HomeShellView>
    with SingleTickerProviderStateMixin {
  int _tab = 0;
  late final HomeShellController _shell;
  late final Worker _tabWorker;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  bool _isFabOpen = false;
  late AnimationController _fabAnimController;
  late Animation<double> _fabAnimation;

  bool _greetingAsked = false;

  static const _tabs = [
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
  ];

  final List<Widget> _screens = const [
    DashboardView(),
    TransactionsListView(),
    ReportsView(),
    SettingsView(),
  ];

  @override
  void initState() {
    super.initState();
    _shell = Get.put(HomeShellController());
    _tabWorker = ever(_shell.tab, (index) {
      if (!mounted || index == _tab) return;
      _closeFab();
      setState(() => _tab = index);
    });
    _fabAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _fabAnimation = CurvedAnimation(
      parent: _fabAnimController,
      curve: Curves.easeOutBack,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _askGreetingIfNeeded());
  }

  Future<void> _askGreetingIfNeeded() async {
    if (_greetingAsked || !mounted) return;
    if (!Get.isRegistered<SettingsController>()) return;
    final settings = Get.find<SettingsController>();
    final ready = await settings.whenReady();
    if (!mounted || !ready || settings.greetingPrompted.value) return;
    _greetingAsked = true;
    final name = await EditNameDialog.show(
      context,
      currentName: settings.userName.value,
    );
    if (!mounted) return;
    await settings.setUserName(name ?? '');
  }

  @override
  void dispose() {
    _tabWorker.dispose();
    _fabAnimController.dispose();
    super.dispose();
  }

  void _toggleFab() {
    setState(() {
      _isFabOpen = !_isFabOpen;
      if (_isFabOpen) {
        _fabAnimController.forward();
      } else {
        _fabAnimController.reverse();
      }
    });
  }

  void _closeFab() {
    if (_isFabOpen) {
      setState(() {
        _isFabOpen = false;
        _fabAnimController.reverse();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark
        ? AppColors.darkPrimary
        : AppColors.lightPrimary;

    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          // Düz zemin; cam efekti yalnızca alt gezinme çubuğunda kalır.
          AppScaffold(
            background: ColoredBox(
              color: isDark
                  ? AppColors.darkBackground
                  : AppColors.lightBackground,
            ),
            body: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: MediaQuery.paddingOf(context).copyWith(bottom: 0),
                viewPadding: MediaQuery.viewPaddingOf(
                  context,
                ).copyWith(bottom: 0),
                viewInsets: EdgeInsets.zero,
              ),
              child: IndexedStack(
                index: _tab,
                children: List.generate(
                  _screens.length,
                  (index) => TickerMode(
                    enabled: index == _tab,
                    child: _screens[index],
                  ),
                ),
              ),
            ),
          ),

          // Alt bar klavyenin üstünde durur. GlassScaffold barı klavyeyle birlikte
          // ekranın dışına ittiği için bar burada, görünür kalacak şekilde durur.
          Positioned(
            left: 0,
            right: 0,
            bottom: keyboardInset,
            child: Material(
              color: Colors.transparent,
              child: GlassTabBar.bottom(
                tabs: _tabs,
                selectedIndex: _tab,
                // Seçili sekme artık belirgin: vurgu renginde dolgu + vurgu
                // renkli ikon. Önceden koyu gri bir pill vardı ve hangi
                // sekmede olunduğu okunmuyordu.
                indicatorColor: AppColors.accentOf(isDark).withValues(
                  alpha: isDark ? 0.26 : 0.16,
                ),
                selectedIconColor: AppColors.accentOf(isDark),
                unselectedIconColor: isDark
                    ? AppColors.darkSecondary
                    : AppColors.lightSecondary,
                selectedLabelColor: isDark
                    ? AppColors.darkPrimary
                    : AppColors.lightPrimary,
                unselectedLabelColor: isDark
                    ? AppColors.darkSecondary
                    : AppColors.lightSecondary,
                selectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                ),
                onTabSelected: (i) {
                  _closeFab();
                  setState(() => _tab = i);
                  _shell.tab.value = i;
                },
                horizontalPadding: 14,
                spacing: 12,
                barHeight: 66,
                extraButton: GlassTabBarExtraButton(
                  icon: AnimatedRotation(
                    turns: _isFabOpen ? 0.125 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(CupertinoIcons.add, size: 24),
                  ),
                  label: 'Ekle',
                  placement: GlassExtraButtonPlacement.right,
                  size: 64,
                  onTap: _toggleFab,
                ),
              ),
            ),
          ),

          // Tıklanınca Kapatan Şeffaf Arka Katman
          if (_isFabOpen)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeFab,
                child: Container(color: Colors.black.withValues(alpha: 0.20)),
              ),
            ),

          // + Butonunun Üzerinde Açılan 2 Liquid Glass Kutucuk
          if (_isFabOpen)
            Positioned(
              right: 18,
              bottom: keyboardInset + MediaQuery.paddingOf(context).bottom + 96,
              child: ScaleTransition(
                scale: _fabAnimation,
                alignment: Alignment.bottomRight,
                child: FadeTransition(
                  opacity: _fabAnimation,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Kutucuk 1: Fatura / Fiş Tara (Liquid Glass)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10.0),
                        child: AppButton.custom(
                          shape: const AppSuperellipse(borderRadius: 16),
                          onTap: () {
                            _closeFab();
                            Get.toNamed(AppRoutes.scanReceipt)?.then((_) {
                              if (Get.isRegistered<DashboardController>()) {
                                Get.find<DashboardController>().loadData();
                              }
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: (isDark
                                            ? AppColors.darkAction
                                            : AppColors.lightAction)
                                        .withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    CupertinoIcons.camera_viewfinder,
                                    size: 18,
                                    color: isDark
                                        ? AppColors.darkAction
                                        : AppColors.lightAction,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'Fatura Tara',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: primaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Kutucuk 2: Manuel Ekle (Liquid Glass)
                      AppButton.custom(
                        shape: const AppSuperellipse(borderRadius: 16),
                        onTap: () {
                          _closeFab();
                          Get.toNamed(AppRoutes.addTransaction)?.then((_) {
                            if (Get.isRegistered<DashboardController>()) {
                              Get.find<DashboardController>().loadData();
                            }
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: (isDark
                                          ? AppColors.darkIncome
                                          : AppColors.lightIncome)
                                      .withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  CupertinoIcons.pencil_ellipsis_rectangle,
                                  size: 18,
                                  color: isDark
                                      ? AppColors.darkIncome
                                      : AppColors.lightIncome,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Manuel Ekle',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: primaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
