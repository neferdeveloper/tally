import 'package:get/get.dart';
import '../../../core/utils/logo_resolver.dart';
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

  /// Vadesi gelmiş ve bu ay henüz işlenmemiş abonelikleri tarar,
  /// her biri için otomatik bir harcama (Transaction) oluşturur.
  Future<List<Transaction>> checkAndProcessSubscriptions({
    DateTime? referenceDate,
  }) {
    return _pending ??= _process(
      referenceDate,
    ).whenComplete(() => _pending = null);
  }

  Future<List<Transaction>> _process(DateTime? referenceDate) async {
    final now = referenceDate ?? DateTime.now();
    final activeSubs = _subRepo.getActive();
    final generatedTransactions = <Transaction>[];

    for (final sub in activeSubs) {
      // Bu ayki ödeme günü (Ayın gün sayısını aşmayacak şekilde güvenli clamp)
      final dueDateTime = sub.billingDateFor(now.year, now.month);

      // Vade bugüne veya geçmiş bir güne denk geliyorsa
      final isDue = now.isAfter(dueDateTime) || _isSameDay(now, dueDateTime);

      if (isDue) {
        // Bu ay için daha önce işlem yapıldı mı?
        final alreadyProcessedThisMonth =
            sub.lastProcessedDate != null &&
            sub.lastProcessedDate!.year == now.year &&
            sub.lastProcessedDate!.month == now.month;

        if (!alreadyProcessedThisMonth) {
          // Sabit anahtar, yazım ile işlenme tarihinin kaydı arasında uygulama
          // kapanırsa yeniden denemede ikinci bir gider oluşmasını da önler.
          final transactionId =
              'subscription:${sub.id}:${now.year}-${now.month}';
          if (_txRepo.box.containsKey(transactionId)) {
            await _subRepo.update(sub.copyWith(lastProcessedDate: dueDateTime));
            continue;
          }
          final lookup = sub.companyName ?? sub.name;
          final logo =
              await CustomCompanyRepository().logoFor(lookup) ??
              LogoResolver.getLocalAssetLogo(lookup);
          final tx = Transaction(
            id: transactionId,
            amount: sub.amount,
            title: sub.isIncome
                ? '${sub.name} (Düzenli Gelir)'
                : '${sub.name} (Abonelik)',
            categoryId: sub.categoryId,
            date: dueDateTime,
            note: sub.isIncome
                ? 'Otomatik düzenli gelir kaydı'
                : 'Otomatik düzenli abonelik ödemesi',
            type: sub.type,
            companyName: lookup,
            logoLocalPath: logo,
          );

          await _txRepo.add(tx);
          await _subRepo.update(sub.copyWith(lastProcessedDate: dueDateTime));
          generatedTransactions.add(tx);
        }
      }
    }

    return generatedTransactions;
  }

  static bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}
