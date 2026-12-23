import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/utils/currency_formatter.dart';
import '../../data/models/subscription.dart';
import '../../data/repositories/subscription_repository.dart';
import '../settings/controllers/settings_controller.dart';

class PaymentReminder {
  const PaymentReminder({
    required this.at,
    required this.title,
    required this.body,
  });

  final DateTime at;
  final String title;
  final String body;
}

/// Ödeme gününden bir gün önce telefon bildirimi (yalnız Android).
abstract final class ReminderService {
  static const channel = MethodChannel('tally/reminders');
  static const int hour = 9;
  static const int monthsAhead = 3;
  static const int maxPending = 40;

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static List<PaymentReminder> plan(
    Iterable<Subscription> subscriptions,
    DateTime now, {
    String symbol = '₺',
  }) {
    final reminders = <PaymentReminder>[];
    for (final sub in subscriptions) {
      if (!sub.isActive || sub.isIncome) continue;
      var installment = sub.installmentsPaid;
      final last = sub.lastProcessedDate;
      for (var i = 0; i <= monthsAhead; i++) {
        final due = sub.billingDateFor(now.year, now.month + i);
        // Kaydı oluşmuş ay için hatırlatma gerekmez.
        if (last != null && !due.isAfter(last)) continue;
        if (sub.isInstallment && ++installment > sub.installmentCount!) break;
        final at = DateTime(due.year, due.month, due.day - 1, hour);
        if (!at.isAfter(now)) continue;
        final amount = CurrencyFormatter.format(sub.amount, symbol: symbol);
        reminders.add(
          PaymentReminder(
            at: at,
            title: 'Yarın ödeme günü',
            body: sub.isInstallment
                ? '${sub.name}: $amount (taksit $installment/${sub.installmentCount})'
                : '${sub.name}: $amount',
          ),
        );
      }
    }
    reminders.sort((a, b) => a.at.compareTo(b.at));
    return reminders.take(maxPending).toList();
  }

  /// Kurulu alarmları güncel kayıtlarla değiştirir. Ayar kapalıysa temizler.
  static Future<void> sync() async {
    if (!isSupported ||
        !Get.isRegistered<SettingsController>() ||
        !Get.isRegistered<SubscriptionRepository>()) {
      return;
    }
    final settings = Get.find<SettingsController>();
    // Ayar henüz okunmadıysa kurulu alarmlara dokunulmaz.
    if (!settings.settingsReady.value) return;
    try {
      final items = settings.paymentReminders.value
          ? plan(
              Get.find<SubscriptionRepository>().getAll(),
              DateTime.now(),
              symbol: settings.currencySymbol.value,
            )
          : const <PaymentReminder>[];
      await channel.invokeMethod<void>('replace', [
        for (final item in items)
          {
            'title': item.title,
            'body': item.body,
            'at': item.at.millisecondsSinceEpoch,
          },
      ]);
    } on MissingPluginException {
      // Test veya desteklenmeyen ortam.
    } on PlatformException catch (error) {
      debugPrint('Hatırlatma kurulamadı: $error');
    }
  }

  /// Android 13 ve sonrasında bildirim iznini ister.
  static Future<bool> requestPermission() async {
    if (!isSupported) return false;
    try {
      return await channel.invokeMethod<bool>('requestPermission') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
