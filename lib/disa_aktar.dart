// Soy ağacını PNG resmi ya da PDF belgesi olarak dışa aktarma:
// bir kişinin alt-üst soyu veya ağaçtaki herkes, tek sayfada.
import 'dart:io';
import 'dart:math' as m;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'depo.dart';
import 'dil.dart';
import 'model.dart';
import 'ortak.dart';
import 'yerel.dart';
import 'yardim.dart';
import 'yerlesim.dart';

const _arka = 0xFFFBF9F4, _cizgi = 0xFF787F7C, _kenarRenk = 0xFFCDD3CF, _odakRenk = 0xFFD6A836;
const _canli = 0xFFFFFFFF, _olu = 0xFFEEEEEA, _baslikRenk = 0xFF28322D, _altRenk = 0xFF6B736F;
const _adCanli = 0xFF191E1C, _adOlu = 0xFF5A5A5A, _tarihRenk = 0xFF5F6462, _yerRenk = 0xFF787D7A;
const _yaziAilesi = 'DejaVuCondensed';

int _serit(Kisi k) => k.cinsiyet == 'K'
    ? 0xFFDB618C
    : k.cinsiyet == 'E'
        ? 0xFF3460BA
        : 0xFF969696;

String _tarih(Tarih t) => [t.gun, t.ay, t.yil].whereType<int>().join('.');

/// Kutudaki üç satır: ad, tarihler, doğum yeri.
/// Yaşayanlarda yalnızca doğum tarihi; vefat edenlerde "doğum – vefat" aralığı (dini simge kullanılmaz).
List<String> kutuMetni(Kisi k) {
  final dg = _tarih(k.dogum);
  final vf = _tarih(k.vefatTarihi);
  final tarih = k.vefat ? '${dg.isEmpty ? '?' : dg} – ${vf.isEmpty ? '?' : vf}' : dg;
  final yer = [k.ilce.isNotEmpty ? k.ilce : k.koy, k.il].where((x) => x.isNotEmpty).join(', ');
  return [k.tamAd, tarih, yer];
}

// ---------------- PNG ----------------
void _yaz(Canvas c, String s, double x, double y, double boy, int renk, double en, {bool kalin = false}) {
  if (s.isEmpty) return;
  final tp = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontFamily: _yaziAilesi,
        fontSize: boy,
        fontWeight: kalin ? FontWeight.w700 : FontWeight.w400,
        color: Color(renk),
        height: 1.15,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: en);
  tp.paint(c, Offset(x, y));
  tp.dispose();
}

void _ciz(Canvas c, Yerlesim y, Map<String, Kisi> k, String baslik, String alt, String? odak) {
  c.drawRect(Rect.fromLTWH(0, 0, y.genislik, y.yukseklik), Paint()..color = const Color(_arka));
  _yaz(c, baslik, kenar, 24, 24, _baslikRenk, y.genislik - 2 * kenar, kalin: true);
  _yaz(c, alt, kenar, 58, 12.5, _altRenk, y.genislik - 2 * kenar);
  final cizgi = Paint()
    ..color = const Color(_cizgi)
    ..strokeWidth = 1.4
    ..style = PaintingStyle.stroke;
  for (final l in y.cizgiler) {
    final p = Path()..moveTo(l.first.x, l.first.y);
    for (final n in l.skip(1)) {
      p.lineTo(n.x, n.y);
    }
    c.drawPath(p, cizgi);
  }
  for (final e in y.kutular.entries) {
    final kisi = k[e.key]!, n = e.value;
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(n.x, n.y, kutuG, kutuY), const Radius.circular(6));
    c.drawRRect(r, Paint()..color = Color(kisi.vefat ? _olu : _canli));
    final od = e.key == odak;
    c.drawRRect(
        r,
        Paint()
          ..color = Color(od ? _odakRenk : _kenarRenk)
          ..style = PaintingStyle.stroke
          ..strokeWidth = od ? 3 : 1);
    c.drawRect(Rect.fromLTWH(n.x, n.y + 4, 4, kutuY - 8), Paint()..color = Color(_serit(kisi)));
    final s = kutuMetni(kisi);
    _yaz(c, s[0], n.x + 11, n.y + 7, 12, kisi.vefat ? _adOlu : _adCanli, kutuG - 18, kalin: true);
    _yaz(c, s[1], n.x + 11, n.y + 25, 10.5, _tarihRenk, kutuG - 18);
    _yaz(c, s[2], n.x + 11, n.y + 40, 10.5, _yerRenk, kutuG - 18);
  }
}

