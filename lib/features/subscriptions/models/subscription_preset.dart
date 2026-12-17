import 'package:flutter/cupertino.dart';

import '../../../data/models/transaction.dart';

class SubscriptionPreset {
  final String name;
  final String? companyName;
  final double defaultAmount;
  final String defaultCategoryId;
  final String? logoAsset;
  final IconData? fallbackIcon;
  final TransactionType type;

  const SubscriptionPreset({
    required this.name,
    this.companyName,
    required this.defaultAmount,
    required this.defaultCategoryId,
    this.logoAsset,
    this.fallbackIcon,
    this.type = TransactionType.expense,
  });

  static List<SubscriptionPreset> forType(TransactionType type) {
    return presets.where((p) => p.type == type).toList();
  }

  static const List<SubscriptionPreset> incomePresets = [
    SubscriptionPreset(
      name: 'Maaş',
      companyName: 'Maaş',
      defaultAmount: 0,
      defaultCategoryId: 'maas',
      fallbackIcon: CupertinoIcons.briefcase_fill,
      type: TransactionType.income,
    ),
    SubscriptionPreset(
      name: 'Kira Geliri',
      companyName: 'Kira Geliri',
      defaultAmount: 0,
      defaultCategoryId: 'kira_geliri',
      fallbackIcon: CupertinoIcons.house_fill,
      type: TransactionType.income,
    ),
    SubscriptionPreset(
      name: 'Freelance',
      companyName: 'Freelance',
      defaultAmount: 0,
      defaultCategoryId: 'freelance',
      fallbackIcon: CupertinoIcons.desktopcomputer,
      type: TransactionType.income,
    ),
    SubscriptionPreset(
      name: 'Emekli Maaşı',
      companyName: 'Emekli Maaşı',
      defaultAmount: 0,
      defaultCategoryId: 'diger_gelir',
      fallbackIcon: CupertinoIcons.person_crop_circle_fill,
      type: TransactionType.income,
    ),
    SubscriptionPreset(
      name: 'Temettü / Yatırım',
      companyName: 'Yatırım',
      defaultAmount: 0,
      defaultCategoryId: 'yatirim',
      fallbackIcon: CupertinoIcons.graph_square_fill,
      type: TransactionType.income,
    ),
  ];

  static const List<SubscriptionPreset> presets = [
    SubscriptionPreset(
      name: 'Diğer Abonelik',
      companyName: null,
      defaultAmount: 0.0,
      defaultCategoryId: 'diger_gider',
      fallbackIcon: CupertinoIcons.plus_circle_fill,
    ),
    SubscriptionPreset(
      name: 'Netflix',
      companyName: 'Netflix',
      defaultAmount: 149.99,
      defaultCategoryId: 'eglence',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Spotify',
      companyName: 'Spotify',
      defaultAmount: 59.99,
      defaultCategoryId: 'eglence',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'YouTube Premium',
      companyName: 'YouTube',
      defaultAmount: 79.99,
      defaultCategoryId: 'eglence',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Apple / iCloud',
      companyName: 'Apple',
      defaultAmount: 39.99,
      defaultCategoryId: 'teknoloji',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Amazon Prime',
      companyName: 'Amazon',
      defaultAmount: 39.00,
      defaultCategoryId: 'eglence',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Disney+',
      companyName: 'Disney',
      defaultAmount: 134.99,
      defaultCategoryId: 'eglence',
      fallbackIcon: CupertinoIcons.play_rectangle_fill,
    ),
    SubscriptionPreset(
      name: 'BluTV / Gain',
      companyName: 'BluTV',
      defaultAmount: 99.90,
      defaultCategoryId: 'eglence',
      fallbackIcon: CupertinoIcons.tv_fill,
    ),
    SubscriptionPreset(
      name: 'Turkcell Fatura',
      companyName: 'Turkcell',
      defaultAmount: 250.00,
      defaultCategoryId: 'faturalar',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Vodafone Fatura',
      companyName: 'Vodafone',
      defaultAmount: 230.00,
      defaultCategoryId: 'faturalar',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Türk Telekom İnternet',
      companyName: 'Türk Telekom',
      defaultAmount: 350.00,
      defaultCategoryId: 'faturalar',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Ev Kirası',
      defaultAmount: 15000.00,
      defaultCategoryId: 'faturalar',
      fallbackIcon: CupertinoIcons.house_fill,
    ),
    SubscriptionPreset(
      name: 'Apartman Aidatı',
      defaultAmount: 750.00,
      defaultCategoryId: 'faturalar',
      fallbackIcon: CupertinoIcons.building_2_fill,
    ),
    SubscriptionPreset(
      name: 'Spor Salonu',
      defaultAmount: 1200.00,
      defaultCategoryId: 'saglik',
      fallbackIcon: CupertinoIcons.flame_fill,
    ),
    SubscriptionPreset(
      name: 'ChatGPT / Yapay Zeka',
      companyName: 'OpenAI',
      defaultAmount: 650.00,
      defaultCategoryId: 'teknoloji',
      fallbackIcon: CupertinoIcons.sparkles,
    ),
    ...incomePresets,
  ];
}
