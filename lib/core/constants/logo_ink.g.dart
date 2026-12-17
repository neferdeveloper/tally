// Yerel marka logoları dağıtıma dahil edilmediği için ölçüm tablosu boştur.
class LogoInkData {
  const LogoInkData(this.luminance, this.width, this.height);

  final double luminance;
  final int width;
  final int height;

  double get aspectRatio => height == 0 ? 1 : width / height;
}

const Map<String, LogoInkData> logoInkData = {};