Future<Uint8List> pngUret(Yerlesim y, Map<String, Kisi> k, String baslik, String alt, String? odak) async {
  final alan = y.genislik * y.yukseklik;
  var o = m.min(2.0, m.min(m.min(9000 / y.genislik, 9000 / y.yukseklik), m.sqrt(20e6 / alan)));
  Object? sonHata;
  // Telefonun grafik belleği büyük resmi kaldıramazsa daha küçük ölçekle yeniden dene.
  for (var deneme = 0; deneme < 4; deneme++, o *= 0.7) {
    try {
      final kayit = ui.PictureRecorder();
      final c = Canvas(kayit);
      c.scale(o);
      _ciz(c, y, k, baslik, alt, odak);
      final resim = kayit.endRecording();
      final img = await resim.toImage((y.genislik * o).ceil(), (y.yukseklik * o).ceil());
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      resim.dispose();
      if (bd != null) return bd.buffer.asUint8List();
    } catch (e) {
      sonHata = e;
    }
  }
  throw Exception('png: $sonHata');
}

// ---------------- PDF (vektör: yakınlaştırınca bozulmaz) ----------------
Future<Uint8List> pdfUret(Yerlesim y, Map<String, Kisi> k, String baslik, String alt, String? odak) async {
  final normal = pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSansCondensed.ttf'));
  final kalin = pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSansCondensed-Bold.ttf'));
  // 1 birim = 0,75 pt; PDF sayfası 14400 pt'yi geçmesin.
  final o = m.min(0.75, m.min(14000 / y.genislik, 14000 / y.yukseklik));
  final w = y.genislik * o, h = y.yukseklik * o;
  PdfColor r(int v) => PdfColor.fromInt(v);
  pw.Widget yazi(String s, double x, double yy, double boy, int renk, double en, {bool kalinMi = false}) => pw.Positioned(
        left: x * o,
        top: yy * o,
        child: pw.SizedBox(
          width: en * o,
          child: pw.Text(s, maxLines: 1, style: pw.TextStyle(font: kalinMi ? kalin : normal, fontSize: boy * o, color: r(renk))),
        ),
      );
  final ogeler = <pw.Widget>[
    pw.CustomPaint(
      size: PdfPoint(w, h),
      painter: (PdfGraphics g, PdfPoint boyut) {
        g.setFillColor(r(_arka));
        g.drawRect(0, 0, w, h);
        g.fillPath();
        g.setStrokeColor(r(_cizgi));
        g.setLineWidth(1.4 * o);
        for (final l in y.cizgiler) {
          g.moveTo(l.first.x * o, h - l.first.y * o);
          for (final n in l.skip(1)) {
            g.lineTo(n.x * o, h - n.y * o);
          }
          g.strokePath();
        }
      },
    ),
    yazi(baslik, kenar, 24, 24, _baslikRenk, y.genislik - 2 * kenar, kalinMi: true),
    yazi(alt, kenar, 58, 12.5, _altRenk, y.genislik - 2 * kenar),
  ];
  for (final e in y.kutular.entries) {
    final kisi = k[e.key]!, n = e.value, od = e.key == odak;
    final s = kutuMetni(kisi);
    ogeler.addAll([
      pw.Positioned(
        left: n.x * o,
        top: n.y * o,
        child: pw.Container(
          width: kutuG * o,
          height: kutuY * o,
          decoration: pw.BoxDecoration(
            color: r(kisi.vefat ? _olu : _canli),
            borderRadius: pw.BorderRadius.circular(6 * o),
            border: pw.Border.all(color: r(od ? _odakRenk : _kenarRenk), width: (od ? 3 : 1) * o),
          ),
        ),
      ),
      pw.Positioned(
        left: n.x * o,
        top: (n.y + 4) * o,
        child: pw.Container(width: 4 * o, height: (kutuY - 8) * o, color: r(_serit(kisi))),
      ),
      if (s[0].isNotEmpty) yazi(s[0], n.x + 11, n.y + 7, 12, kisi.vefat ? _adOlu : _adCanli, kutuG - 18, kalinMi: true),
      if (s[1].isNotEmpty) yazi(s[1], n.x + 11, n.y + 25, 10.5, _tarihRenk, kutuG - 18),
      if (s[2].isNotEmpty) yazi(s[2], n.x + 11, n.y + 40, 10.5, _yerRenk, kutuG - 18),
    ]);
  }
  final belge = pw.Document(title: baslik, creator: 'seher');
  belge.addPage(pw.Page(
    pageFormat: PdfPageFormat(w, h, marginAll: 0),
    build: (_) => pw.Stack(children: ogeler),
  ));
  return belge.save();
}

