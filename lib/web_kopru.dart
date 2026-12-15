// Telefonda kullanılan boş köprü. Tarayıcıda bunun yerine web_kopru_web.dart derlenir.
import 'dart:typed_data';

class WebHata implements Exception {
  final String kod;
  WebHata(this.kod);
  @override
  String toString() => kod;
}

Never _yok() => throw UnsupportedError('Yalnızca tarayıcıda');

bool ayarVar() => false;
Future<String?> dosyaOlustur(String ad) async => _yok();
Future<String?> dosyaAc(String dil) async => _yok();
Future<String?> oku(String uri) async => _yok();
Future<String?> yaz(String uri, String metin) async => _yok();
Future<String?> dosyaAdi(String uri) async => _yok();
String? yerelOku(String ad) => _yok();
void yerelYaz(String ad, String metin) => _yok();
Future<String?> paylas(String metin) async => _yok();
Future<String?> indir(Uint8List bayt, String ad, String tur) async => _yok();
Future<String?> dosyaPaylas(Uint8List bayt, String ad, String tur) async => _yok();
bool dosyaGoster(Uint8List bayt, String tur) => _yok();
bool adresAc(String adres) => _yok();
Future<String?> takvimHazirla() async => _yok();
Future<String?> takvimYaz(String anahtar, String baslik, String aciklama, int baslangic, String kural) async =>
    _yok();
Future<String?> takvimSil(String anahtar) async => _yok();
Future<String?> takvimKapat() async => _yok();
