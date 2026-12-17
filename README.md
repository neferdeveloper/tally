# Gelir Gider Takip

Kişisel gelir-gider takip uygulaması. Flutter + GetX + Hive ile tamamen çevrimdışı çalışır;
fiş/fatura taraması cihaz üzerinde ML Kit OCR ile yapılır.

```
Flutter 3.44+ · Dart 3.12 · GetX 4.6 · Hive 2.2 · ML Kit Text Recognition
```

## Özellikler

- Gelir/gider işlemleri, kategoriler, özel şirketler ve bütçe özeti.
- Grafiklerle aylık raporlar (`fl_chart`).
- **Fiş / fatura tarama:** kamera veya galeriden görüntü alıp cihaz üzerinde OCR ile tutar, tarih,
  KDV, ödeme yöntemi ve kalemleri çıkarır; onay ekranında düzeltilebilir.
- **Çok katmanlı çevrimdışı ayrıştırma hattı:** OCR görüntü hazırlığı, Türkçe fiş metni temizleme,
  satır sınıflandırma, bölge ağırlıklı marka puanlaması ve aritmetik çapraz doğrulama.
- **Düzenli gelir & ödemeler:** maaş, kira, abonelik gibi tekrarlayan kayıtların otomatik işlenmesi.
- Açık/koyu tema, sistem temasını izleme, vurgu rengi seçimi.
- Türkçe arayüz, cihazda yerel veri (Hive).

## İndirme

Releases bölümündeki `GelirGider-1.3.4-release.apk` dosyasını Android 8+ cihaza kurun.

> Not: Depodaki imza yapılandırması olmadan üretilen APK geliştirme (debug) anahtarıyla imzalanır.
> Play Store yayını için kendi keystore'unuzu yapılandırın (`android/key.properties`).

## Kaynaktan çalıştırma

Gereksinimler: Flutter 3.44+ (Dart 3.12+), Android SDK, JDK 17.

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

Release APK üretmek için:

```powershell
flutter build apk --release
# veya
.\scripts\build_release.ps1
```

## Gizlilik ve ağ kullanımı

- Varsayılan olarak hiçbir veri cihazdan çıkmaz; tüm kayıtlar Hive ile yerel olarak saklanır.
- İsteğe bağlı **AI tarama** özelliği kapalıdır. Açılırsa, kullanıcının kendi girdiği Google Gemini
  API anahtarıyla fiş fotoğrafı Google'a gönderilir; anahtar cihazda saklanır.
- QR/karekod içindeki herkese açık fatura bağlantıları (varsa) doğrudan ilgili adresten okunabilir;
  OCR verisi bu istekte gönderilmez.

## Marka logoları

Telif ve marka hakları nedeniyle üçüncü taraf şirket/banka logoları depoya dahil edilmemiştir.
Şirket adları metin olarak çalışır; kullanıcı kendi logolarını uygulama içinden ekleyebilir.

## Lisans

MIT — ayrıntılar için [LICENSE](LICENSE) dosyasına bakın.
Üçüncü taraf bileşenler: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
