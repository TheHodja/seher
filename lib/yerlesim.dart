// Dışa aktarılan soy ağacının yerleşimi: kişiler kuşak kuşak satırlara dizilir,
// eşler ve bir çocuğun anne-babası yan yana durur, satırlar birbirine göre
// ortalanır. Çizimden bağımsızdır; PNG ve PDF aynı yerleşimi kullanır.
import 'dart:collection';
import 'dart:math' as m;

import 'model.dart';

const double kutuG = 168, kutuY = 58; // kutu genişliği / yüksekliği
const double esArasi = 16, birimArasi = 28, satirArasi = 70;
const double kenar = 40, baslikAlani = 80;

class Nokta {
  final double x, y;
  const Nokta(this.x, this.y);
}

class Yerlesim {
  /// Kişi kimliği → kutunun sol üst köşesi.
  final Map<String, Nokta> kutular;

  /// Her biri bir kırık çizgi (eş bağları, ebeveyn-çocuk bağları).
  final List<List<Nokta>> cizgiler;
  final double genislik, yukseklik;
  Yerlesim(this.kutular, this.cizgiler, this.genislik, this.yukseklik);
}

/// Bir kişinin bütün ataları, bütün torunları, kendisi ve torunlarının eşleri.
Set<String> kisiKumesi(Map<String, Kisi> k, String p) {
  final s = <String>{p};
  final yigin = [p];
  while (yigin.isNotEmpty) {
    final x = yigin.removeLast();
    for (final y in [k[x]?.anneId, k[x]?.babaId]) {
      if (y != null && k.containsKey(y) && s.add(y)) yigin.add(y);
    }
  }
  final cocuk = <String, List<String>>{};
  for (final c in k.values) {
    for (final e in [c.anneId, c.babaId]) {
      if (e != null) cocuk.putIfAbsent(e, () => []).add(c.id);
    }
  }
  final alt = <String>{p};
  yigin.add(p);
  while (yigin.isNotEmpty) {
    for (final c in cocuk[yigin.removeLast()] ?? const <String>[]) {
      if (alt.add(c)) yigin.add(c);
    }
  }
  s.addAll(alt);
  for (final x in alt) {
    for (final e in k[x]!.esIds) {
      if (k.containsKey(e)) s.add(e);
    }
  }
  return s;
}

