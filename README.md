# Boardgames

Arkadaşlarla telefonda ve bilgisayarda oynanan masa oyunları: satranç, dama, Koloni (2-6 kişilik, altıgen adada yerleşme ve takas oyunu), Metropol (2-6 kişilik, mülk alıp kira toplama), Kara Mahzen (2-6 kişilik, canavarlı ve ganimetli zindan kart oyunu) ve Gizli Kelimeler (2-10 kişilik, takımlarla ipucu oyunu).

## Kurulum

1. Klasörü VS Code ile aç.
2. Terminalde bir kez `.\setup.bat` çalıştır. `android` ve `windows` klasörlerini oluşturur.
3. `flutter run -d windows` ya da telefonu takıp `flutter run`.

Arkadaşlara vermek için: `flutter build apk --release` (çıktı: `build/app/outputs/flutter-apk/app-release.apk`).

## Birlikte oynama

- **Botlara karşı:** kolay, orta ve zor. Odalarda boş yerlere de bot eklenebilir.
- **Bu cihazda:** tek cihaz elden ele geçer.
- **Aynı Wi-Fi:** biri oda kurar, diğerleri ekrandaki 7 haneli kodu girer. Oda, kuran kişinin cihazında çalışır; uygulama açık kalmalı. Windows güvenlik duvarı sorarsa izin ver.
- **İnternet:** odalar internetteki bir sunucuda durur (aşağıya bak).

## İnternet sunucusu

Sunucu bu depodaki `Dockerfile` ile çalışır. Render'da ücretsiz kurmak için: render.com > New > Web Service > bu depoyu seç > Instance Type: Free > Deploy. Verilen adresi `lib/ui/app_state.dart` içindeki `kDefaultServer` değerine yaz. Ücretsiz sunucu 15 dakika boş kalınca uyur; ilk bağlantı bir dakika sürebilir.

Bilgisayarda denemek için: `dart run bin/server.dart 8080`

## Yapı

- `lib/engine`: oyun kuralları ve botlar (arayüzden bağımsız)
- `lib/net`: odalar, sunucu, bağlantı
- `lib/ui`: ekranlar ve çizimler
- `assets/sounds`: ses efektleri; `tool/make_sounds.py` üretir
- `tool/make_icon.py`: uygulama simgesini üretir
- `test`: `flutter test`

Yeni oyun eklemek için `Game` sınıfını uygula, `gameCatalog` listesine ekle ve ekranını `lib/ui/match.dart` içinde bağla.
