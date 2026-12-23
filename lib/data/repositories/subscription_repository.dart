import 'package:hive/hive.dart';
import '../models/subscription.dart';

class SubscriptionRepository {
  static const String boxName = 'subscriptions_box';
  Box<Subscription>? _box;

  Future<void> init() async {
    if (!Hive.isBoxOpen(boxName)) {
      _box = await Hive.openBox<Subscription>(boxName);
    } else {
      _box = Hive.box<Subscription>(boxName);
    }
  }

  Box<Subscription> get _safeBox {
    if (_box != null && _box!.isOpen) return _box!;
    if (Hive.isBoxOpen(boxName)) {
      _box = Hive.box<Subscription>(boxName);
      return _box!;
    }
    throw StateError(
      'SubscriptionRepository box is not open. Call init() first.',
    );
  }

  Box<Subscription> get box => _safeBox;

  List<Subscription> getAll() {
    final list = _safeBox.values.toList();
    list.sort((a, b) => a.billingDay.compareTo(b.billingDay));
    return list;
  }

  List<Subscription> getActive() {
    return getAll().where((s) => s.isActive).toList();
  }

  Future<void> add(Subscription sub) async {
    if (sub.id.trim().isEmpty ||
        sub.name.trim().isEmpty ||
        !sub.amount.isFinite ||
        sub.amount <= 0 ||
        sub.billingDay < 1 ||
        sub.billingDay > 31 ||
        (sub.installmentCount != null &&
            (sub.installmentCount! < 1 || sub.installmentCount! > 120)) ||
        sub.installmentsPaid < 0) {
      throw ArgumentError(
        'Geçerli bir abonelik adı, tutarı ve ödeme günü gereklidir.',
      );
    }
    await _safeBox.put(sub.id, sub);
  }

  Future<void> update(Subscription sub) async {
    await add(sub);
  }

  Future<void> delete(String id) async {
    await _safeBox.delete(id);
  }

  Future<void> clearAll() async {
    await _safeBox.clear();
  }

  double getTotalMonthlyExpense() {
    return getActive()
        .where((s) => s.isExpense)
        .fold(0.0, (sum, s) => sum + s.amount);
  }

  double getTotalMonthlyIncome() {
    return getActive()
        .where((s) => s.isIncome)
        .fold(0.0, (sum, s) => sum + s.amount);
  }

  Subscription? getById(String id) {
    return _safeBox.get(id);
  }
}