Yerlesim yerlesimYap(Map<String, Kisi> k, Set<String> s, String? kok) {
  if (s.isEmpty) return Yerlesim({}, [], 2 * kenar + kutuG, baslikAlani + 2 * kenar);
  final ebeveyn = {
    for (final x in s) x: [k[x]!.babaId, k[x]!.anneId].whereType<String>().where(s.contains).toList()
  };
  final cocuk = {for (final x in s) x: <String>[]};
  for (final x in s) {
    for (final p in ebeveyn[x]!) {
      cocuk[p]!.add(x);
    }
  }
  int yil(String x) => k[x]!.dogum.yil ?? 9999;
  for (final l in cocuk.values) {
    l.sort((a, b) {
      final f = yil(a).compareTo(yil(b));
      return f != 0 ? f : k[a]!.ad.compareTo(k[b]!.ad);
    });
  }
  final es = {for (final x in s) x: k[x]!.esIds.where(s.contains).toList()};
  // Yan yana durması gerekenler: eşler + aynı çocuğun anne ve babası (evli görünmeseler de).
  final yan = {for (final x in s) x: [...es[x]!]};
  for (final x in s) {
    final p = ebeveyn[x]!;
    if (p.length == 2 && !yan[p[0]]!.contains(p[1])) {
      yan[p[0]]!.add(p[1]);
      yan[p[1]]!.add(p[0]);
    }
  }

  // 1) Kuşaklar: ebeveyn bir üst, çocuk bir alt, eş aynı satır.
  final sirali = s.toList()
    ..sort((a, b) {
      if ((a == kok) != (b == kok)) return a == kok ? -1 : 1;
      final f = k[a]!.guncelleme.compareTo(k[b]!.guncelleme);
      return f != 0 ? f : a.compareTo(b);
    });
  final kusak = <String, int>{};
  for (final bas in sirali) {
    if (kusak.containsKey(bas)) continue;
    kusak[bas] = 0;
    final q = Queue<String>()..add(bas);
    while (q.isNotEmpty) {
      final x = q.removeFirst();
      for (final (y, f) in [
        for (final e in es[x]!) (e, 0),
        for (final e in ebeveyn[x]!) (e, -1),
        for (final e in cocuk[x]!) (e, 1),
      ]) {
        if (!kusak.containsKey(y)) {
          kusak[y] = kusak[x]! + f;
          q.add(y);
        }
      }
    }
  }
  final enAz = kusak.values.reduce(m.min);
  kusak.updateAll((_, v) => v - enAz);

  // İlk sıra: aileyi derinlemesine dolaşma sırası.
  final sira = <String, int>{};
  for (final bas in sirali) {
    final yigin = [bas];
    while (yigin.isNotEmpty) {
      final y = yigin.removeLast();
      if (sira.containsKey(y)) continue;
      sira[y] = sira.length;
      final komsu = [...es[y]!, ...ebeveyn[y]!, ...cocuk[y]!];
      yigin.addAll(komsu.reversed);
    }
  }

  // 2) Birimler: aynı satırda yan yana duran kişiler.
  final ana = {for (final x in s) x: x};
  String bul(String x) {
    while (ana[x] != x) {
      ana[x] = ana[ana[x]!]!;
      x = ana[x]!;
    }
    return x;
  }

  for (final x in s) {
    for (final e in yan[x]!) {
      if (kusak[e] == kusak[x]) ana[bul(x)] = bul(e);
    }
  }
  final gruplar = <String, List<String>>{};
  for (final x in s) {
    gruplar.putIfAbsent(bul(x), () => []).add(x);
  }
  final birimler = <List<String>>[];
  for (final uyeler in gruplar.values) {
    final ic = uyeler.toSet();
    int derece(String x) => yan[x]!.where(ic.contains).length;
    final bas = uyeler.reduce((a, b) {
      final f = derece(a).compareTo(derece(b));
      return (f != 0 ? f : sira[a]!.compareTo(sira[b]!)) <= 0 ? a : b;
    });
    final zincir = <String>[], gor = <String>{};
    final yigin = [bas];
    while (yigin.isNotEmpty) {
      final y = yigin.removeLast();
      if (!gor.add(y)) continue;
      zincir.add(y);
      yigin.addAll(yan[y]!.where(ic.contains).toList()..sort((a, b) => sira[b]!.compareTo(sira[a]!)));
    }
    birimler.add(zincir);
  }
  final birimOf = <String, int>{};
  for (var i = 0; i < birimler.length; i++) {
    for (final x in birimler[i]) {
      birimOf[x] = i;
    }
  }
  final satirlar = <int, List<int>>{};
  for (var i = 0; i < birimler.length; i++) {
    satirlar.putIfAbsent(kusak[birimler[i].first]!, () => []).add(i);
  }
  int ilkSira(int i) => birimler[i].map((x) => sira[x]!).reduce(m.min);
  for (final l in satirlar.values) {
    l.sort((a, b) => ilkSira(a).compareTo(ilkSira(b)));
  }
  final gMax = satirlar.keys.reduce(m.max);

  double gen(int i) => birimler[i].length * kutuG + (birimler[i].length - 1) * esArasi;
  double ofset(String x) {
    final b = birimler[birimOf[x]!];
    return (b.indexOf(x) - (b.length - 1) / 2) * (kutuG + esArasi);
  }

  final merkez = <int, double>{};
  // Sırayı bozmadan istenen yerlere en yakın, üst üste binmeyen yerleşim (PAVA).
  void yerlestir(int g, Map<int, double> istenen) {
    final sat = satirlar[g];
    if (sat == null) return;
    final c = <double>[0];
    for (var j = 1; j < sat.length; j++) {
      c.add(c.last + (gen(sat[j - 1]) + gen(sat[j])) / 2 + birimArasi);
    }
    final bloklar = <List<double>>[]; // [değer, adet]
    for (var j = 0; j < sat.length; j++) {
      bloklar.add([istenen[sat[j]]! - c[j], 1]);
      while (bloklar.length > 1 && bloklar[bloklar.length - 2][0] > bloklar.last[0]) {
        final b2 = bloklar.removeLast(), b1 = bloklar.removeLast();
        bloklar.add([(b1[0] * b1[1] + b2[0] * b2[1]) / (b1[1] + b2[1]), b1[1] + b2[1]]);
      }
    }
    var j = 0;
    for (final b in bloklar) {
      for (var n = 0; n < b[1]; n++, j++) {
        merkez[sat[j]] = b[0] + c[j];
      }
    }
  }

  for (final g in satirlar.keys) {
    yerlestir(g, {for (final i in satirlar[g]!) i: 0});
  }
  double xOf(String x) => merkez[birimOf[x]!]! + ofset(x);

  void gecis(int g, bool asagi, bool sirala) {
    final sat = satirlar[g];
    if (sat == null) return;
    final ist = <int, double>{};
    for (final i in sat) {
      final v = <double>[];
      for (final x in birimler[i]) {
        final komsu = asagi ? ebeveyn[x]! : cocuk[x]!;
        if (komsu.isNotEmpty) v.add(komsu.map(xOf).reduce((a, b) => a + b) / komsu.length - ofset(x));
      }
      ist[i] = v.isEmpty ? merkez[i]! : v.reduce((a, b) => a + b) / v.length;
    }
    if (sirala) {
      final eski = {for (var j = 0; j < sat.length; j++) sat[j]: j};
      sat.sort((a, b) {
        final f = ist[a]!.compareTo(ist[b]!);
        return f != 0 ? f : eski[a]!.compareTo(eski[b]!);
      });
    }
    yerlestir(g, ist);
  }

  for (var tur = 0; tur < 8; tur++) {
    final sirala = tur < 5;
    for (var g = 1; g <= gMax; g++) {
      gecis(g, true, sirala);
    }
    for (var g = gMax - 1; g >= 0; g--) {
      gecis(g, false, sirala);
    }
  }
  for (var g = 1; g <= gMax; g++) {
    gecis(g, true, false);
  }

  // 3) Koordinatlar.
  final sol = s.map(xOf).reduce(m.min) - kutuG / 2;
  final kutu = {
    for (final x in s) x: Nokta(xOf(x) - kutuG / 2 - sol + kenar, baslikAlani + kenar + kusak[x]! * (kutuY + satirArasi))
  };
  final w = kutu.values.map((n) => n.x).reduce(m.max) + kutuG + kenar;
  final h = baslikAlani + kenar + (gMax + 1) * (kutuY + satirArasi) - satirArasi + kenar;

  // 4) Çizgiler.
  final cizgiler = <List<Nokta>>[];
  bool bitisik(String a, String b) =>
      birimOf[a] == birimOf[b] && (kutu[a]!.x - kutu[b]!.x).abs() < kutuG + esArasi + 1;
  for (final x in s) {
    for (final e in es[x]!) {
      if (x.compareTo(e) < 0 && kusak[x] == kusak[e] && bitisik(x, e)) {
        final a = m.min(kutu[x]!.x, kutu[e]!.x), b = m.max(kutu[x]!.x, kutu[e]!.x);
        final y = kutu[x]!.y + kutuY / 2;
        cizgiler.add([Nokta(a + kutuG, y), Nokta(b, y)]);
      }
    }
  }
  final aileler = <String, List<String>>{};
  for (final x in s) {
    if (ebeveyn[x]!.isNotEmpty) {
      aileler.putIfAbsent((ebeveyn[x]!.toList()..sort()).join('|'), () => []).add(x);
    }
  }
  final seritler = <int, List<_Aile>>{};
  for (final e in aileler.entries) {
    final ps = e.key.split('|');
    final g = ps.map((p) => kusak[p]!).reduce(m.max);
    final ust = kutu[ps.firstWhere((p) => kusak[p] == g)]!.y;
    final evli = ps.length == 2 && es[ps[0]]!.contains(ps[1]) && kusak[ps[0]] == kusak[ps[1]] && bitisik(ps[0], ps[1]);
    final inisler = evli
        ? [Nokta((kutu[ps[0]]!.x + kutu[ps[1]]!.x) / 2 + kutuG / 2, kutu[ps[0]]!.y + kutuY / 2)]
        : [for (final p in ps) Nokta(kutu[p]!.x + kutuG / 2, kutu[p]!.y + kutuY)];
    final xs = [for (final c in e.value) kutu[c]!.x + kutuG / 2, for (final n in inisler) n.x];
    seritler.putIfAbsent(g, () => []).add(_Aile(xs.reduce(m.min), xs.reduce(m.max), inisler, e.value, ust));
  }
  for (final liste in seritler.values) {
    liste.sort((a, b) => a.sol.compareTo(b.sol));
    final sonlar = <double>[];
    for (final a in liste) {
      final k = sonlar.indexWhere((son) => son < a.sol - 6);
      if (k >= 0) {
        sonlar[k] = a.sag;
        a.serit = k;
      } else {
        sonlar.add(a.sag);
        a.serit = sonlar.length - 1;
      }
    }
    final n = sonlar.length;
    for (final a in liste) {
      final yb = a.ust + kutuY + satirArasi * (a.serit + 1) / (n + 1);
      for (final i in a.inisler) {
        cizgiler.add([i, Nokta(i.x, yb)]);
      }
      cizgiler.add([Nokta(a.sol, yb), Nokta(a.sag, yb)]);
      for (final c in a.cocuklar) {
        final xc = kutu[c]!.x + kutuG / 2;
        cizgiler.add([Nokta(xc, yb), Nokta(xc, kutu[c]!.y)]);
      }
    }
  }
  return Yerlesim(kutu, cizgiler, w, h);
}

class _Aile {
  final double sol, sag, ust;
  final List<Nokta> inisler;
  final List<String> cocuklar;
  int serit = 0;
  _Aile(this.sol, this.sag, this.inisler, this.cocuklar, this.ust);
}
