// Veri modeli. JSON biçimi web sürümüyle aynıdır; web yedeği doğrudan açılır.
import 'dart:convert';

import 'dil.dart';
import 'yardim.dart';

int? sayi(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

String yazi(dynamic v) => v is String ? v : '';

class Tarih {
  int? gun, ay, yil;
  Tarih({this.gun, this.ay, this.yil});

  factory Tarih.fromJson(dynamic j) {
    if (j is! Map) return Tarih();
    final g = sayi(j['gun']), a = sayi(j['ay']), y = sayi(j['yil']);
    return Tarih(
      gun: g != null && g >= 1 && g <= 31 ? g : null,
      ay: a != null && a >= 1 && a <= 12 ? a : null,
      yil: y != null && y >= 1000 && y <= 2200 ? y : null,
    );
  }

  Map<String, dynamic> toJson() => {'gun': gun, 'ay': ay, 'yil': yil};
  bool get bos => gun == null && ay == null && yil == null;
  bool get gunAyVar => gun != null && ay != null;

  String get metin => tarihMetni(gun: gun, ay: ay, yil: yil);
}

class Kisi {
  String id;
  String ad = '', soyad = '', kizlikSoyadi = '', cinsiyet = '';
  String soyadGosterim = 'es';
  Tarih dogum = Tarih();
  String il = '', ilce = '', koy = '';
  bool vefat = false;
  Tarih vefatTarihi = Tarih();
  String? anneId, babaId;
  List<String> esIds = [];
  String not = '';
  String foto = '';
  int guncelleme = 0;
  String? ekleyen;
  bool hatirlat = true;
  bool anmaHatirlat = true;
  Map<String, dynamic> ek = {};

  Kisi(this.id);

  static final _idDeseni = RegExp(r'^p_[A-Za-z0-9_-]{1,40}$');
  static bool gecerliId(dynamic v) => v is String && _idDeseni.hasMatch(v);

  static Kisi? fromJson(dynamic j) {
    if (j is! Map || !gecerliId(j['id'])) return null;
    final k = Kisi(j['id'] as String);
    k.ek = Map<String, dynamic>.from(j);
    k.ad = yazi(j['ad']);
    k.soyad = yazi(j['soyad']);
    k.kizlikSoyadi = yazi(j['kizlikSoyadi']);
    k.cinsiyet = j['cinsiyet'] == 'K' ? 'K' : j['cinsiyet'] == 'E' ? 'E' : '';
    final g = j['soyadGosterim'];
    k.soyadGosterim = (g == 'iki' || g == 'kizlik') ? g as String : 'es';
    k.dogum = Tarih.fromJson(j['dogum']);
    final y = j['dogumYeri'];
    if (y is Map) {
      k.il = yazi(y['il']);
      k.ilce = yazi(y['ilce']);
      k.koy = yazi(y['koy']);
    }
    k.vefat = j['vefat'] == true;
    k.vefatTarihi = Tarih.fromJson(j['vefatTarihi']);
    if (k.vefatTarihi.yil == null) {
      final vy = sayi(j['vefatYili']);
      if (vy != null && vy >= 1000 && vy <= 2200) k.vefatTarihi.yil = vy;
    }
    k.anneId = gecerliId(j['anneId']) ? j['anneId'] as String : null;
    k.babaId = gecerliId(j['babaId']) ? j['babaId'] as String : null;
    final es = j['esIds'];
    k.esIds = es is List ? es.where(gecerliId).cast<String>().toSet().toList() : [];
    k.not = yazi(j['not']);
    final f = yazi(j['foto']);
    k.foto = RegExp(r'^data:image/(jpeg|png|webp);base64,').hasMatch(f) ? f : '';
    k.guncelleme = sayi(j['guncelleme']) ?? 0;
    k.ekleyen = j['ekleyen'] is String ? j['ekleyen'] as String : null;
    k.hatirlat = j['hatirlat'] != false;
    k.anmaHatirlat = j['anmaHatirlat'] != false;
    return k;
  }

  Map<String, dynamic> toJson() {
    final m = Map<String, dynamic>.from(ek);
    m.addAll({
      'id': id,
      'ad': ad,
      'soyad': soyad,
      'kizlikSoyadi': kizlikSoyadi,
      'cinsiyet': cinsiyet,
      'soyadGosterim': soyadGosterim,
      'dogum': dogum.toJson(),
      'dogumYeri': {'il': il, 'ilce': ilce, 'koy': koy},
      'vefat': vefat,
      'vefatTarihi': vefat ? vefatTarihi.toJson() : null,
      'vefatYili': vefat ? vefatTarihi.yil : null,
      'anneId': anneId,
      'babaId': babaId,
      'esIds': esIds,
      'not': not,
      'foto': foto,
      'guncelleme': guncelleme,
      'ekleyen': ekleyen,
      'hatirlat': hatirlat,
      'anmaHatirlat': anmaHatirlat,
    });
    return m;
  }

  Kisi kopya() => Kisi.fromJson(jsonDecode(jsonEncode(toJson())))!;

  // --- görünen ad ---
  String get soyadlar {
    final k = kizlikSoyadi, s = soyad;
    if (cinsiyet == 'K' && k.isNotEmpty) {
      if (soyadGosterim == 'kizlik' || s.isEmpty) return k;
      if (soyadGosterim == 'iki' && s != k) return '$k $s';
    }
    return s.isNotEmpty ? s : k;
  }

  String get tamAd {
    final s = [ad, soyadlar].where((x) => x.isNotEmpty).join(' ');
    return s.isEmpty ? t('isimsiz') : s;
  }

  String get kizlikNotu => cinsiyet == 'K' &&
          kizlikSoyadi.isNotEmpty &&
          soyadGosterim == 'es' &&
          soyad.isNotEmpty &&
          soyad != kizlikSoyadi
      ? kizlikSoyadi
      : '';

  String get basHarf {
    final a = ad.isNotEmpty ? ad.substring(0, 1) : '';
    final parcalar = soyadlar.split(' ');
    final s = parcalar.last.isNotEmpty ? parcalar.last.substring(0, 1) : '';
    final h = trBuyuk(a + s);
    return h.isEmpty ? '?' : h;
  }

  String get babaSoyadi => kizlikSoyadi.isNotEmpty ? kizlikSoyadi : soyad;

  String get yer => [koy, ilce, il].where((x) => x.isNotEmpty).join(', ');

  int? get yas {
    final y = dogum.yil;
    if (y == null) return null;
    final b = bugun();
    var a = b.year - y;
    if (dogum.gunAyVar && gunOlustur(b.year, dogum.ay!, dogum.gun!).isAfter(b)) a--;
    return a;
  }

  int? get vefatYasi {
    final b = dogum, d = vefatTarihi;
    if (b.yil == null || d.yil == null) return null;
    var a = d.yil! - b.yil!;
    if (b.ay != null && d.ay != null &&
        (d.ay! < b.ay! || (d.ay == b.ay && b.gun != null && d.gun != null && d.gun! < b.gun!))) {
      a--;
    }
    return a >= 0 ? a : null;
  }

  String get hayat {
    if (vefat) return '${dogum.yil ?? '?'}–${vefatTarihi.yil ?? '?'}';
    final a = yas;
    return a != null ? t('n_yasinda', {'n': a}) : '';
  }

  // --- izin karşılaştırması için düz alanlar ---
  static const alanlar = [
    'ad', 'soyad', 'kizlikSoyadi', 'cinsiyet', 'soyadGosterim',
    'dogum.gun', 'dogum.ay', 'dogum.yil', 'il', 'ilce', 'koy',
    'vefat', 'vefatTarihi.gun', 'vefatTarihi.ay', 'vefatTarihi.yil',
    'anneId', 'babaId', 'esIds', 'not', 'foto'
  ];

  dynamic alan(String k) {
    switch (k) {
      case 'ad': return ad;
      case 'soyad': return soyad;
      case 'kizlikSoyadi': return kizlikSoyadi;
      case 'cinsiyet': return cinsiyet;
      case 'soyadGosterim': return soyadGosterim;
      case 'dogum.gun': return dogum.gun;
      case 'dogum.ay': return dogum.ay;
      case 'dogum.yil': return dogum.yil;
      case 'il': return il;
      case 'ilce': return ilce;
      case 'koy': return koy;
      case 'vefat': return vefat;
      case 'vefatTarihi.gun': return vefatTarihi.gun;
      case 'vefatTarihi.ay': return vefatTarihi.ay;
      case 'vefatTarihi.yil': return vefatTarihi.yil;
      case 'anneId': return anneId;
      case 'babaId': return babaId;
      case 'esIds': return List<String>.from(esIds);
      case 'not': return not;
      case 'foto': return foto;
    }
    return null;
  }

  void alanAyarla(String k, dynamic v) {
    switch (k) {
      case 'ad': ad = yazi(v); break;
      case 'soyad': soyad = yazi(v); break;
      case 'kizlikSoyadi': kizlikSoyadi = yazi(v); break;
      case 'cinsiyet': cinsiyet = v == 'K' ? 'K' : v == 'E' ? 'E' : ''; break;
      case 'soyadGosterim': soyadGosterim = (v == 'iki' || v == 'kizlik') ? v as String : 'es'; break;
      case 'dogum.gun': dogum.gun = sayi(v); break;
      case 'dogum.ay': dogum.ay = sayi(v); break;
      case 'dogum.yil': dogum.yil = sayi(v); break;
      case 'il': il = yazi(v); break;
      case 'ilce': ilce = yazi(v); break;
      case 'koy': koy = yazi(v); break;
      case 'vefat': vefat = v == true; break;
      case 'vefatTarihi.gun': vefatTarihi.gun = sayi(v); break;
      case 'vefatTarihi.ay': vefatTarihi.ay = sayi(v); break;
      case 'vefatTarihi.yil': vefatTarihi.yil = sayi(v); break;
      case 'anneId': anneId = Kisi.gecerliId(v) ? v as String : null; break;
      case 'babaId': babaId = Kisi.gecerliId(v) ? v as String : null; break;
      case 'esIds': esIds = v is List ? v.where(Kisi.gecerliId).cast<String>().toList() : []; break;
      case 'not': not = yazi(v); break;
      case 'foto': foto = yazi(v); break;
    }
  }

  static String alanEtiketi(String k) {
    const a = {
      'ad': 'ad', 'soyad': 'soyad', 'kizlikSoyadi': 'kizlik_soyadi', 'cinsiyet': 'cinsiyet',
      'soyadGosterim': 'kullandigi_soyad', 'il': 'il_alan', 'ilce': 'ilce_alan', 'koy': 'koy_alan',
      'vefat': 'vefat', 'anneId': 'annesi', 'babaId': 'babasi', 'esIds': 'k_esi', 'not': 'not',
      'foto': 'fotograf', 'dogum.gun': 'a_dgun', 'dogum.ay': 'a_day', 'dogum.yil': 'a_dyil',
      'vefatTarihi.gun': 'a_vgun', 'vefatTarihi.ay': 'a_vay', 'vefatTarihi.yil': 'a_vyil',
    };
    return a[k] == null ? k : t(a[k]!);
  }
}

bool bosMu(dynamic v) =>
    v == null || v == '' || v == false || (v is List && v.isEmpty);

bool ayniMi(dynamic a, dynamic b) {
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    final x = a.map((e) => '$e').toList()..sort();
    final y = b.map((e) => '$e').toList()..sort();
    for (var i = 0; i < x.length; i++) {
      if (x[i] != y[i]) return false;
    }
    return true;
  }
  if (bosMu(a) && bosMu(b)) return true;
  return a == b;
}

