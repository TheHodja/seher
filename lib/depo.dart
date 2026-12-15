// Uygulamanın durumu: ağaç, eşitleme, izinler, istekler ve takvim.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'dil.dart';
import 'model.dart';
import 'yardim.dart';
import 'yerel.dart';

final depo = Depo();

class Olay {
  final Kisi kisi;
  final String tur; // dg = doğum günü, an = vefat yıldönümü
  final int ay, gun;
  final int? yil;
  final DateTime sonraki;
  final bool acik;
  Olay(this.kisi, this.tur, this.ay, this.gun, this.yil, this.sonraki, this.acik);

  String get anahtar => '${kisi.id}:$tur';
  String get baslik => tAd(tur == 'dg' ? 'olay_dg' : 'olay_an', kisi.tamAd);
  int? get kacinci => yil == null ? null : sonraki.year - yil!;
  String get kural =>
      ay == 2 && gun == 29 ? 'FREQ=YEARLY;BYMONTH=2;BYMONTHDAY=-1' : 'FREQ=YEARLY';
}

class TakvimBilgi {
  final int id;
  final String ad, hesap, tur;
  final int renk;
  final bool birincil;
  TakvimBilgi(this.id, this.ad, this.hesap, this.tur, this.renk, this.birincil);

  static TakvimBilgi? fromMap(Map<String, dynamic> m) {
    final id = sayi(m['id']);
    if (id == null) return null;
    return TakvimBilgi(id, yazi(m['ad']), yazi(m['hesap']), yazi(m['tur']), sayi(m['renk']) ?? 0, m['birincil'] == true);
  }

  String get turAdi {
    final k = tur.toLowerCase();
    if (k == 'com.google') return 'Google';
    if (k.contains('samsung')) return 'Samsung';
    if (k.contains('local')) return t('tur_telefon');
    if (k.contains('microsoft') || k.contains('exchange') || k.contains('outlook')) return 'Outlook';
    return '';
  }

  String get etiket => hesap.isNotEmpty && hesap != ad ? '$ad ($hesap)' : ad;
}

class DosyaSecimi {
  final String uri;
  final String ad;
  final AgacDosyasi? agac;
  DosyaSecimi(this.uri, this.ad, this.agac);
}

class Depo extends ChangeNotifier {
  AgacDosyasi agac = AgacDosyasi();
  Uye? ben;
  String? dosyaUri, dosyaAdi;
  int saat = 8, dakika = 0;
  String? kokId, odakId;
  bool takvimAcik = false;
  int? takvimId;
  String? takvimAdi;
  String dilTercihi = ''; // boş: telefonun dili
  bool kurulumBitti = false;
  bool _onarim1 = false; // eski ağaçlarda annesi/babası eksik çocukları bir kez eşle bağla

  /// Bir kerelik onarımda bağlanan çocuklar (ekranda "geri al" ile gösterilir).
  final onarim = ValueNotifier<List<(String, String)>>(const []);
  Map<String, bool> hatirlatma = {};
  Map<String, int> takvimIdleri = {};
  Map<String, String> takvimImzalari = {};
  String durum = 'yerel'; // yerel | bagli | esitleniyor | hata
  String? hata;
  DateTime? sonEsitleme;

  /// Tarayıcıda Google oturumunun süresi doldu; kullanıcı dokununca yeniden bağlanılır.
  bool girisGerek = false;

  Directory? _dizin;
  Timer? _esitGecikme, _takvimGecikme;
  bool _esitleniyor = false, _tekrar = false, _takvimde = false, _takvimTekrar = false;

  // ---------------- yükleme ve yerel kayıt ----------------
  /// Telefonda uygulama klasöründeki, tarayıcıda tarayıcı belleğindeki küçük bir dosyayı okur.
  Future<String?> _yerelOku(String ad) async {
    if (kIsWeb) return Yerel.webOku(ad);
    final f = File('${_dizin!.path}/$ad');
    return await f.exists() ? f.readAsString() : null;
  }

  Future<void> _yerelYaz(String ad, String metin) async {
    if (kIsWeb) {
      Yerel.webYaz(ad, metin);
      return;
    }
    final d = _dizin;
    if (d != null) await File('${d.path}/$ad').writeAsString(metin);
  }

