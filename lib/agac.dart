// Soy ağacı görünümü: atalar yukarıda, torunlar aşağıda; parmakla yakınlaştırılır.
import 'dart:math';

import 'package:flutter/material.dart';

import 'depo.dart';
import 'dil.dart';
import 'model.dart';
import 'ortak.dart';

String tx(String k) => t(k);
String tr_ekle(String x) => t('ekle_x', {'x': x});

const double _U = 128, _KG = 112, _KY = 166, _SY = 210, _PAY = 28;

class _Dugum {
  final Kisi? k;
  final String? hayalet; // anne | baba | es | cocuk
  final Kisi? icin;
  final String etiket;
  final double x;
  final int satir;
  final bool ben;
  _Dugum.kisi(Kisi this.k, this.etiket, this.x, this.satir, {this.ben = false})
      : hayalet = null,
        icin = null;
  _Dugum.bos(String this.hayalet, Kisi this.icin, this.etiket, this.x, this.satir)
      : k = null,
        ben = false;
}

class _Ata {
  final Kisi? k;
  final String rel;
  final Kisi? icin;
  final bool hayalet;
  final int derinlik;
  final String? taraf;
  final List<_Ata> ust;
  final double w;
  _Ata(this.k, this.rel, this.icin, this.hayalet, this.derinlik, this.taraf, this.ust, this.w);
}

class _Nesil {
  final Kisi k;
  final List<Kisi> esler;
  final int ust;
  final List<_Nesil> cocuklar;
  final double cocukW, w;
  final int derinlik;
  final bool ben;
  _Nesil(this.k, this.esler, this.ust, this.cocuklar, this.cocukW, this.w, this.derinlik, this.ben);
}

String _ataEtiketi(String rel, int d, String? taraf) {
  if (d == 1) return t(rel == 'baba' ? 'k_baba' : 'k_anne');
  if (d == 2) return t(rel == 'baba' ? 'k_dede' : (taraf == 'f' ? 'k_babaanne' : 'k_anneanne'));
  if (d == 3) return t(rel == 'baba' ? 'k_bdede' : 'k_bnine');
  return t('k_ata');
}

String _cocukEtiketi(Kisi k, int d) {
  if (d == 1) return t(k.cinsiyet == 'K' ? 'k_kizi' : k.cinsiyet == 'E' ? 'k_oglu' : 'k_cocugu');
  if (d == 2) return t('k_torun');
  return t('k_torunc');
}

_Ata _ata(Kisi k, String rel, int derinlik, Set<String> yol, String? taraf) {
  final ny = {...yol, k.id};
  final ust = <_Ata>[];
  void ekle(String? id, String r) {
    final sd = derinlik == 0 ? (r == 'baba' ? 'f' : 'm') : taraf;
    final q = depo.kisi(id);
    if (q != null && !ny.contains(q.id)) {
      if (derinlik < 14) ust.add(_ata(q, r, derinlik + 1, ny, sd));
    } else if (q == null && derinlik + 1 <= 2) {
      ust.add(_Ata(null, r, k, true, derinlik + 1, sd, const [], 1));
    }
  }

  ekle(k.babaId, 'baba');
  ekle(k.anneId, 'anne');
  final w = max(1.0, ust.fold<double>(0, (s, e) => s + e.w));
  return _Ata(k, rel, null, false, derinlik, taraf, ust, w);
}

double _ataYerlestir(_Ata t, double x0, int satir, List<_Dugum> out) {
  double c;
  if (t.ust.isNotEmpty) {
    var x = x0;
    final cs = <double>[];
    for (final u in t.ust) {
      cs.add(_ataYerlestir(u, x, satir - 1, out));
      x += u.w;
    }
    c = cs.reduce((a, b) => a + b) / cs.length;
  } else {
    c = x0 + t.w / 2;
  }
  if (t.derinlik > 0) {
    final et = _ataEtiketi(t.rel, t.derinlik, t.taraf);
    if (t.hayalet) {
      out.add(_Dugum.bos(t.rel, t.icin!, tr_ekle(et), c - 0.5, satir));
    } else {
      out.add(_Dugum.kisi(t.k!, et, c - 0.5, satir));
    }
  }
  return c;
}

