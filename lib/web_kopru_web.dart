// Tarayıcı köprüsü: web/seher_kopru.js içindeki window.seherKopru işlevlerini çağırır.
import 'dart:js_interop';
import 'dart:typed_data';

class WebHata implements Exception {
  final String kod;
  WebHata(this.kod);
  @override
  String toString() => kod;
}

@JS('seherKopru')
external _Kopru? get _kopru;

extension type _Kopru._(JSObject _) implements JSObject {
  external JSBoolean ayarVar();
  external JSPromise<_Sonuc> dosyaOlustur(JSString ad);
  external JSPromise<_Sonuc> dosyaAc(JSString dil);
  external JSPromise<_Sonuc> oku(JSString uri);
  external JSPromise<_Sonuc> yaz(JSString uri, JSString metin);
  external JSPromise<_Sonuc> dosyaAdi(JSString uri);
  external JSString? yerelOku(JSString ad);
  external void yerelYaz(JSString ad, JSString metin);
  external JSPromise<_Sonuc> paylas(JSString metin);
  external JSPromise<_Sonuc> indir(JSUint8Array bayt, JSString ad, JSString tur);
  external JSPromise<_Sonuc> dosyaPaylas(JSUint8Array bayt, JSString ad, JSString tur);
  external JSBoolean dosyaGoster(JSUint8Array bayt, JSString tur);
  external JSBoolean adresAc(JSString adres);
  external JSPromise<_Sonuc> takvimHazirla();
  external JSPromise<_Sonuc> takvimYaz(
      JSString anahtar, JSString baslik, JSString aciklama, JSNumber baslangic, JSString kural);
  external JSPromise<_Sonuc> takvimSil(JSString anahtar);
  external JSPromise<_Sonuc> takvimKapat();
}

extension type _Sonuc._(JSObject _) implements JSObject {
  external JSString? get deger;
  external JSString? get hata;
}

_Kopru get _k {
  final k = _kopru;
  if (k == null) throw WebHata('ag');
  return k;
}

Future<String?> _bekle(JSPromise<_Sonuc> soz) async {
  final s = await soz.toDart;
  final h = s.hata?.toDart;
  if (h != null) throw WebHata(h);
  return s.deger?.toDart;
}

bool ayarVar() => _kopru?.ayarVar().toDart ?? false;
Future<String?> dosyaOlustur(String ad) => _bekle(_k.dosyaOlustur(ad.toJS));
Future<String?> dosyaAc(String dil) => _bekle(_k.dosyaAc(dil.toJS));
Future<String?> oku(String uri) => _bekle(_k.oku(uri.toJS));
Future<String?> yaz(String uri, String metin) => _bekle(_k.yaz(uri.toJS, metin.toJS));
Future<String?> dosyaAdi(String uri) => _bekle(_k.dosyaAdi(uri.toJS));
String? yerelOku(String ad) => _kopru?.yerelOku(ad.toJS)?.toDart;
void yerelYaz(String ad, String metin) => _kopru?.yerelYaz(ad.toJS, metin.toJS);
Future<String?> paylas(String metin) => _bekle(_k.paylas(metin.toJS));
Future<String?> indir(Uint8List bayt, String ad, String tur) => _bekle(_k.indir(bayt.toJS, ad.toJS, tur.toJS));
Future<String?> dosyaPaylas(Uint8List bayt, String ad, String tur) =>
    _bekle(_k.dosyaPaylas(bayt.toJS, ad.toJS, tur.toJS));
bool dosyaGoster(Uint8List bayt, String tur) => _k.dosyaGoster(bayt.toJS, tur.toJS).toDart;
bool adresAc(String adres) => _k.adresAc(adres.toJS).toDart;
Future<String?> takvimHazirla() => _bekle(_k.takvimHazirla());
Future<String?> takvimYaz(String anahtar, String baslik, String aciklama, int baslangic, String kural) =>
    _bekle(_k.takvimYaz(anahtar.toJS, baslik.toJS, aciklama.toJS, baslangic.toDouble().toJS, kural.toJS));
Future<String?> takvimSil(String anahtar) => _bekle(_k.takvimSil(anahtar.toJS));
Future<String?> takvimKapat() => _bekle(_k.takvimKapat());
