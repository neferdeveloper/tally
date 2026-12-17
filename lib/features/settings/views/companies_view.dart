import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gelir_gider_takip/widgets/ui/app_surfaces.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/company_presets.dart';
import '../../../core/utils/logo_resolver.dart';
import '../../../data/models/custom_company.dart';
import '../../../widgets/glass/animated_glass_background.dart';
import '../controllers/settings_controller.dart';

/// Ayarlardan açılan şirket listesi.
/// Hazır markalar ve kullanıcının eklediği firmalar burada görünür;
/// logo değiştirilebilir, özel firma silinebilir.
class CompaniesView extends StatefulWidget {
  const CompaniesView({super.key});

  @override
  State<CompaniesView> createState() => _CompaniesViewState();
}

class _CompaniesViewState extends State<CompaniesView> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<SettingsController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final secondary = isDark ? AppColors.darkSecondary : AppColors.lightSecondary;
    final divider = isDark ? AppColors.darkSurfaceVariant : AppColors.lightSurfaceVariant;
    final accent = isDark ? AppColors.darkAccent : AppColors.lightAccent;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppScaffold(
        background: const AnimatedGlassBackground(),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _header(primary),
              _search(primary, secondary),
              Expanded(child: Obx(() => _body(controller, primary, secondary, divider, accent))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(Color primary) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
      child: Row(
        children: [
          AppIconButton(
            useOwnLayer: false,
            size: 40,
            iconSize: 18,
            icon: const Icon(CupertinoIcons.chevron_back),
            onPressed: () => Get.back(),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text('Şirketler', style: AppTypography.title1(color: primary))),
        ],
      ),
    );
  }

  Widget _search(Color primary, Color secondary) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: AppCard(
        useOwnLayer: false,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: const AppSuperellipse(borderRadius: 14),
        child: TextField(
          onChanged: (value) => setState(() => _query = value.trim()),
          style: AppTypography.body(color: primary),
          decoration: InputDecoration(
            icon: Icon(CupertinoIcons.search, size: 18, color: secondary),
            hintText: 'Şirket ara',
            hintStyle: AppTypography.body(color: secondary),
            border: InputBorder.none,
          ),
        ),
      ),
    );
  }

  Widget _body(
    SettingsController controller,
    Color primary,
    Color secondary,
    Color divider,
    Color accent,
  ) {
    final custom = controller.customCompanies.toList();
    final byName = {for (final item in custom) LogoResolver.normalize(item.name): item};
    final needle = LogoResolver.normalize(_query);
    bool matches(String name) => needle.isEmpty || LogoResolver.normalize(name).contains(needle);

    final mine = custom.where((item) => item.isCustom && matches(item.name)).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final presets = CompanyPresets.all.where((item) => matches(item.name)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        _addTile(controller, primary, secondary, accent),
        if (mine.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text('BENİM EKLEDİKLERİM', style: AppTypography.caption(color: secondary)),
          const SizedBox(height: 8),
          _group(_mineTiles(mine, controller, primary, secondary), divider),
        ],
        const SizedBox(height: 22),
        Text('HAZIR ŞİRKETLER', style: AppTypography.caption(color: secondary)),
        const SizedBox(height: 8),
        presets.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('Eşleşen şirket yok', style: AppTypography.body(color: secondary))),
              )
            : _group(_presetTiles(presets, byName, controller, primary, secondary), divider),
      ],
    );
  }

  Widget _addTile(SettingsController controller, Color primary, Color secondary, Color accent) {
    return AppCard(
      useOwnLayer: false,
      padding: EdgeInsets.zero,
      shape: const AppSuperellipse(borderRadius: 16),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: accent.withValues(alpha: 0.14), shape: BoxShape.circle),
          child: Icon(CupertinoIcons.add, color: accent, size: 20),
        ),
        title: Text('Yeni şirket ekle', style: AppTypography.body(color: primary)),
        subtitle: Text('Eczane, fatura veya logosu olmayan yer', style: AppTypography.caption(color: secondary)),
        onTap: controller.addCustomCompany,
      ),
    );
  }

  List<Widget> _mineTiles(
    List<CustomCompany> mine,
    SettingsController controller,
    Color primary,
    Color secondary,
  ) {
    return [
      for (final item in mine)
        _CompanyTile(
          name: item.name,
          logoPath: item.logoPath,
          subtitle: 'Özel şirket',
          primary: primary,
          secondary: secondary,
          onEdit: () => controller.changeCompanyLogo(item.name),
          onDelete: () => controller.removeCustomCompany(item),
        ),
    ];
  }

  List<Widget> _presetTiles(
    List<CompanyPreset> presets,
    Map<String, CustomCompany> byName,
    SettingsController controller,
    Color primary,
    Color secondary,
  ) {
    return [
      for (final preset in presets)
        _CompanyTile(
          name: preset.name,
          logoPath: _logoOf(preset, byName),
          subtitle: _changed(preset, byName) ? 'Logo değiştirildi' : 'Hazır logo',
          primary: primary,
          secondary: secondary,
          onEdit: () => controller.changeCompanyLogo(preset.name),
          onRestore: _changed(preset, byName) ? () => controller.restoreCompanyLogo(preset.name) : null,
        ),
    ];
  }

  bool _changed(CompanyPreset preset, Map<String, CustomCompany> byName) {
    final override = byName[LogoResolver.normalize(preset.name)];
    return override != null && !override.isCustom;
  }

  String? _logoOf(CompanyPreset preset, Map<String, CustomCompany> byName) {
    final override = byName[LogoResolver.normalize(preset.name)];
    if (override != null && !override.isCustom) return override.logoPath;
    return preset.logoAsset;
  }

  Widget _group(List<Widget> tiles, Color divider) {
    final children = <Widget>[];
    for (var i = 0; i < tiles.length; i++) {
      children.add(tiles[i]);
      if (i != tiles.length - 1) children.add(Divider(color: divider, height: 1));
    }
    return AppCard(
      useOwnLayer: false,
      padding: EdgeInsets.zero,
      shape: const AppSuperellipse(borderRadius: 16),
      child: Column(children: children),
    );
  }
}

