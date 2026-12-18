# Üçüncü Taraf Bildirimleri

Tally, aşağıdaki açık kaynak bileşenleri kullanır. Her bileşen kendi lisansına tabidir;
tam metinler paket kaynaklarında ve `pubspec.lock` ile sabitlenen sürümlerde bulunur.

| Bileşen | Lisans | Kaynak |
| --- | --- | --- |
| Flutter | BSD-3-Clause | https://github.com/flutter/flutter |
| GetX | MIT | https://github.com/jonataslaw/getx |
| Hive / hive_flutter | Apache-2.0 | https://github.com/isar/hive |
| fl_chart | MIT | https://github.com/imaNNeo/fl_chart |
| google_mlkit_text_recognition / barcode_scanning / document_scanner | MIT (sarmalayıcı) | https://github.com/flutter-ml/google_ml_kit_flutter |
| Google ML Kit | Google SDK / API Şartları | https://developers.google.com/ml-kit |
| camera, image_picker | BSD-3 / Apache-2.0 (Flutter ekibi) | https://pub.dev |
| path_provider, share_plus, url_launcher | BSD-3-Clause (Flutter ekibi) | https://pub.dev |
| pdfx | MIT | https://github.com/ScerIO/packages.flutter |
| file_picker | MIT | https://github.com/miguelpruivo/flutter_file_picker |
| flutter_image_compress | MIT | https://github.com/fluttercandies/flutter_image_compress |
| image | MIT | https://github.com/brendan-duncan/image |
| liquid_glass_widgets | MIT | https://pub.dev/packages/liquid_glass_widgets |
| intl | BSD-3-Clause | https://github.com/dart-lang/i18n |
| http | BSD-3-Clause | https://github.com/dart-lang/http |
| html | BSD-3-Clause | https://github.com/dart-lang/html |
| xml | MIT | https://github.com/renggli/dart-xml |
| uuid | MIT | https://github.com/Daegalus/dart-uuid |
| cupertino_icons | MIT | https://github.com/flutter/cupertino_icons |
| Manrope yazı tipi | SIL Open Font License 1.1 | `assets/fonts/OFL.txt` — https://github.com/sharanda/manrope |

## Notlar

- Apple'a ait **SF Pro** yazı tipi lisans kısıtları nedeniyle dağıtımdan çıkarılmış ve yerine
  SIL OFL 1.1 lisanslı **Manrope** eklenmiştir.
- Üçüncü taraf marka logoları dağıtıma dahil değildir; uygulama kullanıcı tarafından eklenen
  logoları cihazda saklar.
- Google ML Kit kullanımı Google'ın ilgili hizmet şartlarına tabidir. Uygulamada AI / bulut tabanlı
  fiş düzeltme özelliği bulunmaz; `http` paketi yalnızca QR koddaki fatura bağlantılarını okumak için kullanılır.
