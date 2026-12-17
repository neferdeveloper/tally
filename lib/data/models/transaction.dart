import 'package:hive/hive.dart';

part 'transaction.g.dart';
/// Aynı gündeki işlemleri gerçek kayıttan sonraya dizer.
///
/// Fiş tarihi çoğu zaman yalnızca gün taşır (00:00). Eski sıralama yalnızca
/// belge tarihine baktığı için yeni taranan fiş, o günün daha geç saatli
/// kayıtlarının altına düşüyordu. Burada önce belge anı, sonra kaydın kendi
/// oluşma anı karşılaştırılır.
int compareTransactionsRecentFirst(Transaction a, Transaction b) {
  final byDate = b.date.compareTo(a.date);
  if (byDate != 0) return byDate;
  final byCreated = b.createdAt.compareTo(a.createdAt);
  if (byCreated != 0) return byCreated;
  return b.id.compareTo(a.id);
}

@HiveType(typeId: 1)
enum TransactionType {
  @HiveField(0)
  income,

  @HiveField(1)
  expense,
}

@HiveType(typeId: 0)
class Transaction extends HiveObject {
  static const _unchanged = Object();
  @HiveField(0)
  String id;

  @HiveField(1)
  double amount;

  @HiveField(2)
  String title;

  @HiveField(3)
  String categoryId;

  @HiveField(4)
  DateTime date;

  @HiveField(5)
  String? note;

  @HiveField(6)
  TransactionType type; // income | expense

  @HiveField(7)
  String? companyName; // logo eşleştirme için

  @HiveField(8)
  String? logoLocalPath; // cihaza kaydedilen logo dosya yolu

  @HiveField(9)
  String? rawOcrText; // OCR'dan gelen ham metin

  @HiveField(10)
  String? receiptLocalPath; // Taranan fişin yerel dosya yolu

  /// Kaydın uygulamaya girdiği an. Fiş tarihi günüyle aynı olsa bile
  /// en son taranan işlem listede üstte kalır.
  @HiveField(11)
  DateTime createdAt;

  Transaction({
    required this.id,
    required this.amount,
    required this.title,
    required this.categoryId,
    required this.date,
    this.note,
    required this.type,
    this.companyName,
    this.logoLocalPath,
    this.rawOcrText,
    this.receiptLocalPath,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get isIncome => type == TransactionType.income;
  bool get isExpense => type == TransactionType.expense;

  Transaction copyWith({
    String? id,
    double? amount,
    String? title,
    String? categoryId,
    DateTime? date,
    Object? note = _unchanged,
    TransactionType? type,
    Object? companyName = _unchanged,
    Object? logoLocalPath = _unchanged,
    Object? rawOcrText = _unchanged,
    Object? receiptLocalPath = _unchanged,
    DateTime? createdAt,
  }) {
    return Transaction(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      title: title ?? this.title,
      categoryId: categoryId ?? this.categoryId,
      date: date ?? this.date,
      note: identical(note, _unchanged) ? this.note : note as String?,
      type: type ?? this.type,
      companyName: identical(companyName, _unchanged)
          ? this.companyName
          : companyName as String?,
      logoLocalPath: identical(logoLocalPath, _unchanged)
          ? this.logoLocalPath
          : logoLocalPath as String?,
      rawOcrText: identical(rawOcrText, _unchanged)
          ? this.rawOcrText
          : rawOcrText as String?,
      receiptLocalPath: identical(receiptLocalPath, _unchanged)
          ? this.receiptLocalPath
          : receiptLocalPath as String?,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