  Future<void> yukle() async {
    try {
      if (!kIsWeb) _dizin = await getApplicationDocumentsDirectory();
      final c = await _yerelOku('cihaz.json');
      if (c != null) {
        final j = jsonDecode(c);
        if (j is Map) {
          ben = Uye.fromJson(j['ben']);
          dosyaUri = j['dosyaUri'] is String ? j['dosyaUri'] as String : null;
          dosyaAdi = j['dosyaAdi'] is String ? j['dosyaAdi'] as String : null;
          saat = sayi(j['saat']) ?? 8;
          dakika = sayi(j['dakika']) ?? 0;
          kokId = j['kokId'] is String ? j['kokId'] as String : null;
          takvimAcik = j['takvimAcik'] == true;
          takvimId = sayi(j['takvimId']);
          takvimAdi = j['takvimAdi'] is String ? j['takvimAdi'] as String : null;
          dilTercihi = j['dil'] is String ? j['dil'] as String : '';
          _onarim1 = j['onarim1'] == true;
          kurulumBitti = j['kurulum'] == true || (j['kurulum'] == null && ben != null);
          final h = j['hatirlatma'];
          if (h is Map) h.forEach((k, v) => hatirlatma['$k'] = v == true);
          final t = j['takvimIdleri'];
          if (t is Map) {
            t.forEach((k, v) {
              final n = sayi(v);
              if (n != null) takvimIdleri['$k'] = n;
            });
          }
          final s = j['takvimImzalari'];
          if (s is Map) s.forEach((k, v) => takvimImzalari['$k'] = '$v');
        }
      }
      final a = await _yerelOku('agac.json');
      if (a != null) agac = AgacDosyasi.cozumle(a) ?? AgacDosyasi();
    } catch (_) {}
    if (dosyaUri != null) durum = 'bagli';
    // Dosyaya bağlıysa onarım ilk eşitlemeden sonra yapılır (eski yerel kopya üzerinde değil).
    if (dosyaUri == null) _onarimYap();
    Timer.periodic(const Duration(seconds: 60), (_) => esitle());
    if (dosyaUri != null) esitle();
  }

  Future<void> _cihazKaydet() async {
    try {
      await _yerelYaz('cihaz.json', jsonEncode({
        'ben': ben?.toJson(),
        'dosyaUri': dosyaUri,
        'dosyaAdi': dosyaAdi,
        'saat': saat,
        'dakika': dakika,
        'kokId': kokId,
        'takvimAcik': takvimAcik,
        'takvimId': takvimId,
        'takvimAdi': takvimAdi,
        'dil': dilTercihi,
        'onarim1': _onarim1,
        'kurulum': kurulumBitti,
        'hatirlatma': hatirlatma,
        'takvimIdleri': takvimIdleri,
        'takvimImzalari': takvimImzalari,
      }));
    } catch (_) {}
  }

  Future<void> _agacKaydet() async {
    try {
      await _yerelYaz('agac.json', agac.metin());
    } catch (_) {}
  }

  void degisti() {
    notifyListeners();
    _agacKaydet();
    _esitGecikme?.cancel();
    _esitGecikme = Timer(const Duration(seconds: 2), esitle);
    _takvimZamanla();
  }

  // ---------------- kişiler ----------------
  Kisi? kisi(String? id) => id == null ? null : agac.kisiler[id];

  List<Kisi> get sirali =>
      agac.kisiler.values.toList()..sort((a, b) => trKarsilastir(a.tamAd, b.tamAd));

  String? get _ilkId {
    final s = sirali;
    return s.isEmpty ? null : s.first.id;
  }

  Kisi? get odak {
    if (odakId != null && agac.kisiler.containsKey(odakId)) return agac.kisiler[odakId];
    if (kokId != null && agac.kisiler.containsKey(kokId)) return agac.kisiler[kokId];
    return kisi(_ilkId);
  }

  void odakla(String id) {
    odakId = id;
    notifyListeners();
  }

  void kokYap(String id) {
    kokId = id;
    odakId = id;
    _cihazKaydet();
    notifyListeners();
  }

  int _yil(Kisi k) => k.dogum.yil ?? 9999;

  List<Kisi> cocuklari(String id) {
    final l = agac.kisiler.values.where((c) => c.anneId == id || c.babaId == id).toList();
    l.sort((a, b) {
      final c = _yil(a) - _yil(b);
      return c != 0 ? c : trKarsilastir(a.tamAd, b.tamAd);
    });
    return l;
  }