_Nesil _nesil(Kisi k, int derinlik, Set<String> yol, bool ben, String benId) {
  final ny = {...yol, k.id};
  final esler = depo.esleri(k).where((s) => !ny.contains(s.id) && s.id != benId).toList();
  for (final s in esler) {
    ny.add(s.id);
  }
  final ust = 1 + esler.length + (ben && esler.isEmpty ? 1 : 0);
  final cocuklar = derinlik < 14
      ? depo.cocuklari(k.id).where((c) => !ny.contains(c.id)).map((c) => _nesil(c, derinlik + 1, ny, false, benId)).toList()
      : <_Nesil>[];
  final cw = cocuklar.fold<double>(0, (s, e) => s + e.w) + (ben ? 1 : 0);
  return _Nesil(k, esler, ust, cocuklar, cw, max(ust.toDouble(), cw), derinlik, ben);
}

void _nesilYerlestir(_Nesil t, double x0, int satir, List<_Dugum> out) {
  final gx = x0 + (t.w - t.ust) / 2;
  out.add(_Dugum.kisi(t.k, t.ben ? '' : _cocukEtiketi(t.k, t.derinlik), gx, satir, ben: t.ben));
  for (var i = 0; i < t.esler.length; i++) {
    final et = tx(t.ben
        ? 'k_esi'
        : t.derinlik == 1
            ? (t.k.cinsiyet == 'E' ? 'k_gelin' : t.k.cinsiyet == 'K' ? 'k_damat' : 'k_esi')
            : 'k_esi');
    out.add(_Dugum.kisi(t.esler[i], et, gx + 1 + i, satir));
  }
  if (t.ben && t.esler.isEmpty) out.add(_Dugum.bos('es', t.k, tr_ekle(tx('n_es')), gx + 1, satir));
  var x = x0 + (t.w - t.cocukW) / 2;
  for (final c in t.cocuklar) {
    _nesilYerlestir(c, x, satir + 1, out);
    x += c.w;
  }
  if (t.ben) out.add(_Dugum.bos('cocuk', t.k, tr_ekle(tx('n_cocuk')), x, satir + 1));
}

List<_Dugum> _duzen(Kisi ben) {
  final out = <_Dugum>[];
  final a = _ata(ben, '', 0, <String>{}, null);
  var x = 0.0;
  final cs = <double>[];
  for (final u in a.ust) {
    cs.add(_ataYerlestir(u, x, -1, out));
    x += u.w;
  }
  final merkez = cs.isEmpty ? 0.5 : cs.reduce((p, q) => p + q) / cs.length;
  final d = _nesil(ben, 0, <String>{}, true, ben.id);
  int yil(Kisi k) => k.dogum.yil ?? 9999;
  final kardesler = depo.kardesleri(ben);
  final sira = <Object>[...kardesler, d];
  final idx = {for (var i = 0; i < sira.length; i++) sira[i]: i};
  sira.sort((p, q) {
    final yp = p is _Nesil ? yil(ben) : yil(p as Kisi);
    final yq = q is _Nesil ? yil(ben) : yil(q as Kisi);
    return yp != yq ? yp - yq : idx[p]! - idx[q]!;
  });
  final genislik = sira.fold<double>(0, (s, o) => s + (o is _Nesil ? o.w : 1));
  x = merkez - genislik / 2;
  for (final o in sira) {
    if (o is _Nesil) {
      _nesilYerlestir(o, x, 0, out);
      x += o.w;
    } else {
      final s = o as Kisi;
      final buyuk = s.dogum.yil != null && ben.dogum.yil != null && s.dogum.yil! < ben.dogum.yil!;
      final et = t(buyuk ? (s.cinsiyet == 'E' ? 'k_abi' : s.cinsiyet == 'K' ? 'k_abla' : 'k_kardes') : 'k_kardes');
      out.add(_Dugum.kisi(s, et, x, 0));
      x += 1;
    }
  }
  return out;
}