class Uye {
  final String id;
  String ad;
  Uye(this.id, this.ad);
  static Uye? fromJson(dynamic j) =>
      j is Map && j['id'] is String ? Uye(j['id'] as String, yazi(j['ad'])) : null;
  Map<String, dynamic> toJson() => {'id': id, 'ad': ad};
}

class Istek {
  final String id;
  final String kimden;
  final String kisiId;
  final bool sil;
  final List<String> alanlar;
  final Map<String, dynamic> eski, yeni;
  String durum; // bekliyor | onay | ret
  String? karar;
  final int tarih;
  int guncelleme;

  Istek({
    required this.id,
    required this.kimden,
    required this.kisiId,
    this.sil = false,
    this.alanlar = const [],
    this.eski = const {},
    this.yeni = const {},
    this.durum = 'bekliyor',
    this.karar,
    required this.tarih,
    required this.guncelleme,
  });

  static Istek? fromJson(dynamic j) {
    if (j is! Map || j['id'] is! String || j['kisiId'] is! String) return null;
    return Istek(
      id: j['id'] as String,
      kimden: yazi(j['kimden']),
      kisiId: j['kisiId'] as String,
      sil: j['sil'] == true,
      alanlar: j['alanlar'] is List ? (j['alanlar'] as List).whereType<String>().toList() : [],
      eski: j['eski'] is Map ? Map<String, dynamic>.from(j['eski'] as Map) : {},
      yeni: j['yeni'] is Map ? Map<String, dynamic>.from(j['yeni'] as Map) : {},
      durum: j['durum'] == 'onay' || j['durum'] == 'ret' ? j['durum'] as String : 'bekliyor',
      karar: j['karar'] is String ? j['karar'] as String : null,
      tarih: sayi(j['tarih']) ?? 0,
      guncelleme: sayi(j['guncelleme']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id, 'kimden': kimden, 'kisiId': kisiId, 'sil': sil,
        'alanlar': alanlar, 'eski': eski, 'yeni': yeni, 'durum': durum,
        'karar': karar, 'tarih': tarih, 'guncelleme': guncelleme,
      };
}

class AgacDosyasi {
  Uye? sahip;
  Map<String, Uye> uyeler = {};
  Map<String, Kisi> kisiler = {};
  Map<String, int> silinenler = {};
  Map<String, Istek> istekler = {};
  String? kokId;

  AgacDosyasi();

  static AgacDosyasi? cozumle(String? metin) {
    if (metin == null || metin.trim().isEmpty) return null;
    try {
      final j = jsonDecode(metin);
      if (j is! Map || j['app'] != 'soyagaci') return null;
      final a = AgacDosyasi();
      a.sahip = Uye.fromJson(j['sahip']);
      final u = j['uyeler'];
      if (u is List) {
        for (final x in u) {
          final y = Uye.fromJson(x);
          if (y != null) a.uyeler[y.id] = y;
        }
      }
      final k = j['kisiler'];
      if (k is List) {
        for (final x in k) {
          final y = Kisi.fromJson(x);
          if (y != null) a.kisiler[y.id] = y;
        }
      }
      final s = j['silinenler'];
      if (s is Map) {
        s.forEach((key, val) {
          final t = sayi(val);
          if (key is String && t != null) a.silinenler[key] = t;
        });
      }
      final i = j['istekler'];
      if (i is List) {
        for (final x in i) {
          final y = Istek.fromJson(x);
          if (y != null) a.istekler[y.id] = y;
        }
      }
      final ay = j['ayarlar'];
      if (ay is Map && Kisi.gecerliId(ay['kokId'])) a.kokId = ay['kokId'] as String;
      return a;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toJson() => {
        'app': 'soyagaci',
        'surum': 2,
        'tarih': DateTime.now().toUtc().toIso8601String(),
        'sahip': sahip?.toJson(),
        'uyeler': uyeler.values.map((e) => e.toJson()).toList(),
        'kisiler': kisiler.values.map((e) => e.toJson()).toList(),
        'silinenler': silinenler,
        'istekler': istekler.values.map((e) => e.toJson()).toList(),
        'ayarlar': {'kokId': kokId},
      };

  String metin() => jsonEncode(toJson());

  /// İki kopyayı kaybetmeden birleştirir: her kişi ve istek için en yeni hali kalır.
  static AgacDosyasi birlestir(AgacDosyasi a, AgacDosyasi b) {
    final r = AgacDosyasi();
    r.sahip = b.sahip ?? a.sahip;
    r.kokId = a.kokId ?? b.kokId;
    r.uyeler.addAll(b.uyeler);
    r.uyeler.addAll(a.uyeler);
    r.silinenler.addAll(b.silinenler);
    a.silinenler.forEach((k, v) {
      final o = r.silinenler[k];
      if (o == null || v > o) r.silinenler[k] = v;
    });
    for (final k in {...a.kisiler.keys, ...b.kisiler.keys}) {
      final x = a.kisiler[k], y = b.kisiler[k];
      final s = x == null ? y! : y == null ? x : (x.guncelleme >= y.guncelleme ? x : y);
      final t = r.silinenler[k];
      if (t != null && t >= s.guncelleme) continue;
      r.kisiler[k] = s;
    }
    for (final k in {...a.istekler.keys, ...b.istekler.keys}) {
      final x = a.istekler[k], y = b.istekler[k];
      r.istekler[k] = x == null ? y! : y == null ? x : (x.guncelleme >= y.guncelleme ? x : y);
    }
    return r;
  }

  /// Değişiklik olup olmadığını anlamak için kısa imza.
  String imza() {
    final p = kisiler.values.map((k) => '${k.id}:${k.guncelleme}').toList()..sort();
    final i = istekler.values.map((k) => '${k.id}:${k.guncelleme}').toList()..sort();
    final s = silinenler.entries.map((e) => '${e.key}:${e.value}').toList()..sort();
    final u = uyeler.values.map((e) => '${e.id}:${e.ad}').toList()..sort();
    return '${sahip?.id}|${p.join(',')}|${i.join(',')}|${s.join(',')}|${u.join(',')}';
  }
}
