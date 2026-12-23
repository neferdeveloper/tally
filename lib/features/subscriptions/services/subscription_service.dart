import 'package:get/get.dart';
import '../../../core/utils/logo_resolver.dart';
import '../../../data/models/subscription.dart';
import '../../../data/models/transaction.dart';
import '../../../data/repositories/custom_company_repository.dart';
import '../../../data/repositories/subscription_repository.dart';
import '../../../data/repositories/transaction_repository.dart';

class SubscriptionService {
  final SubscriptionRepository _subRepo;
  final TransactionRepository _txRepo;
  Future<List<Transaction>>? _pending;

  SubscriptionService({
    SubscriptionRepository? subRepo,
    TransactionRepository? txRepo,
  }) : _subRepo = subRepo ?? Get.find<SubscriptionRepository>(),
       _txRepo = txRepo ?? Get.find<TransactionRepository>();

  /// En fazla bu kadar geçmiş ay geriye dönük işlenir.
  static const int maxBackfillMonths = 24;

  /// Vadesi gelmiş ama kaydı oluşmamış her ay için bir işlem üretir.
  /// Uygulama uzun süre açılmadıysa aradaki aylar da eklenir.
  Future<List<Transaction>> checkAndProcessSubscriptions({
    DateTime? referenceDate,
  }) {
    return _pending ??= _process(
      referenceDate,
    ).whenComplete(() => _pending = null);
  }

  Future<List<Transaction>> _process(DateTime? referenceDate) async {
    final now = referenceDate ?? DateTime.now();
    final generated = <Transaction>[];

    for (var sub in _subRepo.getActive()) {
      final last = sub.lastProcessedDate;
      var month = last != null
          ? DateTime(last.year, last.month + 1)
          : DateTime(sub.createdDate.year, sub.createdDate.month);
      final earliest = DateTime(now.year, now.month - maxBackfillMonths + 1);
      if (month.isBefore(earliest)) month = earliest;

      while (!sub.isCompleted) {
        final due = sub.billingDateFor(month.year, month.month);
        if (due.isAfter(now)) break;

        final number = sub.installmentsPaid + 1;
        // Sabit anahtar, yazım ile işlenme tarihinin kaydı arasında uygulama
        // kapanırsa yeniden denemede ikinci bir kayıt oluşmasını da önler.
        final id = 'subscription:${sub.id}:${month.year}-${month.month}';
        if (!_txRepo.box.containsKey(id)) {
          final tx = await _buildTransaction(sub, id, due, number);
          await _txRepo.add(tx);
          generated.add(tx);
        }

        sub = sub.copyWith(
          lastProcessedDate: due,
          installmentsPaid: sub.isInstallment ? number : 0,
        );
        if (sub.isCompleted) sub = sub.copyWith(isActive: false);
        await _subRepo.update(sub);
        month = DateTime(month.year, month.month + 1);
      }
    }

    return generated;
  }

  Future<Transaction> _buildTransaction(
    Subscription sub,
    String id,
    DateTime due,
    int number,
  ) async {
    final lookup = sub.companyName ?? sub.name;
    final logo =
        await CustomCompanyRepository().logoFor(lookup) ??
        LogoResolver.getLocalAssetLogo(lookup);
    final label = sub.isInstallment
        ? 'Taksit $number/${sub.installmentCount}'
        : (sub.isIncome ? 'Düzenli Gelir' : 'Abonelik');
    return Transaction(
      id: id,
      amount: sub.amount,
      title: '${sub.name} ($label)',
      categoryId: sub.categoryId,
      date: due,
      note: sub.isInstallment
          ? 'Otomatik taksit kaydı'
          : sub.isIncome
          ? 'Otomatik düzenli gelir kaydı'
          : 'Otomatik düzenli abonelik ödemesi',
      type: sub.type,
      companyName: lookup,
      logoLocalPath: logo,
    );
  }
}
