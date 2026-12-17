import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'app/bindings/initial_binding.dart';
import 'app/routes/app_pages.dart';
import 'app/theme/app_theme.dart';
import 'data/models/subscription.dart';
import 'data/models/transaction.dart';
import 'data/repositories/logo_repository.dart';
import 'data/repositories/subscription_repository.dart';
import 'data/repositories/transaction_repository.dart';
import 'features/dashboard/controllers/dashboard_controller.dart';
import 'features/settings/controllers/settings_controller.dart';
import 'features/subscriptions/controllers/subscription_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Paralel Başlatma (Cold-start ve açılış süresi optimizasyonu)
  await Future.wait([
    initializeDateFormatting('tr_TR', null),
    LiquidGlassWidgets.initialize(),
    Hive.initFlutter(),
  ]);

  // 2. Model Adaptörlerini Kaydetme (güvenli kontrol ile)
  if (!Hive.isAdapterRegistered(0)) {
    Hive.registerAdapter(TransactionAdapter());
  }
  if (!Hive.isAdapterRegistered(1)) {
    Hive.registerAdapter(TransactionTypeAdapter());
  }
  if (!Hive.isAdapterRegistered(2)) {
    Hive.registerAdapter(SubscriptionAdapter());
  }

  // 3. Çekirdek Repository'leri Paralel Başlatma
  final transactionRepo = TransactionRepository();
  final subRepo = SubscriptionRepository();
  await Future.wait([
    transactionRepo.init(),
    subRepo.init(),
  ]);

  Get.put<TransactionRepository>(transactionRepo, permanent: true);
  Get.put<SubscriptionRepository>(subRepo, permanent: true);
  Get.put<LogoRepository>(LogoRepository(), permanent: true);

  // 4. Ana Controller'ları doğrudan kaydet
  Get.put<DashboardController>(DashboardController(), permanent: true);
  Get.put<SettingsController>(SettingsController(), permanent: true);
  final subController = Get.put<SubscriptionController>(SubscriptionController(), permanent: true);

  // 5. İlk render çerçevesini geciktirmeden vadesi gelmiş abonelikleri işle
  WidgetsBinding.instance.addPostFrameCallback((_) {
    Get.find<SettingsController>().applyStoredTheme();
    subController.processDueSubscriptions();
  });

  runApp(LiquidGlassWidgets.wrap(
    child: const HarcamaTakipApp(),
  ));
}

class HarcamaTakipApp extends StatefulWidget {
  const HarcamaTakipApp({super.key});

  @override
  State<HarcamaTakipApp> createState() => _HarcamaTakipAppState();
}

class _HarcamaTakipAppState extends State<HarcamaTakipApp>
    with WidgetsBindingObserver {
  Timer? _recurringTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Uygulama açık kalsa bile ay dönümünde / gün değişiminde vadesi gelen
    // düzenli gelir ve giderler işlenir.
    _recurringTimer = Timer.periodic(
      const Duration(minutes: 30),
      (_) => _processRecurring(),
    );
  }

  @override
  void dispose() {
    _recurringTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _processRecurring();
    }
  }

  Future<void> _processRecurring() async {
    if (!Get.isRegistered<SubscriptionController>()) return;
    await Get.find<SubscriptionController>().processDueSubscriptions();
  }

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Gelir Gider',
      debugShowCheckedModeBanner: false,
      locale: const Locale('tr', 'TR'),
      fallbackLocale: const Locale('tr', 'TR'),
      supportedLocales: const [
        Locale('tr', 'TR'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      initialRoute: AppPages.initial,
      getPages: AppPages.routes,
      initialBinding: InitialBinding(),
    );
  }
}