  List<Kisi> kardesleri(Kisi k) {
    if (k.anneId == null && k.babaId == null) return [];
    final l = agac.kisiler.values
        .where((o) =>
            o.id != k.id &&
            ((k.anneId != null && o.anneId == k.anneId) ||
                (k.babaId != null && o.babaId == k.babaId)))
        .toList();
    l.sort((a, b) => trKarsilastir(a.tamAd, b.tamAd));
    return l;
  }

  List<Kisi> esleri(Kisi k) => k.esIds.map(kisi).whereType<Kisi>().toList();

  /// [x] kişisinin, öbür ebeveyni boş olan çocuklarını eşi [y] ile bağlar:
  /// bir çift olunca çocuk büyük ihtimalle ikisinindir; değilse kullanıcı bağı sonra koparır.
  /// Değişen çocuklar [degisen] içine kopya olarak yazılır. Dönen: (çocuk id, 'anne' | 'baba').
  List<(String, String)> ortakCocuklariBagla(String x, Kisi y, Map<String, Kisi> degisen) {
    bool bos(String? id) => id == null || id.isEmpty || (kisi(id) == null && !degisen.containsKey(id));
    final out = <(String, String)>[];
    for (final c0 in agac.kisiler.values.toList()) {
      if (c0.id == x || c0.id == y.id) continue;
      final c = degisen[c0.id] ?? c0;
      if (c.anneId == x && bos(c.babaId) && y.cinsiyet != 'K') {
        (degisen[c0.id] ??= c0.kopya()).babaId = y.id;
        out.add((c0.id, 'baba'));
      } else if (c.babaId == x && bos(c.anneId) && y.cinsiyet != 'E') {
        (degisen[c0.id] ??= c0.kopya()).anneId = y.id;
        out.add((c0.id, 'anne'));
      }
    }
    return out;
  }

  /// [ortakCocuklariBagla] ile kurulan bağları çözer (geri al).
  void baglariCoz(List<(String, String)> l) {
    final liste = <Kisi>[];
    for (final (id, rol) in l) {
      final k = kisi(id)?.kopya();
      if (k == null) continue;
      if (rol == 'anne') {
        k.anneId = null;
      } else {
        k.babaId = null;
      }
      liste.add(k);
    }
    if (liste.isNotEmpty) kaydet(liste);
  }

  /// Önceki sürümlerde eşten önce eklenen çocuklar tek ebeveynli kalmıştı.
  /// Tek eşi olan herkesin, öbür ebeveyni boş çocuklarını bir kez o eşe bağlar.
  void _onarimYap() {
    if (_onarim1) return;
    _onarim1 = true;
    _cihazKaydet();
    if (!kurulumBitti || agac.kisiler.isEmpty) return;
    final d = <String, Kisi>{};
    final l = <(String, String)>[];
    for (final x in agac.kisiler.values.toList()) {
      final es = esleri(x);
      if (es.length == 1) l.addAll(ortakCocuklariBagla(x.id, es.first, d));
    }
    if (d.isEmpty) return;
    kaydet(d.values.toList());
    onarim.value = l;
  }

  String uyeAdi(String? id) {
    if (id == null) return t('uye_sahip');
    if (id == ben?.id) return t('uye_sen');
    return agac.uyeler[id]?.ad ?? t('uye_biri');
  }

  // ---------------- izinler ----------------
  bool get paylasimli => dosyaUri != null && agac.sahip != null;
  bool get sahipBen => agac.sahip == null || agac.sahip!.id == ben?.id;

  bool dogrudan(Kisi k) =>
      sahipBen || (k.ekleyen != null && k.ekleyen == ben?.id);

  bool onaylayabilir(Istek i) {
    if (sahipBen) return true;
    final k = agac.kisiler[i.kisiId];
    return k != null && k.ekleyen != null && k.ekleyen == ben?.id;
  }

  List<Istek> get bekleyenler => agac.istekler.values
      .where((i) => i.durum == 'bekliyor' && i.kimden != ben?.id && onaylayabilir(i))
      .toList()
    ..sort((a, b) => b.tarih - a.tarih);