class _CompanyTile extends StatelessWidget {
  final String name;
  final String? logoPath;
  final String subtitle;
  final Color primary;
  final Color secondary;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onRestore;

  const _CompanyTile({
    required this.name,
    required this.logoPath,
    required this.subtitle,
    required this.primary,
    required this.secondary,
    required this.onEdit,
    this.onDelete,
    this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    final expense = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkExpense
        : AppColors.lightExpense;
    return ListTile(
      leading: _LogoThumb(path: logoPath),
      title: Text(name, style: AppTypography.body(color: primary)),
      subtitle: Text(subtitle, style: AppTypography.caption(color: secondary)),
      onTap: onEdit,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onRestore != null)
            IconButton(
              tooltip: 'Varsayılan logo',
              icon: Icon(CupertinoIcons.arrow_counterclockwise, size: 18, color: secondary),
              onPressed: onRestore,
            ),
          IconButton(
            tooltip: 'Logoyu değiştir',
            icon: Icon(CupertinoIcons.photo, size: 18, color: secondary),
            onPressed: onEdit,
          ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Sil',
              icon: Icon(CupertinoIcons.trash, size: 18, color: expense),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}

class _LogoThumb extends StatelessWidget {
  final String? path;
  const _LogoThumb({required this.path});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final p = path;
    final image = (p == null || p.isEmpty)
        ? const Icon(CupertinoIcons.building_2_fill, size: 20)
        : p.startsWith('assets/')
            ? Image.asset(p, fit: BoxFit.contain)
            : Image.file(File(p), fit: BoxFit.contain);
    return Container(
      width: 40,
      height: 40,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(6), child: image),
    );
  }
}