// ---------------- dosya adı ----------------
String sadeAd(String s) {
  const harf = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', 'â': 'a', 'î': 'i', 'û': 'u'};
  final b = StringBuffer();
  for (final ch in trKucuk(s).split('')) {
    final d = harf[ch] ?? ch;
    b.write(RegExp(r'[a-z0-9]').hasMatch(d) ? d : '-');
  }
  final sonuc = b.toString().replaceAll(RegExp(r'-+'), '-').replaceAll(RegExp(r'^-|-$'), '');
  return sonuc.isEmpty ? 'kisi' : sonuc;
}

// ---------------- arayüz ----------------
Future<void> disaAktarAc(BuildContext context, {String? kisiId}) async {
  if (depo.agac.kisiler.isEmpty) return;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _DisaAktarSayfasi(kisiId: kisiId),
  );
}

class _DisaAktarSayfasi extends StatefulWidget {
  final String? kisiId;
  const _DisaAktarSayfasi({this.kisiId});
  @override
  State<_DisaAktarSayfasi> createState() => _DisaAktarSayfasiState();
}

/// Hazırlanan çıktı: telefonda geçici klasördeki dosya, tarayıcıda yalnızca baytlar.
class _Hazir {
  final String ad, tur;
  final Uint8List bayt;
  final String? yol;
  _Hazir(this.ad, this.tur, this.bayt, this.yol);
}

class _DisaAktarSayfasiState extends State<_DisaAktarSayfasi> {
  late bool herkes = depo.kisi(widget.kisiId) == null;
  bool pdf = true;
  bool calisiyor = false;
  _Hazir? dosya;

  Future<void> _olustur() async {
    setState(() {
      calisiyor = true;
      dosya = null;
    });
    try {
      final k = depo.agac.kisiler;
      final kisi = depo.kisi(widget.kisiId);
      final tum = herkes || kisi == null;
      final s = tum ? k.keys.toSet() : kisiKumesi(k, kisi!.id);
      final y = yerlesimYap(k, s, tum ? (depo.kokId ?? kisi?.id) : kisi!.id);
      final baslik = tum ? t('ia_baslik_herkes', {'n': s.length}) : t('ia_baslik_kisi', {'ad': kisi!.tamAd});
      final b = DateTime.now();
      final alt = t('ia_alt', {'tarih': tarihMetni(gun: b.day, ay: b.month, yil: b.year)});
      final odak = tum ? null : kisi!.id;
      // Bekleme göstergesi bir kare çizilsin diye.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final bayt = pdf ? await pdfUret(y, k, baslik, alt, odak) : await pngUret(y, k, baslik, alt, odak);
      final ad = 'soyagaci-${tum ? 'herkes' : sadeAd(kisi!.tamAd)}.${pdf ? 'pdf' : 'png'}';
      final tur = pdf ? 'application/pdf' : 'image/png';
      String? yol;
      if (!kIsWeb) {
        final gecici = await getTemporaryDirectory();
        final klasor = Directory('${gecici.path}/paylas');
        if (await klasor.exists()) await klasor.delete(recursive: true);
        await klasor.create(recursive: true);
        final f = File('${klasor.path}/$ad');
        await f.writeAsBytes(bayt, flush: true);
        yol = f.path;
      }
      if (mounted) setState(() => dosya = _Hazir(ad, tur, bayt, yol));
    } catch (e) {
      debugPrint('dışa aktarma: $e');
      bildir(t('ia_hata'));
    } finally {
      if (mounted) setState(() => calisiyor = false);
    }
  }

