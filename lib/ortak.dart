// Ortak görünüm parçaları: renkler, avatar, mesajlar, kişi sayfası.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'depo.dart';
import 'dil.dart';
import 'disa_aktar.dart';
import 'form.dart';
import 'model.dart';
import 'yerel.dart';

const yesil = Color(0xFF1F4D3A);
const nar = Color(0xFFC2352B);

final mesajci = GlobalKey<ScaffoldMessengerState>();
final sekme = ValueNotifier<int>(0);

class Renkler {
  final bool koyu;
  const Renkler(this.koyu);
  static Renkler of(BuildContext c) => Renkler(Theme.of(c).brightness == Brightness.dark);

  Color get zemin => koyu ? const Color(0xFF0E1813) : Colors.white;
  Color get yazi => koyu ? const Color(0xFFE6EEE9) : const Color(0xFF13201A);
  Color get soluk => koyu ? const Color(0xFF9FB3A7) : const Color(0xFF56675D);
  Color get cizgi => koyu ? const Color(0xFF26372E) : const Color(0xFFD7E2DB);
  Color get cizgi2 => koyu ? const Color(0xFF4B6656) : const Color(0xFF9FB7A8);
  Color get kart => koyu ? const Color(0xFF16231C) : const Color(0xFFF2F6F3);
  Color get avatar => koyu ? const Color(0xFF244234) : const Color(0xFFDBE8DF);
  Color get avatarYazi => koyu ? const Color(0xFFCFE3D6) : yesil;
  Color get vurgu => koyu ? const Color(0xFFFF6F61) : nar;
  Color get rahmetliZemin => koyu ? const Color(0xFF121815) : const Color(0xFFF4F5F4);
  Color get rahmetliCizgi => koyu ? const Color(0xFF222C26) : const Color(0xFFE0E4E1);
  Color get rahmetliYazi => koyu ? const Color(0xFF7E8E85) : const Color(0xFF7A847F);
  Color get rahmetliAvatar => koyu ? const Color(0xFF1D2521) : const Color(0xFFE6E9E7);
  Color get serit => koyu ? const Color(0xFFC3CCC7) : const Color(0xFF2F3532);
  Color get bant => koyu ? const Color(0xFF143528) : yesil;
}

void bildir(String mesaj, {String? eylem, VoidCallback? islem}) {
  final m = mesajci.currentState;
  if (m == null) return;
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(mesaj),
    behavior: SnackBarBehavior.floating,
    duration: Duration(seconds: eylem != null ? 7 : 4),
    action: eylem != null && islem != null ? SnackBarAction(label: eylem, onPressed: islem) : null,
  ));
}

final _fotoOnbellek = <String, Uint8List>{};

Uint8List? fotoBaytlari(String foto) {
  if (foto.isEmpty) return null;
  final hazir = _fotoOnbellek[foto];
  if (hazir != null) return hazir;
  try {
    final b = base64Decode(foto.substring(foto.indexOf(',') + 1));
    if (_fotoOnbellek.length > 400) _fotoOnbellek.clear();
    _fotoOnbellek[foto] = b;
    return b;
  } catch (_) {
    return null;
  }
}

const _griMatris = <double>[
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 0.8, 0,
];

class Avatar extends StatelessWidget {
  final Kisi kisi;
  final double boyut;
  const Avatar(this.kisi, {super.key, this.boyut = 48});

  @override
  Widget build(BuildContext context) {
    final r = Renkler.of(context);
    final b = fotoBaytlari(kisi.foto);
    Widget ic;
    if (b != null) {
      ic = Image.memory(b, fit: BoxFit.cover, width: boyut, height: boyut, gaplessPlayback: true);
      if (kisi.vefat) ic = ColorFiltered(colorFilter: const ColorFilter.matrix(_griMatris), child: ic);
    } else {
      ic = Container(
        color: kisi.vefat ? r.rahmetliAvatar : r.avatar,
        alignment: Alignment.center,
        child: Text(kisi.basHarf,
            style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: boyut * 0.34,
                color: kisi.vefat ? r.rahmetliYazi : r.avatarYazi)),
      );
    }
    return SizedBox(
      width: boyut,
      height: boyut,
      child: ClipOval(
        child: Stack(fit: StackFit.expand, children: [
          ic,
          if (kisi.vefat) CustomPaint(painter: SeritCizici(r.serit)),
        ]),
      ),
    );
  }
}