class _Yerlesim {
  final List<_Dugum> dugumler;
  final double minX;
  final int minSatir;
  final double genislik, yukseklik;
  final Map<String, _Dugum> gosterilen = {};
  _Yerlesim(this.dugumler, this.minX, this.minSatir, this.genislik, this.yukseklik) {
    for (final n in dugumler) {
      if (n.k != null) gosterilen.putIfAbsent(n.k!.id, () => n);
    }
  }
  double sol(_Dugum n) => _PAY + (n.x - minX) * _U + (_U - _KG) / 2;
  double ust(_Dugum n) => _PAY + (n.satir - minSatir) * _SY;

  static _Yerlesim kur(Kisi ben) {
    final d = _duzen(ben);
    final minX = d.map((n) => n.x).reduce(min);
    final maxX = d.map((n) => n.x + 1).reduce(max);
    final minS = d.map((n) => n.satir).reduce(min);
    final maxS = d.map((n) => n.satir).reduce(max);
    return _Yerlesim(d, minX, minS, _PAY * 2 + (maxX - minX) * _U, _PAY * 2 + (maxS - minS) * _SY + _KY);
  }
}

class _Cizgiler extends CustomPainter {
  final _Yerlesim y;
  final Color renk;
  _Cizgiler(this.y, this.renk);

  @override
  void paint(Canvas canvas, Size size) {
    final yol = Path();
    final ciftler = <String>{};
    void evlilik(_Dugum? a, _Dugum? b) {
      if (a == null || b == null || a.satir != b.satir) return;
      final l = y.sol(a) < y.sol(b) ? a : b;
      final r = identical(l, a) ? b : a;
      final key = '${l.k!.id}${r.k!.id}';
      if (!ciftler.add(key)) return;
      final yy = y.ust(l) + _KY / 2;
      yol.moveTo(y.sol(l) + _KG, yy);
      yol.lineTo(y.sol(r), yy);
    }

    for (final n in y.dugumler) {
      final k = n.k;
      if (k == null || !identical(y.gosterilen[k.id], n)) continue;
      for (final s in k.esIds) {
        evlilik(n, y.gosterilen[s]);
      }
      final ps = [y.gosterilen[k.babaId], y.gosterilen[k.anneId]]
          .whereType<_Dugum>()
          .where((p) => p.satir == n.satir - 1)
          .toList();
      if (ps.isEmpty) continue;
      if (ps.length == 2) evlilik(ps[0], ps[1]);
      final iki = ps.length == 2;
      final sx = iki ? (y.sol(ps[0]) + y.sol(ps[1])) / 2 + _KG / 2 : y.sol(ps[0]) + _KG / 2;
      final sy = iki ? y.ust(ps[0]) + _KY / 2 : y.ust(ps[0]) + _KY;
      final by = y.ust(n) - (_SY - _KY) / 2;
      final cx = y.sol(n) + _KG / 2;
      yol.moveTo(sx, sy);
      yol.lineTo(sx, by);
      yol.lineTo(cx, by);
      yol.lineTo(cx, y.ust(n));
    }
    canvas.drawPath(
        yol,
        Paint()
          ..color = renk
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_Cizgiler oldDelegate) => oldDelegate.y != y || oldDelegate.renk != renk;
}

class AgacGorunumu extends StatefulWidget {
  const AgacGorunumu({super.key});
  @override
  State<AgacGorunumu> createState() => _AgacGorunumuState();
}

class _AgacGorunumuState extends State<AgacGorunumu> {
  final _tc = TransformationController();
  String? _ortalanan;
  Size _alan = Size.zero;
  _Yerlesim? _y;

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  Matrix4 _matris(double s, double tx, double ty) => Matrix4.identity()
    ..setEntry(0, 0, s)
    ..setEntry(1, 1, s)
    ..setEntry(2, 2, 1)
    ..setEntry(0, 3, tx)
    ..setEntry(1, 3, ty);