  Future<void> _calistir(Future<void> Function() islem) async {
    try {
      await islem();
    } on YerelHata catch (e) {
      bildir(e.mesaj);
    }
  }

  Widget _secenek(bool deger, String baslik, String aciklama) {
    final secili = herkes == deger;
    final r = Renkler.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(secili ? Icons.radio_button_checked : Icons.radio_button_unchecked,
          color: secili ? Theme.of(context).colorScheme.primary : r.soluk),
      title: Text(baslik, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(aciklama),
      onTap: calisiyor
          ? null
          : () => setState(() {
                herkes = deger;
                dosya = null;
              }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = Renkler.of(context);
    final kisi = depo.kisi(widget.kisiId);
    final n = depo.agac.kisiler.length;
    final ad = dosya?.ad;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('disa_aktar'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (kisi != null) _secenek(false, t('ia_kisi', {'ad': kisi.tamAd}), t('ia_kisi_a')),
          _secenek(true, t('ia_herkes'), t('ia_herkes_a', {'n': n})),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              segments: [
                const ButtonSegment(value: true, label: Text('PDF'), icon: Icon(Icons.picture_as_pdf_outlined)),
                ButtonSegment(value: false, label: Text(t('ia_resim')), icon: const Icon(Icons.image_outlined)),
              ],
              selected: {pdf},
              onSelectionChanged: calisiyor
                  ? null
                  : (v) => setState(() {
                        pdf = v.first;
                        dosya = null;
                      }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 14),
            child: Text(t('ia_pdf_a'), style: TextStyle(color: r.soluk, fontSize: 13.5)),
          ),
          if (dosya == null)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
                onPressed: calisiyor ? null : _olustur,
                icon: calisiyor
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4))
                    : const Icon(Icons.account_tree_outlined),
                label: Text(t(calisiyor ? 'ia_hazirlaniyor' : 'ia_olustur')),
              ),
            )
          else ...[
            Row(children: [
              const Icon(Icons.check_circle, color: yesil),
              const SizedBox(width: 8),
              Expanded(
                child: Text(t('ia_hazir', {'ad': ad ?? ''}),
                    style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
              ),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () => _calistir(() async {
                    final d = dosya!;
                    if (await Yerel.dosyaKaydet(d.yol, d.ad, d.tur, d.bayt)) bildir(t('kaydedildi'));
                  }),
                  icon: const Icon(Icons.save_alt),
                  label: Text(t('kaydet')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () => _calistir(() {
                    final d = dosya!;
                    return Yerel.dosyaPaylas(d.yol, d.ad, d.tur, d.bayt);
                  }),
                  icon: const Icon(Icons.share_outlined),
                  label: Text(t('paylas')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () => _calistir(() async {
                    final d = dosya!;
                    if (!await Yerel.dosyaGoster(d.yol, d.tur, d.bayt)) bildir(t('ia_acilamadi'));
                  }),
                  icon: const Icon(Icons.open_in_new),
                  label: Text(t('ac')),
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}