/// Vefat edenlerin fotoğrafının köşesinden geçen ince yas şeridi.
class SeritCizici extends CustomPainter {
  final Color renk;
  SeritCizici(this.renk);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    canvas.save();
    canvas.translate(w * 0.76, w * 0.235);
    canvas.rotate(pi / 4);
    canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: w * 1.04, height: w * 0.09),
        Paint()..color = renk);
    canvas.restore();
  }

  @override
  bool shouldRepaint(SeritCizici oldDelegate) => oldDelegate.renk != renk;
}

/// Kesikli çerçeve (boş "ekle" kutuları için).
class KesikCerceve extends CustomPainter {
  final Color renk;
  final double yaricap;
  KesikCerceve(this.renk, {this.yaricap = 16});
  @override
  void paint(Canvas canvas, Size size) {
    final yol = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromLTWH(0.75, 0.75, size.width - 1.5, size.height - 1.5), Radius.circular(yaricap)));
    final kalem = Paint()
      ..color = renk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in yol.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, min(d + 6, m.length)), kalem);
        d += 11;
      }
    }
  }

  @override
  bool shouldRepaint(KesikCerceve oldDelegate) => oldDelegate.renk != renk;
}

Future<void> formAc(BuildContext context, {Kisi? kisi, String? iliski, Kisi? icin}) =>
    formAcNav(Navigator.of(context), kisi: kisi, iliski: iliski, icin: icin);

Future<void> formAcNav(NavigatorState nav, {Kisi? kisi, String? iliski, Kisi? icin}) {
  return nav.push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => KisiFormu(kisi: kisi, iliski: iliski, icin: icin),
  ));
}

void kisiAc(BuildContext context, String id) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => KisiSayfasi(id: id),
  );
}

/// Drive veya Dropbox'taki bir ağaç dosyasını açar: yeni telefonda kendi ağacın
/// ya da seninle paylaşılan bir ağaç. Başarılıysa true döner.
/// Google Drive uygulamasını açar; yoksa haber verir.
Future<void> driveAc() async {
  try {
    if (!await Yerel.driveAc()) bildir(t('drive_yok'));
  } on YerelHata catch (e) {
    bildir(e.mesaj);
  }
}

Future<bool> dosyaAcAkisi(BuildContext context) async {
  // Seçici açılmadan önce: Drive'a nasıl gidileceği ve dosya görünmezse ne yapılacağı.
  // Tarayıcıda Google'ın kendi dosya seçicisi açıldığı için bu ipucu gerekmez.
  final devam = kIsWeb ? true : await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(t('ac_ipucu_b')),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('ac_ipucu', {'dosya': depo.dosyaAdi ?? 'soyagaci.json'})),
        const SizedBox(height: 12),
        Text(t('ac_ipucu_yok'), style: TextStyle(fontSize: 13.5, color: Renkler.of(d).soluk)),
      ]),
      actions: [
        TextButton(onPressed: driveAc, child: Text(t('drive_ac'))),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(t('devam'))),
      ],
    ),
  );
  if (devam != true || !context.mounted) return false;
  try {
    final s = await depo.dosyaSec();
    if (s == null) return false;
    final uzak = s.agac;
    if (uzak != null) {
      final sahip = uzak.sahip;
      final uyeler = {
        if (sahip != null) sahip.id: sahip,
        ...uzak.uyeler,
      }.values.toList();
      if (uyeler.isNotEmpty && !uyeler.any((u) => u.id == depo.ben?.id)) {
        if (!context.mounted) return false;
        final secim = await showDialog<String>(
          context: context,
          builder: (d) => SimpleDialog(
            title: Text(t('kimsin')),
            children: [
              for (final u in uyeler)
                SimpleDialogOption(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  onPressed: () => Navigator.pop(d, u.id),
                  child: Text(u.id == sahip?.id ? t('sahibi_x', {'ad': u.ad}) : u.ad,
                      style: const TextStyle(fontSize: 16)),
                ),
              SimpleDialogOption(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                onPressed: () => Navigator.pop(d, ''),
                child: Text(t('listede_yok'), style: const TextStyle(fontSize: 16)),
              ),
            ],
          ),
        );
        if (secim == null) return false;
        if (secim.isNotEmpty) depo.kimlikAl(uyeler.firstWhere((u) => u.id == secim));
      }
    }
    var koru = true;
    if (depo.agac.kisiler.isNotEmpty && uzak != null && uzak.kisiler.isNotEmpty) {
      if (!context.mounted) return false;
      final c = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(t(kIsWeb ? 'telefondakiler_w' : 'telefondakiler')),
          content: Text(t(kIsWeb ? 'birlestir_soru_w' : 'birlestir_soru', {'a': depo.agac.kisiler.length, 'b': uzak.kisiler.length})),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t('hayir_dosya'))),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(t('evet_ekle'))),
          ],
        ),
      );
      if (c == null) return false;
      koru = c;
    }
    bildir(await depo.katil(s, yereliKoru: koru));
    return depo.durum != 'hata';
  } on YerelHata catch (e) {
    bildir(e.mesaj);
    return false;
  }
}

