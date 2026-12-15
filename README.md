# seher

**Calendar-integrated family tree app.**

Aile ağacı, doğum günleri ve vefat yıldönümleri için Android uygulaması ve tarayıcı sürümü (Flutter).
Uygulamayı kuran herkes kendi, bağımsız ağacını kurar; ağaç kişinin kendi Google Drive veya Dropbox'ındaki
tek bir dosyada (`soyagaci.json`) durur ve yalnızca o kişiye aittir. Paylaşmak isteğe bağlıdır.

## Özellikler

- Kişiler: ad, soyad, kızlık soyadı, kullandığı soyadı (eşinin / ikisi / sadece kızlık), doğum tarihi, il-ilçe-köy, fotoğraf, not
- Vefat tarihi; vefat edenler ağaçta soluk kart, siyah-beyaz fotoğraf ve yas şeridiyle görünür
- Ağaç: tüm atalar ve torunlar, kardeşler; iki parmakla yakınlaştırma, sığdırma düğmesi
- Doğum günü ve vefat yıldönümü hatırlatmaları telefon takvimine her yıl tekrar eden etkinlik olarak yazılır; bildirim saati seçilir
- İsteğe bağlı ortak ağaç: Drive'daki dosyayı "Düzenleyen" olarak paylaşınca diğer kişi de ağaca katılır.
  Yeni kişi ekleyebilir, kendi eklediklerini düzenleyebilir; başkasının eklediği kişide dolu bir bilgiyi değiştirmek isterse istek o kişiye (ve ağaç sahibine) onaya düşer.
- Yeni telefonda "Drive'daki ağacımı aç" ile aynı ağaca, sahibi olarak devam edilir
- Yedek dosyası (JSON) doğrudan içe aktarılır

## Tarayıcıda kullanma

**https://thehodja.github.io/seher/** — Google hesabıyla giriş yapılır, Drive'daki aynı `soyagaci.json` dosyası açılır.
Telefondaki uygulamayla aynı ağaç eşitlenir. Takvime ekleme yalnızca telefondaki uygulamada vardır.

## Telefona kurma

1. GitHub'da bu deponun **Releases** (Sürümler) bölümünü aç, en yeni `seher-N.apk` dosyasını indir.
2. Dosyayı aç. Telefon "bilinmeyen kaynak" uyarısı verirse bu kez izin ver.
3. Yeni sürümler eskisinin üstüne kurulur; veriler kaybolmaz.

## Derleme

Her `main` dalına gönderimde GitHub Actions APK'yı (`.github/workflows/apk.yml`) ve web sürümünü
(`.github/workflows/web.yml`, GitHub Pages) derler.
Android ve web klasörleri depoda tutulmaz; derleme sırasında `flutter create` ile üretilip `tool/hazirla.py` ile ayarlanır
(takvim izinleri, `tool/MainActivity.kt` içindeki dosya ve takvim kanalı, simge; web için `tool/web/`).
İmza anahtarı depoda şifreli durur (`tool/imza.keystore.enc`); şifresi depo ayarlarındaki `IMZA_SIFRE` gizli değeridir.
Play Store için ayrı, yeni bir yükleme anahtarı kullanılacaktır.
Web sürümünün Google kimlikleri `tool/web/ayar.js` içindedir (herkese açık değerlerdir).

Bilgisayarda derlemek için:

```
flutter create --org com.ailem --project-name soyagaci --platforms=android,web .
python3 tool/hazirla.py
flutter run
```
