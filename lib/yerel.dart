// Android tarafıyla konuşan kanal: Drive/Dropbox dosyası ve telefon takvimi.
// Tarayıcıda aynı işler web_kopru_web.dart üzerinden Google Drive'la yapılır.
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import 'dil.dart';
import 'web_kopru.dart' if (dart.library.js_interop) 'web_kopru_web.dart' as w;

/// Uygulamanın indirme sayfası (tarayıcıdan "uygulamayı gönder" için).
const uygulamaAdresi = 'https://github.com/TheHodja/seher/releases/latest';

class Yerel {
  static const _k = MethodChannel('soyagaci/yerel');

  /// Ekrana kısa bir haber yazar (main içinde bildir'e bağlanır).
  static void Function(String mesaj) haber = (_) {};

  static Future<T> _web<T>(Future<T> Function() islem) async {
    try {
      return await islem();
    } on w.WebHata catch (e) {
      const kodlar = {
        'ayar': 'web_ayar_yok',
        'giris': 'web_giris',
        'popup': 'web_popup',
        'oku': 'hata_oku',
        'yaz': 'hata_yaz',
        'yok': 'hata_oku',
        'izin': 'gtk_izin_yok',
      };
      final giris = e.kod == 'giris' || e.kod == 'popup';
      throw YerelHata(t(kodlar[e.kod] ?? 'hata_baglanti'), giris ? 'giris' : e.kod);
    }
  }

  /// Tarayıcıda: bu sitenin Google bağlantı ayarları yapılmış mı.
  static bool get webHazir => kIsWeb && w.ayarVar();

  /// Tarayıcıdaki küçük kayıtlar (cihaz.json, agac.json).
  static String? webOku(String ad) => w.yerelOku(ad);
  static void webYaz(String ad, String metin) => w.yerelYaz(ad, metin);

  static Future<T?> _cagir<T>(String ad, [Map<String, dynamic>? arg]) async {
    try {
      return await _k.invokeMethod<T>(ad, arg);
    } on MissingPluginException {
      throw YerelHata(t('hata_android'));
    } on PlatformException catch (e) {
      const kodlar = {'oku': 'hata_oku', 'yaz': 'hata_yaz', 'izin': 'tk_izin_yok', 'takvim': 'tk_hata'};
      final k = kodlar[e.code];
      throw YerelHata(k != null ? t(k) : (e.message ?? e.code));
    }
  }

  /// Drive, Dropbox veya telefonda yeni bir dosya oluşturur; dosyanın adresini döndürür.
  static Future<String?> dosyaOlustur(String ad) =>
      kIsWeb ? _web(() => w.dosyaOlustur(ad)) : _cagir<String>('dosyaOlustur', {'ad': ad});

  /// Var olan bir dosyayı seçtirir (kalıcı okuma/yazma izniyle).
  static Future<String?> dosyaAc() =>
      kIsWeb ? _web(() => w.dosyaAc(dilDegisti.value)) : _cagir<String>('dosyaAc');

  static Future<String?> oku(String uri) =>
      kIsWeb ? _web(() => w.oku(uri)) : _cagir<String>('oku', {'uri': uri});

  static Future<bool> yaz(String uri, String metin) async {
    if (kIsWeb) return (await _web(() => w.yaz(uri, metin))) == 'true';
    return (await _cagir<bool>('yaz', {'uri': uri, 'metin': metin})) ?? false;
  }

  static Future<String?> dosyaAdi(String uri) =>
      kIsWeb ? _web(() => w.dosyaAdi(uri)) : _cagir<String>('dosyaAdi', {'uri': uri});

  static Future<void> izniBirak(String uri) async {
    if (kIsWeb) return;
    try {
      await _cagir<bool>('izniBirak', {'uri': uri});
    } catch (_) {}
  }

  /// Telefonun paylaşma ekranını açar (WhatsApp, SMS, e-posta…).
  static Future<void> metinPaylas(String metin) async {
    if (kIsWeb) {
      if (await _web(() => w.paylas(metin)) == 'kopyalandi') haber(t('kopyalandi'));
      return;
    }
    await _cagir<bool>('metinPaylas', {'metin': metin});
  }

