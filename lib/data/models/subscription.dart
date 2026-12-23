import 'package:hive/hive.dart';
import 'transaction.dart';

/// Aylık düzenli gelir (maaş, kira) veya düzenli gider (abonelik, fatura).
class Subscription extends HiveObject {
  String id;
  String name;
  double amount;
  int billingDay; // Her ayın hangi günü işleneceği (1 - 31)
  String categoryId;
  String? companyName; // Logo eşleştirme için (örn: "Netflix", "Spotify")
  bool isActive;
  DateTime? lastProcessedDate; // En son hangi ay/yıl için işlem oluşturulduğu
  DateTime createdDate;
  TransactionType type; // income | expense
  int? installmentCount; // Taksitli ödemede toplam taksit; süresizse null
  int installmentsPaid; // Kaydı oluşmuş (veya önceden ödenmiş) taksit sayısı

  Subscription({
    required this.id,
    required this.name,
    required this.amount,
    required this.billingDay,
    required this.categoryId,
    this.companyName,
    this.isActive = true,
    this.lastProcessedDate,
    required this.createdDate,
    this.type = TransactionType.expense,
    this.installmentCount,
    this.installmentsPaid = 0,
  });

  static const _unchanged = Object();

  bool get isInstallment => installmentCount != null;
  bool get isCompleted =>
      isInstallment && installmentsPaid >= installmentCount!;

  bool get isIncome => type == TransactionType.income;
  bool get isExpense => type == TransactionType.expense;

  DateTime billingDateFor(int year, int month) {
    final daysInMonth = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, billingDay.clamp(1, daysInMonth));
  }

  int daysUntilNextBilling({DateTime? referenceDate}) {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var due = billingDateFor(today.year, today.month);
    final processed = lastProcessedDate;
    final paidThisMonth =
        processed != null &&
        processed.year == today.year &&
        processed.month == today.month;
    if (due.isBefore(today) || paidThisMonth) {
      due = billingDateFor(today.year, today.month + 1);
    }
    return DateTime.utc(
      due.year,
      due.month,
      due.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  }

  Subscription copyWith({
    String? id,
    String? name,
    double? amount,
    int? billingDay,
    String? categoryId,
    String? companyName,
    bool? isActive,
    DateTime? lastProcessedDate,
    DateTime? createdDate,
    TransactionType? type,
    Object? installmentCount = _unchanged,
    int? installmentsPaid,
  }) {
    return Subscription(
      id: id ?? this.id,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      billingDay: billingDay ?? this.billingDay,
      categoryId: categoryId ?? this.categoryId,
      companyName: companyName ?? this.companyName,
      isActive: isActive ?? this.isActive,
      lastProcessedDate: lastProcessedDate ?? this.lastProcessedDate,
      createdDate: createdDate ?? this.createdDate,
      type: type ?? this.type,
      installmentCount: identical(installmentCount, _unchanged)
          ? this.installmentCount
          : installmentCount as int?,
      installmentsPaid: installmentsPaid ?? this.installmentsPaid,
    );
  }
}

class SubscriptionAdapter extends TypeAdapter<Subscription> {
  @override
  final int typeId = 2;

  @override
  Subscription read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Subscription(
      id: (fields[0] as String?) ?? '',
      name: (fields[1] as String?) ?? 'Abonelik',
      amount: (fields[2] as num?)?.toDouble() ?? 0.0,
      billingDay: (fields[3] as num?)?.toInt() ?? 1,
      categoryId: (fields[4] as String?) ?? 'diger_gider',
      companyName: fields[5] as String?,
      isActive: fields[6] as bool? ?? true,
      lastProcessedDate: fields[7] as DateTime?,
      createdDate: fields[8] as DateTime? ?? DateTime.now(),
      type: (fields[9] as num?)?.toInt() == TransactionType.income.index
          ? TransactionType.income
          : TransactionType.expense,
      installmentCount: (fields[10] as num?)?.toInt(),
      installmentsPaid: (fields[11] as num?)?.toInt() ?? 0,
    );
  }

  @override
  void write(BinaryWriter writer, Subscription obj) {
    writer
      ..writeByte(12)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.amount)
      ..writeByte(3)
      ..write(obj.billingDay)
      ..writeByte(4)
      ..write(obj.categoryId)
      ..writeByte(5)
      ..write(obj.companyName)
      ..writeByte(6)
      ..write(obj.isActive)
      ..writeByte(7)
      ..write(obj.lastProcessedDate)
      ..writeByte(8)
      ..write(obj.createdDate)
      ..writeByte(9)
      ..write(obj.type.index)
      ..writeByte(10)
      ..write(obj.installmentCount)
      ..writeByte(11)
      ..write(obj.installmentsPaid);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SubscriptionAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
