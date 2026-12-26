# Boardgames

Arkadaşlarla telefonda ve bilgisayarda oynanan masa oyunları: satranç, Türk daması ve Koloni (2-4 kişilik, altıgen adada yerleşme ve takas oyunu).

## Kurulum

1. Klasörü VS Code ile aç.
2. Terminalde bir kez `.\setup.bat` çalıştır. `android` ve `windows` klasörlerini oluşturur.
3. `flutter run -d windows` ya da telefonu takıp `flutter run`.

Arkadaşlara vermek için: `flutter build apk --release` (çıktı: `build/app/outputs/flutter-apk/app-release.apk`).

## Birlikte oynama

- **Bu cihazda:** tek cihaz elden ele geçer.
- **Aynı Wi-Fi:** biri oda kurar, diğerleri ekrandaki 7 haneli kodu girer. Oda, kuran kişinin cihazında çalışır; uygulama açık kalmalı. Windows güvenlik duvarı sorarsa izin ver.
- **Farklı ağlar:** `dart run bin/server.dart 8080` komutunu herkese açık bir sunucuda çalıştır, adresini uygulamadaki Ayarlar'a yaz.

## Yapı

- `lib/engine`: oyun kuralları (arayüzden bağımsız)
- `lib/net`: odalar, sunucu, bağlantı
- `lib/ui`: ekranlar ve çizimler
- `test`: `flutter test`

Yeni oyun eklemek için `Game` sınıfını uygula, `gameCatalog` listesine ekle ve ekranını `lib/ui/match.dart` içinde bağla.
