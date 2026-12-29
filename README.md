# Tally

![Tally: özet ve bütçe ekranları](docs/kapak.webp)

Tally, kişisel gelir-gider takip uygulamasıdır. Flutter + GetX + Hive ile tamamen çevrimdışı çalışır;
fiş/fatura taraması cihaz üzerinde ML Kit OCR ile yapılır.

```
Flutter 3.44+ · Dart 3.12 · GetX 4.6 · Hive 2.2 · ML Kit Text Recognition
```

## Ekranlar

<p>
  <img src="docs/ekran-1.webp" width="260" alt="Tally: özet ve bütçe ekranları 1" />
  <img src="docs/ekran-2.webp" width="260" alt="Tally: özet ve bütçe ekranları 2" />
</p>

## Özellikler

- Gelir/gider işlemleri, kategoriler, özel şirketler ve bütçe özeti.
- Grafiklerle aylık raporlar (`fl_chart`).
- **Yıl özeti:** hikâye biçiminde animasyonlu kartlar; tahmin oyunu, kategori sıralaması, işletme
  podyumu, gün gün harcama haritası. Her kart görsel olarak paylaşılabilir, tutarlar gizlenebilir.
- **Bütçe limitleri:** gider kategorisi başına aylık harcama sınırı.
- **Taksitli ödemeler:** son taksitten sonra kendiliğinden durur.
- **Ödeme hatırlatması:** ödeme gününden bir gün önce yerel bildirim (isteğe bağlı).
- **Tam yedek:** işlemler, abonelikler, bütçeler ve fiş görselleri tek dosyada; geri yükleme mevcut kayıtları silmez.
- **Fiş / fatura tarama:** kamera veya galeriden görüntü alıp cihaz üzerinde OCR ile tutar, tarih,
  KDV, ödeme yöntemi ve kalemleri çıkarır; onay ekranında düzeltilebilir.
- **Çok katmanlı çevrimdışı ayrıştırma hattı:** OCR görüntü hazırlığı, Türkçe fiş metni temizleme,
  satır sınıflandırma, bölge ağırlıklı marka puanlaması ve aritmetik çapraz doğrulama.
- **Düzenli gelir & ödemeler:** maaş, kira, abonelik gibi tekrarlayan kayıtların otomatik işlenmesi.
- Açık/koyu tema, sistem temasını izleme, vurgu rengi seçimi.
- Türkçe arayüz, cihazda yerel veri (Hive).

## İndirme

Releases bölümündeki `Tally-<sürüm>-release.apk` dosyasını Android 8+ cihaza kurun.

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
- Kayıtlar ve fişler Android'in otomatik Google yedeğine dahil edilmez (1.5.2). Telefon değiştirirken
  uygulama içindeki tam yedeği kullanın.
- Uygulamada **AI / bulut tabanlı fiş düzeltme yoktur**; tüm OCR ve ayrıştırma cihaz üzerinde çalışır.
  Eski sürümlerden kalan kayıtlı API anahtarı varsa açılışta silinir.
- QR/karekod içindeki herkese açık fatura bağlantıları (varsa) doğrudan ilgili adresten okunabilir;
  OCR verisi bu istekte gönderilmez.

## Marka logoları

Telif ve marka hakları nedeniyle üçüncü taraf şirket/banka logoları depoya dahil edilmemiştir.
Şirket adları metin olarak çalışır; kullanıcı kendi logolarını uygulama içinden ekleyebilir.

## Lisans

MIT — ayrıntılar için [LICENSE](LICENSE) dosyasına bakın.
Üçüncü taraf bileşenler: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
