class CustomCompany {
  final String name;
  final String logoPath;

  /// Kullanıcı kendi eklediğinde true. Hazır markanın logosu değiştirildiyse false.
  final bool isCustom;

  /// Hazır markanın varsayılan logosunu geri getirmek için saklanan asset yolu.
  final String? originalLogo;

  const CustomCompany({
    required this.name,
    required this.logoPath,
    this.isCustom = true,
    this.originalLogo,
  });

  Map<String, String> toJson() => {
    'name': name,
    'logo': logoPath,
    if (!isCustom) 'custom': '0',
    'original': ?originalLogo,
  };

  static CustomCompany? fromJson(Map<dynamic, dynamic> json) {
    final name = json['name'] as String?;
    final logo = json['logo'] as String?;
    if (name == null || name.trim().isEmpty || logo == null || logo.isEmpty) {
      return null;
    }
    final flag = json['custom'] as String?;
    return CustomCompany(
      name: name.trim(),
      logoPath: logo,
      isCustom: flag != '0',
      originalLogo: json['original'] as String?,
    );
  }
}