  void _ortala() {
    final y = _y;
    if (y == null || _alan.width == 0) return;
    _Dugum? ben;
    for (final n in y.dugumler) {
      if (n.ben) ben = n;
    }
    if (ben == null) return;
    final s = ((_alan.width - 8) / y.genislik).clamp(0.55, 1.0).toDouble();
    final fx = y.sol(ben) + _KG / 2, fy = y.ust(ben) + _KY / 2;
    _tc.value = _matris(s, _alan.width / 2 - fx * s, _alan.height * 0.45 - fy * s);
  }

  void _yakinlas(double carpan) {
    final m = _tc.value;
    final s = m.getMaxScaleOnAxis();
    final ns = (s * carpan).clamp(0.2, 2.0).toDouble();
    final cx = _alan.width / 2, cy = _alan.height / 2;
    final px = (cx - m.entry(0, 3)) / s, py = (cy - m.entry(1, 3)) / s;
    _tc.value = _matris(ns, cx - px * ns, cy - py * ns);
  }

  void _sigdir() {
    final y = _y;
    if (y == null) return;
    final s = min(min((_alan.width - 8) / y.genislik, (_alan.height - 90) / y.yukseklik), 1.0).clamp(0.2, 1.0).toDouble();
    _tc.value = _matris(s, (_alan.width - y.genislik * s) / 2, 12);
  }

  @override
  Widget build(BuildContext context) {
    final r = Renkler.of(context);
    return ListenableBuilder(
      listenable: depo,
      builder: (context, _) {
        final ben = depo.odak;
        if (ben == null) return const BosAgac();
        final y = _Yerlesim.kur(ben);
        _y = y;
        return LayoutBuilder(builder: (context, kisit) {
          _alan = kisit.biggest;
          if (_ortalanan != ben.id) {
            _ortalanan = ben.id;
            WidgetsBinding.instance.addPostFrameCallback((_) => _ortala());
          }
          return Stack(children: [
            Positioned.fill(
              child: InteractiveViewer(
                transformationController: _tc,
                constrained: false,
                boundaryMargin: const EdgeInsets.all(600),
                minScale: 0.2,
                maxScale: 2.0,
                child: SizedBox(
                  width: y.genislik,
                  height: y.yukseklik,
                  child: Stack(children: [
                    Positioned.fill(child: CustomPaint(painter: _Cizgiler(y, r.cizgi2))),
                    for (final n in y.dugumler)
                      Positioned(left: y.sol(n), top: y.ust(n), child: _Kart(n)),
                  ]),
                ),
              ),
            ),
            Positioned(
              left: 12,
              bottom: 16,
              child: Material(
                color: r.zemin,
                elevation: 3,
                borderRadius: BorderRadius.circular(14),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(tooltip: t('uzaklas'), onPressed: () => _yakinlas(1 / 1.25), icon: const Icon(Icons.remove)),
                  IconButton(tooltip: t('sigdir'), onPressed: _sigdir, icon: const Icon(Icons.fit_screen_outlined)),
                  IconButton(tooltip: t('yakinlas'), onPressed: () => _yakinlas(1.25), icon: const Icon(Icons.add)),
                ]),
              ),
            ),
          ]);
        });
      },
    );
  }
}

class _Kart extends StatelessWidget {
  final _Dugum n;
  const _Kart(this.n);

