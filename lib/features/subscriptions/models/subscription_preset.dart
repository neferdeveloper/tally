import 'package:flutter/cupertino.dart';

import '../../../data/models/transaction.dart';

class SubscriptionPreset {
  final String name;
  final String? companyName;
  final String defaultCategoryId;
  final String? logoAsset;
  final IconData? fallbackIcon;
  final TransactionType type;

  const SubscriptionPreset({
    required this.name,
    this.companyName,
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
      defaultCategoryId: 'maas',
      fallbackIcon: CupertinoIcons.briefcase_fill,
      type: TransactionType.income,
    ),
    SubscriptionPreset(
      name: 'Kira Geliri',
      companyName: 'Kira Geliri',
      defaultCategoryId: 'kira_geliri',
      fallbackIcon: CupertinoIcons.house_fill,
      type: TransactionType.income,
    ),
    SubscriptionPreset(
      name: 'Freelance',
      companyName: 'Freelance',
      defaultCategoryId: 'freelance',
      fallbackIcon: CupertinoIcons.desktopcomputer,
      type: TransactionType.income,
    ),
    SubscriptionPreset(
      name: 'Emekli Maaşı',
      companyName: 'Emekli Maaşı',
      defaultCategoryId: 'diger_gelir',
      fallbackIcon: CupertinoIcons.person_crop_circle_fill,
      type: TransactionType.income,
    ),
    SubscriptionPreset(
      name: 'Temettü / Yatırım',
      companyName: 'Yatırım',
      defaultCategoryId: 'yatirim',
      fallbackIcon: CupertinoIcons.graph_square_fill,
      type: TransactionType.income,
    ),
  ];

  static const List<SubscriptionPreset> presets = [
    SubscriptionPreset(
      name: 'Diğer Abonelik',
      companyName: null,
      defaultCategoryId: 'diger_gider',
      fallbackIcon: CupertinoIcons.plus_circle_fill,
    ),
    SubscriptionPreset(
      name: 'Netflix',
      companyName: 'Netflix',
      defaultCategoryId: 'eglence',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Spotify',
      companyName: 'Spotify',
      defaultCategoryId: 'eglence',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'YouTube Premium',
      companyName: 'YouTube',
      defaultCategoryId: 'eglence',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Apple / iCloud',
      companyName: 'Apple',
      defaultCategoryId: 'teknoloji',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Amazon Prime',
      companyName: 'Amazon',
      defaultCategoryId: 'eglence',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Disney+',
      companyName: 'Disney',
      defaultCategoryId: 'eglence',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'HBO Max',
      companyName: 'HBO Max',
      defaultCategoryId: 'eglence',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'GAİN',
      companyName: 'GAİN',
      defaultCategoryId: 'eglence',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'TOD',
      companyName: 'TOD',
      defaultCategoryId: 'eglence',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Exxen',
      companyName: 'Exxen',
      defaultCategoryId: 'eglence',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'PlayStation Plus',
      companyName: 'PlayStation',
      defaultCategoryId: 'eglence',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Claude',
      companyName: 'Claude',
      defaultCategoryId: 'teknoloji',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Turkcell Fatura',
      companyName: 'Turkcell',
      defaultCategoryId: 'faturalar',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Vodafone Fatura',
      companyName: 'Vodafone',
      defaultCategoryId: 'faturalar',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Türk Telekom İnternet',
      companyName: 'Türk Telekom',
      defaultCategoryId: 'faturalar',
      logoAsset: null,
    ),
    SubscriptionPreset(
      name: 'Ev Kirası',
      defaultCategoryId: 'faturalar',
      fallbackIcon: CupertinoIcons.house_fill,
    ),
    SubscriptionPreset(
      name: 'Apartman Aidatı',
      defaultCategoryId: 'faturalar',
      fallbackIcon: CupertinoIcons.building_2_fill,
    ),
    SubscriptionPreset(
      name: 'Spor Salonu',
      defaultCategoryId: 'saglik',
      fallbackIcon: CupertinoIcons.flame_fill,
    ),
    SubscriptionPreset(
      name: 'ChatGPT',
      companyName: 'OpenAI',
      defaultCategoryId: 'teknoloji',
      logoAsset: null,
    ),
    ...incomePresets,
  ];
}
