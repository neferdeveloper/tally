import '../../core/utils/logo_resolver.dart';
import 'custom_company_repository.dart';

class LogoRepository {
  final CustomCompanyRepository _customCompanies = CustomCompanyRepository();

  /// Önce kullanıcının eklediği firmaya bakar, sonra hazır logo.
  Future<String?> findLogo(String? companyName) async {
    if (companyName == null || companyName.trim().isEmpty) return null;
    final custom = await _customCompanies.logoFor(companyName);
    if (custom != null) return custom;
    return LogoResolver.resolveStoredLogo(companyName);
  }
}