  @override
  Widget build(BuildContext context) {
    final r = Renkler.of(context);
    if (n.k == null) {
      return SizedBox(
        width: _KG,
        height: _KY,
        child: CustomPaint(
          painter: KesikCerceve(r.cizgi2),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => formAc(context, iliski: n.hayalet, icin: n.icin),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.add, color: r.vurgu, size: 28),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(n.etiket,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: r.soluk, fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ]),
          ),
        ),
      );
    }
    final k = n.k!;
    final olu = k.vefat;
    final meta = n.ben
        ? k.hayat
        : [n.etiket, olu ? k.hayat : (k.dogum.yil?.toString() ?? '')].where((x) => x.isNotEmpty).join(' · ');
    final yazi = olu ? r.rahmetliYazi : r.yazi;
    final soluk = olu ? r.rahmetliYazi : r.soluk;
    return SizedBox(
      width: _KG,
      height: _KY,
      child: Material(
        color: olu ? r.rahmetliZemin : (n.ben ? r.zemin : r.kart),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
              color: n.ben ? r.vurgu : (olu ? r.rahmetliCizgi : r.cizgi), width: n.ben ? 2 : 1),
        ),
        elevation: n.ben ? 4 : 0,
        shadowColor: r.vurgu.withValues(alpha: 0.4),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => n.ben ? kisiAc(context, k.id) : depo.odakla(k.id),
          onLongPress: () => kisiAc(context, k.id),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(5, 8, 5, 8),
            child: Column(children: [
              Avatar(k, boyut: 46),
              const SizedBox(height: 4),
              Text(k.ad.isEmpty ? t('isimsiz') : k.ad,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800, color: n.ben ? r.vurgu : yazi, height: 1.2)),
              Text(k.soyadlar,
                  maxLines: k.kizlikNotu.isEmpty ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: soluk, height: 1.25)),
              if (k.kizlikNotu.isNotEmpty)
                Text('(${k.kizlikNotu})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: soluk, height: 1.25)),
              const Spacer(),
              Text(meta,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: soluk, height: 1.2)),
            ]),
          ),
        ),
      ),
    );
  }
}

class BosAgac extends StatelessWidget {
  const BosAgac({super.key});
  @override
  Widget build(BuildContext context) {
    final r = Renkler.of(context);
    return ListView(padding: const EdgeInsets.fromLTRB(24, 24, 24, 120), children: [
      SizedBox(height: 220, child: CustomPaint(painter: _AgacResmi())),
      const SizedBox(height: 12),
      Text(t('bos_baslik'),
          textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.1)),
      const SizedBox(height: 10),
      Text(
        t('bos_metin'),
        textAlign: TextAlign.center,
        style: TextStyle(color: r.soluk, fontSize: 16),
      ),
      const SizedBox(height: 20),
      Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: r.vurgu, minimumSize: const Size(0, 48)),
          onPressed: () => formAc(context),
          child: Text(t('kendimi_ekle')),
        ),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => dosyaAcAkisi(context),
          child: Text(t('sec_ac')),
        ),
      ]),
    ]);
  }
}

class _AgacResmi extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = min(size.width / 380, size.height / 250);
    canvas.translate((size.width - 380 * s) / 2, 0);
    canvas.scale(s);
    final p = Paint();
    p.color = const Color(0x22000000);
    canvas.drawOval(Rect.fromCenter(center: const Offset(190, 236), width: 300, height: 20), p);
    final govde = Paint()
      ..color = const Color(0xFF6B4A33)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 12;
    canvas.drawPath(Path()..moveTo(182, 236)..quadraticBezierTo(186, 180, 176, 140), govde);
    canvas.drawPath(Path()..moveTo(198, 236)..quadraticBezierTo(196, 180, 208, 140), govde);
    p.color = const Color(0xFF1F4D3A);
    canvas.drawCircle(const Offset(190, 96), 78, p);
    p.color = const Color(0xFF2F6B51);
    canvas.drawCircle(const Offset(110, 122), 54, p);
    canvas.drawCircle(const Offset(272, 122), 54, p);
    p.color = const Color(0xFF3C7D60);
    canvas.drawCircle(const Offset(150, 60), 40, p);
    canvas.drawCircle(const Offset(232, 62), 40, p);
    final beyaz = Paint()..color = const Color(0xFFE7EFE9);
    final kenar = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    for (final c in const [
      [118.0, 104.0, 17.0], [262.0, 104.0, 17.0], [80.0, 140.0, 14.0], [300.0, 140.0, 14.0], [190.0, 118.0, 17.0]
    ]) {
      canvas.drawCircle(Offset(c[0], c[1]), c[2], beyaz);
      canvas.drawCircle(Offset(c[0], c[1]), c[2], kenar);
    }
    canvas.drawCircle(const Offset(190, 46), 19, Paint()..color = nar);
    canvas.drawCircle(const Offset(190, 46), 19, kenar);
    final arti = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(184, 46), const Offset(196, 46), arti);
    canvas.drawLine(const Offset(190, 40), const Offset(190, 52), arti);
  }

  @override
  bool shouldRepaint(_AgacResmi oldDelegate) => false;
}