Future<bool> yeniDosyaAkisi() async {
  try {
    final m = await depo.yeniDosya();
    if (m != null) bildir(m);
    return depo.dosyaUri != null && depo.durum != 'hata';
  } on YerelHata catch (e) {
    bildir(e.mesaj);
    return false;
  }
}

void agactaGoster(BuildContext context, String id) {
  depo.odakla(id);
  sekme.value = 0;
}

class KisiSayfasi extends StatelessWidget {
  final String id;
  const KisiSayfasi({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: depo,
      builder: (context, _) {
        final k = depo.kisi(id);
        if (k == null) return SizedBox(height: 120, child: Center(child: Text(t('kisi_yok'))));
        return _icerik(context, k);
      },
    );
  }

  Widget _icerik(BuildContext context, Kisi k) {
    final r = Renkler.of(context);
    final alt = [k.kizlikNotu.isNotEmpty ? t('kizlik_x', {'x': k.kizlikNotu}) : '', k.hayat]
        .where((x) => x.isNotEmpty)
        .join(' · ');
    final olay = depo.olayOlustur(k);
    final dogrudan = depo.dogrudan(k);
    final bekleyen = depo.isteklerim.where((i) => i.kisiId == k.id && i.durum == 'bekliyor').length;
    final anne = depo.kisi(k.anneId), baba = depo.kisi(k.babaId);

    Widget satir(String etiket, Widget deger) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 104, child: Text(etiket, style: TextStyle(color: r.soluk, fontSize: 15))),
            Expanded(child: deger),
          ]),
        );
    Widget metin(String s) => Text(s, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600));
    Widget baglar(List<Kisi> l) => Wrap(spacing: 6, runSpacing: 6, children: [
          for (final x in l)
            ActionChip(
              label: Text(x.tamAd),
              onPressed: () {
                Navigator.of(context).pop();
                agactaGoster(context, x.id);
              },
            ),
        ]);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Avatar(k, boyut: 88),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(k.tamAd, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.15)),
              if (alt.isNotEmpty) Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(alt, style: TextStyle(color: r.soluk, fontSize: 15)),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        if (k.dogum.metin.isNotEmpty) satir(t('dogum'), metin(k.dogum.metin)),
        if (k.yer.isNotEmpty) satir(t('dogum_yeri'), metin(k.yer)),
        if (k.vefat)
          satir(t('vefat'), metin([
            k.vefatTarihi.metin.isNotEmpty ? k.vefatTarihi.metin : t('tarih_bilinmiyor'),
            if (k.vefatYasi != null) t('n_yasinda', {'n': k.vefatYasi}),
          ].join(' · '))),
        if (anne != null) satir(t('annesi'), baglar([anne])),
        if (baba != null) satir(t('babasi'), baglar([baba])),
        if (depo.esleri(k).isNotEmpty) satir(t('k_esi'), baglar(depo.esleri(k))),
        if (depo.cocuklari(k.id).isNotEmpty) satir(t('cocuklari'), baglar(depo.cocuklari(k.id))),
        if (depo.kardesleri(k).isNotEmpty) satir(t('kardesleri'), baglar(depo.kardesleri(k))),
        if (k.not.isNotEmpty) satir(t('not'), Text(k.not, style: const TextStyle(fontSize: 15))),
        if (depo.paylasimli) satir(t('ekleyen'), metin(depo.uyeAdi(k.ekleyen))),
        if (!dogrudan)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: r.kart, borderRadius: BorderRadius.circular(12)),
            child: Text(
              bekleyen > 0
                  ? t('bekleyen_istek', {'n': bekleyen})
                  : t('baskasi_ekledi', {'ad': depo.uyeAdi(k.ekleyen)}),
              style: TextStyle(color: r.soluk, fontSize: 14),
            ),
          ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (anne == null) _ekle(context, t('k_anne'), 'anne', k),
          if (baba == null) _ekle(context, t('k_baba'), 'baba', k),
          _ekle(context, t('n_es'), 'es', k),
          _ekle(context, t('n_cocuk'), 'cocuk', k),
        ]),
        const SizedBox(height: 8),
        if (olay != null)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t(olay.tur == 'dg' ? 'dg_hatirlat' : 'vefat_hatirlat'),
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(t('her_yil', {
                  'tarih': tarihMetni(gun: olay.gun, ay: olay.ay),
                  'saat': saatMetni(depo.saat, depo.dakika)
                }) +
                (depo.takvimAcik ? '' : '\n${t('tk_ac_ipucu')}')),
            value: olay.acik,
            onChanged: (v) => depo.olayAyarla(k, olay.tur, v),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
                k.vefat
                    ? t('vefat_gunay')
                    : t('dg_gunay'),
                style: TextStyle(color: r.soluk, fontSize: 14)),
          ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: r.vurgu, minimumSize: const Size(0, 48)),
              onPressed: () {
                final nav = Navigator.of(context);
                nav.pop();
                formAcNav(nav, kisi: k);
              },
              child: Text(t(dogrudan ? 'duzenle' : 'oner')),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () {
                Navigator.of(context).pop();
                agactaGoster(context, k.id);
              },
              child: Text(t('agacta_goster')),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          if (depo.kokId != k.id)
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () {
                  depo.kokYap(k.id);
                  Navigator.of(context).pop();
                  sekme.value = 0;
                  bildir(t('kok_oldu', {'ad': k.tamAd}));
                },
                child: Text(t('kok_yap')),
              ),
            ),
          if (depo.kokId != k.id) const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  foregroundColor: r.vurgu,
                  side: BorderSide(color: r.vurgu)),
              onPressed: () {
                Navigator.of(context).pop();
                final yedek = depo.sil(k);
                if (yedek == null) {
                  bildir(t('silme_gitti', {'ad': depo.uyeAdi(k.ekleyen)}));
                } else {
                  bildir(t('silindi', {'ad': k.tamAd}), eylem: t('geri_al'), islem: () => depo.geriAl(yedek));
                }
              },
              child: Text(t(dogrudan ? 'sil' : 'silme_iste')),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () {
              final nav = Navigator.of(context);
              nav.pop();
              disaAktarAc(nav.context, kisiId: k.id);
            },
            icon: const Icon(Icons.account_tree_outlined),
            label: Text(t('disa_aktar')),
          ),
        ),
      ]),
    );
  }

  Widget _ekle(BuildContext context, String etiket, String iliski, Kisi k) => OutlinedButton.icon(
        onPressed: () {
          final nav = Navigator.of(context);
          nav.pop();
          formAcNav(nav, iliski: iliski, icin: k);
        },
        icon: const Icon(Icons.add, size: 18),
        label: Text(etiket),
      );
}
