import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../data/models/category.dart';
import '../../data/models/transaction.dart';

abstract final class CategoryConstants {
  static const List<CategoryItem> expenseCategories = [
    CategoryItem(
      id: 'yemek',
      name: 'Yemek',
      icon: Icons.restaurant_rounded,
      color: Color(0xFFFF6B35),
      type: TransactionType.expense,
    ),
    CategoryItem(
      id: 'kafe',
      name: 'Kahve',
      icon: Icons.local_cafe_rounded,
      color: Color(0xFFA9714B),
      type: TransactionType.expense,
    ),
    CategoryItem(
      id: 'ulasim',
      name: 'Ulaşım',
      icon: CupertinoIcons.car_fill,
      color: Color(0xFF4A90D9),
      type: TransactionType.expense,
    ),
    CategoryItem(
      id: 'faturalar',
      name: 'Faturalar',
      icon: CupertinoIcons.doc_text_fill,
      color: Color(0xFF7B68EE),
      type: TransactionType.expense,
    ),
    CategoryItem(
      id: 'market',
      name: 'Market',
      icon: CupertinoIcons.cart_fill,
      color: Color(0xFF50C878),
      type: TransactionType.expense,
    ),
    CategoryItem(
      id: 'saglik',
      name: 'Sağlık',
      icon: CupertinoIcons.heart_fill,
      color: Color(0xFFFF4757),
      type: TransactionType.expense,
    ),
    CategoryItem(
      id: 'eglence',
      name: 'Eğlence',
      icon: CupertinoIcons.play_circle_fill,
      color: Color(0xFFFFA502),
      type: TransactionType.expense,
    ),
    CategoryItem(
      id: 'giyim',
      name: 'Giyim',
      icon: CupertinoIcons.bag_fill,
      color: Color(0xFFFF6B9D),
      type: TransactionType.expense,
    ),
    CategoryItem(
      id: 'egitim',
      name: 'Eğitim',
      icon: CupertinoIcons.book_fill,
      color: Color(0xFF3742FA),
      type: TransactionType.expense,
    ),
    CategoryItem(
      id: 'teknoloji',
      name: 'Teknoloji',
      icon: CupertinoIcons.device_phone_portrait,
      color: Color(0xFF2ED573),
      type: TransactionType.expense,
    ),
    CategoryItem(
      id: 'diger_gider',
      name: 'Diğer',
      icon: CupertinoIcons.ellipsis_circle_fill,
      color: Color(0xFF747D8C),
      type: TransactionType.expense,
    ),
  ];

  static const List<CategoryItem> incomeCategories = [
    CategoryItem(
      id: 'maas',
      name: 'Maaş',
      icon: CupertinoIcons.briefcase_fill,
      color: Color(0xFF2ED573),
      type: TransactionType.income,
    ),
    CategoryItem(
      id: 'freelance',
      name: 'Freelance',
      icon: CupertinoIcons.desktopcomputer,
      color: Color(0xFF1E90FF),
      type: TransactionType.income,
    ),
    CategoryItem(
      id: 'yatirim',
      name: 'Yatırım',
      icon: CupertinoIcons.graph_square_fill,
      color: Color(0xFFFFD700),
      type: TransactionType.income,
    ),
    CategoryItem(
      id: 'kira_geliri',
      name: 'Kira Geliri',
      icon: CupertinoIcons.house_fill,
      color: Color(0xFFFF6348),
      type: TransactionType.income,
    ),
    CategoryItem(
      id: 'diger_gelir',
      name: 'Diğer Gelir',
      icon: CupertinoIcons.plus_circle_fill,
      color: Color(0xFFA29BFE),
      type: TransactionType.income,
    ),
  ];

  static List<CategoryItem> get allCategories => [
        ...expenseCategories,
        ...incomeCategories,
      ];

  static CategoryItem findById(String id) {
    return allCategories.firstWhere(
      (c) => c.id == id,
      orElse: () => expenseCategories.last,
    );
  }
}