  List<Istek> get isteklerim => agac.istekler.values
      .where((i) => i.kimden == ben?.id)
      .toList()
    ..sort((a, b) => b.tarih - a.tarih);

  String _rastgele() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  String yeniId() => 'p_${_rastgele()}';

  int get _simdi => DateTime.now().millisecondsSinceEpoch;

  /// Kişileri kaydeder. Başkasının eklediği kişide boş alanı doldurmak serbesttir;
  /// dolu bir alanı değiştirmek onay isteği olur. Oluşan istek sayısını döndürür.
  int kaydet(List<Kisi> liste) {
    final now = _simdi;
    var istek = 0;
    for (final p in liste) {
      final eski = agac.kisiler[p.id];
      if (eski == null) {
        p.ekleyen ??= ben?.id;
        p.guncelleme = now;
        agac.kisiler[p.id] = p;
        continue;
      }
      if (dogrudan(eski)) {
        p.guncelleme = now;
        agac.kisiler[p.id] = p;
        continue;
      }
      final hedef = eski.kopya();
      final degisen = <String>[];
      final es = <String, dynamic>{}, ye = <String, dynamic>{};
      var eklendi = false;
      for (final a in Kisi.alanlar) {
        dynamic ev = eski.alan(a);
        final dynamic yv = p.alan(a);
        if ((a == 'anneId' || a == 'babaId') && ev is String && !agac.kisiler.containsKey(ev)) {
          ev = null;
        }
        if (a == 'esIds') {
          final eL = (ev as List<String>).where(agac.kisiler.containsKey).toList();
          final yL = yv as List<String>;
          final eklenen = yL.where((x) => !eL.contains(x)).toList();
          final cikan = eL.where((x) => !yL.contains(x)).toList();
          if (eklenen.isNotEmpty) {
            hedef.esIds = {...hedef.esIds, ...eklenen}.toList();
            eklendi = true;
          }
          if (cikan.isNotEmpty) {
            degisen.add(a);
            es[a] = eL;
            ye[a] = yL;
          }
          continue;
        }
        if (ayniMi(ev, yv)) continue;
        if (bosMu(ev)) {
          hedef.alanAyarla(a, yv);
          eklendi = true;
        } else {
          degisen.add(a);
          es[a] = ev;
          ye[a] = yv;
        }
      }
      if (eklendi) {
        hedef.guncelleme = now;
        agac.kisiler[p.id] = hedef;
      }
      if (degisen.isNotEmpty && ben != null) {
        final id = 'r_${_rastgele()}';
        agac.istekler[id] = Istek(
            id: id, kimden: ben!.id, kisiId: p.id, alanlar: degisen,
            eski: es, yeni: ye, tarih: now, guncelleme: now);
        istek++;
      }
    }
    degisti();
    return istek;
  }

  /// Siler ya da (başkasının eklediği kişiyse) silme isteği gönderir.
  /// Silindiyse geri almak için kişinin kopyasını döndürür.
  Kisi? sil(Kisi k) {
    final now = _simdi;
    if (!dogrudan(k)) {
      final id = 'r_${_rastgele()}';
      agac.istekler[id] = Istek(
          id: id, kimden: ben?.id ?? '', kisiId: k.id, sil: true, tarih: now, guncelleme: now);
      degisti();
      return null;
    }
    final yedek = k.kopya();
    agac.kisiler.remove(k.id);
    agac.silinenler[k.id] = now;
    if (odakId == k.id) odakId = null;
    degisti();
    return yedek;
  }

  void geriAl(Kisi k) {
    k.guncelleme = _simdi;
    agac.kisiler[k.id] = k;
    degisti();
  }

  void onayla(Istek i) {
    final now = _simdi;
    final k = agac.kisiler[i.kisiId];
    if (k != null) {
      if (i.sil) {
        agac.kisiler.remove(k.id);
        agac.silinenler[k.id] = now;
      } else {
        final h = k.kopya();
        for (final a in i.alanlar) {
          h.alanAyarla(a, i.yeni[a]);
        }
        h.guncelleme = now;
        agac.kisiler[k.id] = h;
      }
    }
    i.durum = 'onay';
    i.karar = ben?.id;
    i.guncelleme = now;
    degisti();
  }

  void reddet(Istek i) {
    i.durum = 'ret';
    i.karar = ben?.id;
    i.guncelleme = _simdi;
    degisti();
  }