  /// Uygulamanın kendi kurulum dosyasını (APK) paylaşır.
  static Future<void> uygulamayiPaylas() async {
    if (kIsWeb) return metinPaylas('seher: $uygulamaAdresi');
    await _cagir<bool>('uygulamayiPaylas');
  }

  /// Hazırlanan dosyayı kullanıcının seçtiği yere kaydeder (tarayıcıda indirir); kaydedildiyse true.
  static Future<bool> dosyaKaydet(String? yol, String ad, String tur, Uint8List bayt) async {
    if (kIsWeb) return (await _web(() => w.indir(bayt, ad, tur))) != null;
    return (await _cagir<bool>('dosyaKaydet', {'yol': yol, 'ad': ad, 'tur': tur})) ?? false;
  }

  /// Hazırlanan dosyayı paylaşma ekranıyla gönderir (paylaşma yoksa tarayıcıda indirir).
  static Future<void> dosyaPaylas(String? yol, String ad, String tur, Uint8List bayt) async {
    if (kIsWeb) {
      if (await _web(() => w.dosyaPaylas(bayt, ad, tur)) == 'indirildi') haber(t('kaydedildi'));
      return;
    }
    await _cagir<bool>('dosyaPaylas', {'yol': yol, 'tur': tur});
  }

  /// Hazırlanan dosyayı uygun bir uygulamada (tarayıcıda yeni sekmede) açar; açılamazsa false.
  static Future<bool> dosyaGoster(String? yol, String tur, Uint8List bayt) async {
    if (kIsWeb) return w.dosyaGoster(bayt, tur);
    return (await _cagir<bool>('dosyaGoster', {'yol': yol, 'tur': tur})) ?? false;
  }

  /// Google Drive uygulamasını (tarayıcıda Drive sitesini) açar; açılamazsa false.
  static Future<bool> driveAc() async {
    if (kIsWeb) return w.adresAc('https://drive.google.com/');
    return (await _cagir<bool>('driveAc')) ?? false;
  }

  /// Telefonda takvim izni; tarayıcıda Google Takvim izni ve uygulamanın "seher" takvimi.
  static Future<bool> takvimIzni() async {
    if (kIsWeb) return (await _web(() => w.takvimHazirla())) == 'true';
    return (await _cagir<bool>('takvimIzni')) ?? false;
  }

  /// Telefondaki yazılabilir takvimler (Google, Samsung, telefon içi...).
  static Future<List<Map<String, dynamic>>> takvimler() async {
    if (kIsWeb) return const [];
    final l = await _cagir<List<dynamic>>('takvimler');
    return (l ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Her yıl tekrar eden bir etkinlik ekler ya da günceller; etkinlik numarasını döndürür.
  static Future<int?> takvimYaz({
    int? id,
    int? takvim,
    String? anahtar,
    required String baslik,
    required String aciklama,
    required int baslangic,
    required String kural,
  }) async {
    if (kIsWeb) {
      // Tarayıcıda etkinlik kimliği kişiden türetilir; 1 yalnızca "yazıldı" demek.
      if (anahtar == null) return null;
      await _web(() => w.takvimYaz(anahtar, baslik, aciklama, baslangic, kural));
      return 1;
    }
    return _cagir<int>('takvimYaz', {
        'id': id,
        'takvim': takvim,
        'baslik': baslik,
        'aciklama': aciklama,
        'baslangic': baslangic,
        'kural': kural,
      });
  }

  /// Tarayıcıda: uygulamanın Google'daki "seher" takvimini bütünüyle siler.
  static Future<void> webTakvimKapat() async {
    await _web(() => w.takvimKapat());
  }

  static Future<void> takvimSil(int id, {String? anahtar}) async {
    if (kIsWeb) {
      if (anahtar != null) await _web(() => w.takvimSil(anahtar));
      return;
    }
    await _cagir<bool>('takvimSil', {'id': id});
  }
}

class YerelHata implements Exception {
  final String mesaj;

  /// Tarayıcıda Google'a yeniden giriş gerekiyorsa 'giris'.
  final String? kod;
  YerelHata(this.mesaj, [this.kod]);
  @override
  String toString() => mesaj;
}
