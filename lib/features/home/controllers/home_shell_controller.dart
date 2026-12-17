import 'package:get/get.dart';

/// Alt sekmeler. Özet ekranındaki "Tüm işlemleri görüntüle" buradan İşlemler'e,
/// kategori şeridindeki "Dağılım" Raporlar'a geçer.
class HomeShellController extends GetxController {
  final RxInt tab = 0.obs;

  void showTransactions() => tab.value = 1;

  void showReports() => tab.value = 2;
}