  // ---------------- kimlik ----------------
  void benAyarla(String ad) {
    ben = Uye(ben?.id ?? 'u_${_rastgele()}', ad.trim());
    if (dosyaUri != null) agac.uyeler[ben!.id] = Uye(ben!.id, ben!.ad);
    if (agac.sahip?.id == ben!.id) agac.sahip = Uye(ben!.id, ben!.ad);
    _cihazKaydet();
    degisti();
  }

  void kurulumuBitir() {
    kurulumBitti = true;
    _cihazKaydet();
    notifyListeners();
  }

  /// Yeni telefonda ağacı açan kişi listedeki kendi adını seçince eski kimliğiyle devam eder.
  void kimlikAl(Uye u) {
    final eski = ben?.id;
    final ad = (ben?.ad ?? '').isNotEmpty ? ben!.ad : u.ad;
    ben = Uye(u.id, ad);
    if (eski != null && eski != u.id) {
      for (final k in agac.kisiler.values) {
        if (k.ekleyen == eski) k.ekleyen = u.id;
      }
      for (final i in agac.istekler.values.toList()) {
        if (i.kimden == eski) agac.istekler.remove(i.id);
      }
      agac.uyeler.remove(eski);
      if (agac.sahip?.id == eski) agac.sahip = null;
    }
    _cihazKaydet();
    notifyListeners();
  }

  // ---------------- dosya ve eşitleme ----------------
  Future<String?> yeniDosya() async {
    final uri = await Yerel.dosyaOlustur('soyagaci.json');
    if (uri == null) return null;
    agac.sahip = ben;
    for (final k in agac.kisiler.values) {
      k.ekleyen ??= ben?.id;
    }
    if (ben != null) agac.uyeler[ben!.id] = Uye(ben!.id, ben!.ad);
    dosyaUri = uri;
    dosyaAdi = await Yerel.dosyaAdi(uri) ?? 'soyagaci.json';
    final ok = await Yerel.yaz(uri, agac.metin());
    durum = ok ? 'bagli' : 'hata';
    hata = ok ? null : t('hata_yaz');
    sonEsitleme = ok ? DateTime.now() : null;
    await _cihazKaydet();
    await _agacKaydet();
    notifyListeners();
    return ok ? t('dosya_olustu', {'ad': dosyaAdi}) : hata;
  }

  Future<DosyaSecimi?> dosyaSec() async {
    final uri = await Yerel.dosyaAc();
    if (uri == null) return null;
    final metin = await Yerel.oku(uri);
    final ad = await Yerel.dosyaAdi(uri) ?? t('agac_dosyasi');
    final a = AgacDosyasi.cozumle(metin);
    if (a == null && metin != null && metin.trim().isNotEmpty) {
      await Yerel.izniBirak(uri);
      throw YerelHata(t('hata_tur'));
    }
    return DosyaSecimi(uri, ad, a);
  }

  /// Seçilen dosyaya bağlanır. [yereliKoru] doğruysa bu telefondaki kişiler de ağaca eklenir.
  Future<String> katil(DosyaSecimi s, {required bool yereliKoru}) async {
    final uzak = s.agac;
    if (uzak == null) {
      agac.sahip = ben;
      for (final k in agac.kisiler.values) {
        k.ekleyen ??= ben?.id;
      }
    } else {
      uzak.sahip ??= ben;
      if (yereliKoru) {
        for (final k in agac.kisiler.values) {
          k.ekleyen ??= ben?.id;
        }
        agac = AgacDosyasi.birlestir(agac, uzak);
      } else {
        agac = uzak;
        odakId = null;
      }
    }
    if (ben != null) agac.uyeler[ben!.id] = Uye(ben!.id, ben!.ad);
    dosyaUri = s.uri;
    dosyaAdi = s.ad;
    await _cihazKaydet();
    await _agacKaydet();
    await esitle();
    return durum == 'hata' ? (hata ?? t('hata_baglanti')) : t('baglandin', {'ad': s.ad});
  }

  Future<void> baglantiyiKes() async {
    final u = dosyaUri;
    dosyaUri = null;
    dosyaAdi = null;
    durum = 'yerel';
    hata = null;
    girisGerek = false;
    if (u != null) await Yerel.izniBirak(u);
    await _cihazKaydet();
    notifyListeners();
  }

  Future<void> esitle() async {
    final uri = dosyaUri;
    if (uri == null) return;
    if (_esitleniyor) {
      _tekrar = true;
      return;
    }
    _esitleniyor = true;
    durum = 'esitleniyor';
    notifyListeners();
    try {
      final metin = await Yerel.oku(uri);
      final uzak = AgacDosyasi.cozumle(metin);
      if (uzak == null && metin != null && metin.trim().isNotEmpty) {
        throw YerelHata(t('hata_tur'));
      }
      final bir = uzak == null ? agac : AgacDosyasi.birlestir(agac, uzak);
      bir.sahip ??= ben;
      if (ben != null) bir.uyeler[ben!.id] = Uye(ben!.id, ben!.ad);
      agac = bir;
      if (uzak == null || uzak.imza() != bir.imza()) {
        final ok = await Yerel.yaz(uri, bir.metin());
        if (!ok) throw YerelHata(t('hata_yaz'));
      }
      durum = 'bagli';
      hata = null;
      girisGerek = false;
      sonEsitleme = DateTime.now();
      _onarimYap();
      await _agacKaydet();
      _takvimZamanla();
    } catch (e) {
      durum = 'hata';
      hata = e.toString();
      girisGerek = e is YerelHata && e.kod == 'giris';
    }
    _esitleniyor = false;
    notifyListeners();
    if (_tekrar) {
      _tekrar = false;
      esitle();
    }
  }

  /// Web sürümünden alınan yedek dosyasını bu ağaca ekler.
  Future<String> yedektenYukle() async {
    final uri = await Yerel.dosyaAc();
    if (uri == null) return '';
    final metin = await Yerel.oku(uri);
    await Yerel.izniBirak(uri);
    final a = AgacDosyasi.cozumle(metin);
    if (a == null) return t('hata_tur');
    var n = 0;
    for (final k in a.kisiler.values) {
      k.ekleyen ??= ben?.id;
      final e = agac.kisiler[k.id];
      if (e == null || k.guncelleme >= e.guncelleme) {
        agac.kisiler[k.id] = k;
        n++;
      }
    }
    kokId ??= a.kokId;
    await _cihazKaydet();
    degisti();
    return t('n_yuklendi', {'n': n});
  }

  // ---------------- doğum ve anma günleri ----------------
  bool olayAcik(Kisi k, String tur) =>
      hatirlatma['${k.id}:$tur'] ?? (tur == 'dg' ? k.hatirlat : k.anmaHatirlat);

  void olayAyarla(Kisi k, String tur, bool v) {
    hatirlatma['${k.id}:$tur'] = v;
    _cihazKaydet();
    notifyListeners();
    _takvimZamanla();
  }

  Olay? olayOlustur(Kisi k) {
    final tur = k.vefat ? 'an' : 'dg';
    final t = k.vefat ? k.vefatTarihi : k.dogum;
    if (!t.gunAyVar) return null;
    final b = bugun();
    var d = gunOlustur(b.year, t.ay!, t.gun!);
    if (d.isBefore(b)) d = gunOlustur(b.year + 1, t.ay!, t.gun!);
    return Olay(k, tur, t.ay!, t.gun!, t.yil, d, olayAcik(k, tur));
  }

  List<Olay> olaylar() {
    final out = agac.kisiler.values.map(olayOlustur).whereType<Olay>().toList();
    out.sort((x, y) {
      final c = x.sonraki.compareTo(y.sonraki);
      return c != 0 ? c : trKarsilastir(x.kisi.tamAd, y.kisi.tamAd);
    });
    return out;
  }

  String olayAciklama(Olay o) {
    final k = o.kisi;
    final p = <String>[
      if (k.dogum.metin.isNotEmpty) t('d_dogum', {'x': k.dogum.metin}),
      if (k.vefat && k.vefatTarihi.metin.isNotEmpty) t('d_vefat', {'x': k.vefatTarihi.metin}),
      if (k.yer.isNotEmpty) t('d_yer', {'x': k.yer}),
      if (k.kizlikSoyadi.isNotEmpty) t('d_kizlik', {'x': k.kizlikSoyadi}),
      t('d_kaynak'),
    ];
    return p.join('\n');
  }

  void saatAyarla(int s, int d) {
    saat = s;
    dakika = d;
    _cihazKaydet();
    notifyListeners();
    _takvimZamanla();
  }

  Future<String?> takvimiAc(bool v) async {
    if (!v) {
      takvimAcik = false;
      if (kIsWeb) {
        try {
          await Yerel.webTakvimKapat();
        } catch (_) {}
      }
      for (final id in kIsWeb ? const <int>[] : takvimIdleri.values) {
        try {
          await Yerel.takvimSil(id);
        } catch (_) {}
      }
      takvimIdleri.clear();
      takvimImzalari.clear();
      await _cihazKaydet();
      notifyListeners();
      return t('tk_kaldirildi');
    }
    try {
      final ok = await Yerel.takvimIzni();
      if (!ok) return t(kIsWeb ? 'gtk_izin_yok' : 'tk_izin_yok');
    } on YerelHata catch (e) {
      return e.mesaj;
    }
    takvimAcik = true;
    await _cihazKaydet();
    notifyListeners();
    await takvimGuncelle();
    return t(kIsWeb ? 'gtk_eklendi' : 'tk_eklendi');
  }

  Future<List<TakvimBilgi>> takvimleriGetir() async {
    final l = await Yerel.takvimler();
    final out = l.map(TakvimBilgi.fromMap).whereType<TakvimBilgi>().toList();
    out.sort((a, b) {
      if (a.birincil != b.birincil) return a.birincil ? -1 : 1;
      return trKarsilastir(a.etiket, b.etiket);
    });
    return out;
  }

  /// Uygulama dilini değiştirir ('' = telefonun dili). Takvim başlıkları da yeni dile çevrilir.
  Future<void> dilDegistir(String kod) async {
    dilTercihi = kod;
    dilAyarla(kod);
    await _cihazKaydet();
    notifyListeners();
    _takvimZamanla();
  }

  /// Hatırlatmaların yazılacağı takvimi değiştirir; eski takvimdeki etkinlikleri siler.
  Future<void> takvimDegistir(TakvimBilgi t) async {
    if (t.id == takvimId) return;
    for (final id in takvimIdleri.values) {
      try {
        await Yerel.takvimSil(id);
      } catch (_) {}
    }
    takvimIdleri.clear();
    takvimImzalari.clear();
    takvimId = t.id;
    takvimAdi = t.etiket;
    await _cihazKaydet();
    notifyListeners();
    await takvimGuncelle();
  }

  void _takvimZamanla() {
    if (!takvimAcik) return;
    _takvimGecikme?.cancel();
    _takvimGecikme = Timer(const Duration(seconds: 2), takvimGuncelle);
  }

  Future<void> takvimGuncelle() async {
    if (!takvimAcik) return;
    if (_takvimde) {
      _takvimTekrar = true;
      return;
    }
    _takvimde = true;
    try {
      final istenen = <String, Olay>{};
      for (final o in olaylar()) {
        if (o.acik) istenen[o.anahtar] = o;
      }
      for (final e in istenen.entries) {
        final o = e.value;
        final g = gunOlustur(bugun().year, o.ay, o.gun);
        final t = DateTime(g.year, g.month, g.day, saat, dakika);
        final aciklama = olayAciklama(o);
        final imza = '${o.baslik}|$aciklama|${t.millisecondsSinceEpoch}|${o.kural}';
        if (takvimImzalari[e.key] == imza && takvimIdleri.containsKey(e.key)) continue;
        try {
          final id = await Yerel.takvimYaz(
              id: takvimIdleri[e.key],
              takvim: takvimId,
              anahtar: e.key,
              baslik: o.baslik,
              aciklama: aciklama,
              baslangic: t.millisecondsSinceEpoch,
              kural: o.kural);
          if (id != null) {
            takvimIdleri[e.key] = id;
            takvimImzalari[e.key] = imza;
          }
        } catch (_) {}
      }
      for (final k in takvimIdleri.keys.toList()) {
        if (!istenen.containsKey(k)) {
          try {
            await Yerel.takvimSil(takvimIdleri[k]!, anahtar: k);
          } catch (_) {}
          takvimIdleri.remove(k);
          takvimImzalari.remove(k);
        }
      }
      await _cihazKaydet();
    } finally {
      _takvimde = false;
    }
    if (_takvimTekrar) {
      _takvimTekrar = false;
      takvimGuncelle();
    }
  }
}
