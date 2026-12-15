// Kişiler, Takvim ve Ayarlar sekmeleri.
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'depo.dart';
import 'dil.dart';
import 'model.dart';
import 'ortak.dart';
import 'takvim_dosyasi.dart';
import 'yardim.dart';
import 'yerel.dart';

// ---------------------------------------------------------------- Kişiler
class KisilerEkrani extends StatefulWidget {
  const KisilerEkrani({super.key});
  @override
  State<KisilerEkrani> createState() => _KisilerEkraniState();
}

class _KisilerEkraniState extends State<KisilerEkrani> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final r = Renkler.of(context);
    return ListenableBuilder(
      listenable: depo,
      builder: (context, _) {
        final q = trKucuk(_q.trim());
        final hepsi = depo.sirali;
        final liste = q.isEmpty
            ? hepsi
            : hepsi
                .where((k) => [k.ad, k.soyad, k.kizlikSoyadi, k.il, k.ilce, k.koy]
                    .any((v) => trKucuk(v).contains(q)))
                .toList();
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: t('ara'),
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: r.kart,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                hepsi.isEmpty
                    ? t('liste_bos')
                    : t(q.isEmpty ? 'n_kisi' : 'n_sonuc', {'n': liste.length}),
                style: TextStyle(color: r.soluk, fontSize: 14),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: liste.length,
              itemBuilder: (context, i) {
                final k = liste[i];
                final alt = [
                  if (k.kizlikNotu.isNotEmpty) t('kizlik_x', {'x': k.kizlikNotu}),
                  if (k.dogum.metin.isNotEmpty) k.dogum.metin,
                  if (k.yer.isNotEmpty) k.yer,
                ].join(' · ');
                return ListTile(
                  leading: Avatar(k, boyut: 48),
                  title: Text(k.tamAd,
                      style: TextStyle(fontWeight: FontWeight.w700, color: k.vefat ? r.rahmetliYazi : null)),
                  subtitle: alt.isEmpty ? null : Text(alt, maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: Text(k.hayat, style: TextStyle(color: r.soluk, fontSize: 13)),
                  onTap: () => kisiAc(context, k.id),
                );
              },
            ),
          ),
        ]);
      },
    );
  }
}

// ---------------------------------------------------------------- Takvim
Future<void> takvimSecici(BuildContext context, {bool ilk = false}) async {
  List<TakvimBilgi> l;
  try {
    l = await depo.takvimleriGetir();
  } on YerelHata catch (e) {
    bildir(e.mesaj);
    return;
  }
  if (l.isEmpty) {
    if (!ilk) bildir(t('tk_bulunamadi'));
    return;
  }
  if (ilk && l.length == 1) {
    await depo.takvimDegistir(l.first);
    return;
  }
  if (!context.mounted) return;
  final secim = await showModalBottomSheet<TakvimBilgi>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 16), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
          child: Text(t('tk_hangi_s'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(t('tk_hangi_a')),
        ),
        for (final tb in l)
          ListTile(
            leading: CircleAvatar(radius: 11, backgroundColor: Color(0xFF000000 | (tb.renk & 0xFFFFFF))),
            title: Text(tb.ad.isEmpty ? t('tk_adsiz') : tb.ad, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text([tb.hesap, tb.turAdi, if (tb.birincil) t('tk_ana')].where((x) => x.isNotEmpty).join(' · ')),
            trailing: tb.id == depo.takvimId ? const Icon(Icons.check_circle, color: yesil) : null,
            onTap: () => Navigator.pop(c, tb),
          ),
      ]),
    ),
  );
  if (secim != null) {
    await depo.takvimDegistir(secim);
    if (!ilk) bildir(t('tk_artik', {'ad': secim.ad}));
  }
}

class TakvimEkrani extends StatelessWidget {
  const TakvimEkrani({super.key});

  Future<void> _saatSec(BuildContext context) async {
    final secilen = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: depo.saat, minute: depo.dakika),
      helpText: t('bildirim_saati'),
    );
    if (secilen != null) depo.saatAyarla(secilen.hour, secilen.minute);
  }

  @override
  Widget build(BuildContext context) {
    final r = Renkler.of(context);
    return ListenableBuilder(
      listenable: depo,
      builder: (context, _) {
        final olaylar = depo.olaylar();
        final acik = olaylar.where((o) => o.acik).toList();
        final nd = acik.where((o) => o.tur == 'dg').length, na = acik.length - nd;
        final baslik = acik.isEmpty ? t('dg_ve_anma') : t('tk_ozet', {'a': nd, 'b': na});
        String altyazi;
        if (olaylar.isEmpty) {
          altyazi = t('tk_bos');
        } else if (acik.isEmpty) {
          altyazi = t('tk_kapali');
        } else {
          final s = acik.first, n = gunFarki(s.sonraki);
          altyazi = n == 0
              ? t('tk_bugun', {'x': s.baslik})
              : t('tk_siradaki', {
                  'x': s.baslik,
                  'tarih': tarihMetni(gun: s.sonraki.day, ay: s.sonraki.month),
                  'n': n
                });
        }
        final satirlar = <Widget>[];
        int? sonAy;
        for (final o in olaylar) {
          final ay = o.sonraki.year * 12 + o.sonraki.month;
          if (ay != sonAy) {
            sonAy = ay;
            satirlar.add(Padding(
              padding: const EdgeInsets.fromLTRB(4, 20, 4, 6),
              child: Text(ayYil(o.sonraki),
                  style: TextStyle(fontWeight: FontWeight.w800, color: r.koyu ? const Color(0xFF9FD3B6) : yesil)),
            ));
          }
          satirlar.add(_OlaySatiri(o));
        }
        return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 40), children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: r.kart, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(baslik, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.15)),
              const SizedBox(height: 6),
              Text(altyazi, style: TextStyle(color: r.soluk, fontSize: 15)),
              const SizedBox(height: 8),
              // Tarayıcı telefon takvimine yazamaz; hatırlatmaları telefondaki uygulama ekler.
              if (kIsWeb)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.phone_android, color: r.soluk, size: 20),
                    const SizedBox(width: 10),
                    Expanded(child: Text(t('web_takvim'), style: TextStyle(color: r.yazi, fontSize: 14))),
                  ]),
                ),
              // Tarayıcı: Google hesabında uygulamanın kendi "seher" takvimine yazar.
              if (kIsWeb)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t('gtk_ekle'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(t('gtk_ekle_a')),
                  value: depo.takvimAcik,
                  onChanged: (v) async {
                    if (v) bildir(t('gtk_ekleniyor'));
                    final m = await depo.takvimiAc(v);
                    if (m != null) bildir(m);
                  },
                ),
              if (!kIsWeb)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t('tk_ekle'), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(t('tk_ekle_a')),
                value: depo.takvimAcik,
                onChanged: (v) async {
                  if (v) {
                    try {
                      if (!await Yerel.takvimIzni()) {
                        bildir(t('tk_izin_yok'));
                        return;
                      }
                    } on YerelHata catch (e) {
                      bildir(e.mesaj);
                      return;
                    }
                    if (depo.takvimId == null && context.mounted) await takvimSecici(context, ilk: true);
                  }
                  final m = await depo.takvimiAc(v);
                  if (m != null) bildir(m);
                },
              ),
              if (!kIsWeb && depo.takvimAcik)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t('tk_hangi'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(depo.takvimAdi ?? t('tk_otomatik')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => takvimSecici(context),
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t('bildirim_saati'), style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: Text(saatMetni(depo.saat, depo.dakika),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                onTap: () => _saatSec(context),
              ),
              // Google Takvim kullanmayanlar (iPhone Takvim, Outlook...) için tek dosya.
              if (kIsWeb)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t('ics_indir'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(t('ics_indir_a')),
                  trailing: const Icon(Icons.download_outlined),
                  onTap: () async {
                    final bayt = utf8.encode(takvimDosyasi(depo));
                    try {
                      if (await Yerel.dosyaKaydet(null, 'seher-takvim.ics', 'text/calendar', bayt)) {
                        bildir(t('kaydedildi'));
                      }
                    } on YerelHata catch (e) {
                      bildir(e.mesaj);
                    }
                  },
                ),
            ]),
          ),
          ...satirlar,
        ]);
      },
    );
  }
}

class _OlaySatiri extends StatelessWidget {
  final Olay o;
  const _OlaySatiri(this.o);

  @override
  Widget build(BuildContext context) {
    final r = Renkler.of(context);
    final n = gunFarki(o.sonraki);
    final bugunMu = n == 0;
    final anma = o.tur == 'an';
    final kac = o.kacinci;
    final ne = n == 0 ? t('bugun') : n == 1 ? t('yarin') : t('n_gun_sonra', {'n': n});
    final ek = anma
        ? ' · ${t('vefat_yd')}${kac != null ? ', ${t('yil_n', {'n': kac})}' : ''}'
        : (kac != null ? ' · ${t(bugunMu ? 'yas_girdi' : 'yas_girecek', {'n': kac})}' : '');
    Color kutu, kutuYazi;
    if (anma) {
      kutu = bugunMu ? r.serit : r.rahmetliZemin;
      kutuYazi = bugunMu ? r.zemin : r.rahmetliYazi;
    } else {
      kutu = bugunMu ? r.vurgu : r.kart;
      kutuYazi = bugunMu ? Colors.white : r.yazi;
    }
    return InkWell(
      onTap: () => kisiAc(context, o.kisi.id),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: r.cizgi))),
        child: Row(children: [
          Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: kutu,
              borderRadius: BorderRadius.circular(12),
              border: anma && !bugunMu ? Border.all(color: r.rahmetliCizgi) : null,
            ),
            child: Column(children: [
              Text('${o.sonraki.day}',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: kutuYazi, height: 1.1)),
              Text(ayKisa(o.sonraki.month), style: TextStyle(fontSize: 13, color: kutuYazi)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.kisi.tamAd, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text.rich(TextSpan(children: [
                TextSpan(
                    text: ne,
                    style: n <= 1 ? TextStyle(color: r.vurgu, fontWeight: FontWeight.w700) : null),
                TextSpan(text: ek),
              ]), style: TextStyle(color: r.soluk, fontSize: 14)),
            ]),
          ),
          Switch(value: o.acik, onChanged: (v) => depo.olayAyarla(o.kisi, o.tur, v)),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- Ayarlar
class AyarlarEkrani extends StatelessWidget {
  const AyarlarEkrani({super.key});

  Future<void> _dilSec(BuildContext context) async {
    final secim = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (c, kaydir) => ListView(controller: kaydir, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(t('dil'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          ),
          ListTile(
            leading: const Icon(Icons.phone_android),
            title: Text(t('dil_sistem'), style: const TextStyle(fontWeight: FontWeight.w700)),
            trailing: depo.dilTercihi.isEmpty ? const Icon(Icons.check_circle, color: yesil) : null,
            onTap: () => Navigator.pop(c, ''),
          ),
          for (var i = 0; i < dilKodlari.length; i++)
            ListTile(
              title: Text(dilAdlari[i]),
              trailing: depo.dilTercihi == dilKodlari[i] ? const Icon(Icons.check_circle, color: yesil) : null,
              onTap: () => Navigator.pop(c, dilKodlari[i]),
            ),
        ]),
      ),
    );
    if (secim != null) await depo.dilDegistir(secim);
  }

  Widget _bolum(BuildContext context, String baslik, List<Widget> icerik) {
    final r = Renkler.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: r.cizgi),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(baslik, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        ...icerik,
      ]),
    );
  }

  Future<void> _adDuzenle(BuildContext context) async {
    final c = TextEditingController(text: depo.ben?.ad ?? '');
    final ad = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(t('adin')),
        content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(t('vazgec'))),
          FilledButton(onPressed: () => Navigator.pop(d, c.text), child: Text(t('kaydet'))),
        ],
      ),
    );
    if (ad != null && ad.trim().isNotEmpty) depo.benAyarla(ad);
  }

  Future<void> _kes(BuildContext context) async {
    final c = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(t('baglanti_kaldir')),
        content: Text(t(kIsWeb ? 'baglanti_kaldir_a_w' : 'baglanti_kaldir_a')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t('vazgec'))),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(t('kaldir'))),
        ],
      ),
    );
    if (c == true) await depo.baglantiyiKes();
  }

  String _deger(String alan, dynamic v) {
    if (bosMu(v)) return '—';
    switch (alan) {
      case 'anneId':
      case 'babaId':
        return depo.kisi(v as String?)?.tamAd ?? '—';
      case 'esIds':
        return (v as List).map((e) => depo.kisi('$e')?.tamAd ?? '?').join(', ');
      case 'cinsiyet':
        return t(v == 'K' ? 'kadin' : 'erkek');
      case 'soyadGosterim':
        return t(v == 'iki' ? 'g_iki' : v == 'kizlik' ? 'g_kizlik' : 'g_es');
      case 'vefat':
        return t(v == true ? 'vefat_etti' : 'hayatta');
      case 'foto':
        return t('yeni_foto');
      case 'dogum.ay':
      case 'vefatTarihi.ay':
        final n = sayi(v);
        return n != null && n >= 1 && n <= 12 ? ayAdi(n) : '—';
    }
    return '$v';
  }

  String _etiket(String alan) => Kisi.alanEtiketi(alan);

  Widget _istekKarti(BuildContext context, Istek i, {required bool onayci}) {
    final r = Renkler.of(context);
    final k = depo.kisi(i.kisiId);
    final durum = t(i.durum == 'onay' ? 'onaylandi' : i.durum == 'ret' ? 'reddedildi' : 'bekliyor');
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: r.kart, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          onayci ? '${depo.uyeAdi(i.kimden)} · ${k?.tamAd ?? t('silinmis_kisi')}' : '${k?.tamAd ?? t('silinmis_kisi')} · $durum',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        const SizedBox(height: 6),
        if (i.sil)
          Text(t('silmek_istiyor'))
        else
          for (final a in i.alanlar)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '${_etiket(a)}: ', style: TextStyle(color: r.soluk)),
                TextSpan(text: _deger(a, i.eski[a]), style: const TextStyle(decoration: TextDecoration.lineThrough)),
                const TextSpan(text: '  →  '),
                TextSpan(text: _deger(a, i.yeni[a]), style: const TextStyle(fontWeight: FontWeight.w700)),
              ])),
            ),
        if (onayci)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    depo.reddet(i);
                    bildir(t('istek_red'));
                  },
                  child: Text(t('reddet')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: yesil),
                  onPressed: () {
                    depo.onayla(i);
                    bildir(t('islendi'));
                  },
                  child: Text(t('onayla')),
                ),
              ),
            ]),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = Renkler.of(context);
    return ListenableBuilder(
      listenable: depo,
      builder: (context, _) {
        final bekleyen = depo.bekleyenler;
        final benimkiler = depo.isteklerim.take(20).toList();
        final bagli = depo.dosyaUri != null;
        Color nokta;
        String durum;
        switch (depo.durum) {
          case 'bagli':
            nokta = const Color(0xFF2F9E5B);
            final zaman = depo.sonEsitleme;
            durum = t('bagli_x', {'ad': depo.dosyaAdi ?? t('agac_dosyasi')}) +
                (zaman != null ? ' · ${t('son_esitleme', {'saat': saatMetni(zaman.hour, zaman.minute)})}' : '');
            break;
          case 'esitleniyor':
            nokta = const Color(0xFFE0A100);
            durum = t('esitleniyor');
            break;
          case 'hata':
            nokta = r.vurgu;
            durum = depo.hata ?? t('ulasilamadi');
            break;
          default:
            nokta = const Color(0xFFE0A100);
            durum = t(kIsWeb ? 'sadece_tarayici' : 'sadece_telefon');
        }
        final sahip = depo.agac.sahip;
        return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 40), children: [
          if (bekleyen.isNotEmpty)
            _bolum(context, t('onay_bekleyen', {'n': bekleyen.length}), [
              Text(t('onay_a'),
                  style: TextStyle(color: r.soluk, fontSize: 14)),
              for (final i in bekleyen) _istekKarti(context, i, onayci: true),
            ]),
          _bolum(context, t('agac_dosyasi'), [
            Row(children: [
              Container(width: 12, height: 12, decoration: BoxDecoration(color: nokta, shape: BoxShape.circle)),
              const SizedBox(width: 10),
              Expanded(child: Text(durum, style: const TextStyle(fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 8),
            Text(
              bagli
                  ? t('dosya_bagli_a')
                  : t('dosya_yok_a'),
              style: TextStyle(color: r.soluk, fontSize: 14),
            ),
            const SizedBox(height: 12),
            if (!bagli) ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: yesil, minimumSize: const Size(0, 48)),
                onPressed: yeniDosyaAkisi,
                icon: const Icon(Icons.add_to_drive),
                label: Text(t('yeni_dosya')),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () => dosyaAcAkisi(context),
                icon: const Icon(Icons.folder_open_outlined),
                label: Text(t('dosya_ac')),
              ),
            ] else ...[
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: yesil, minimumSize: const Size(0, 48)),
                    onPressed: depo.esitle,
                    icon: const Icon(Icons.sync),
                    label: Text(t('simdi_esitle')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                    onPressed: () => _kes(context),
                    child: Text(t('baglanti_kaldir')),
                  ),
                ),
              ]),
              if (depo.durum == 'hata')
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton(
                    onPressed: () => dosyaAcAkisi(context),
                    child: Text(t('yeniden_sec')),
                  ),
                ),
            ],
          ]),
          if (bagli)
            _bolum(context, t(depo.sahipBen ? 'paylasma' : 'ortak_agac'), [
              if (depo.sahipBen) ...[
                Text(t('paylas_giris'),
                    style: TextStyle(color: r.soluk, fontSize: 14)),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => davetAc(context),
                    icon: const Icon(Icons.person_add_alt_1),
                    label: Text(t('davet')),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  t('paylas_kural'),
                  style: TextStyle(color: r.soluk, fontSize: 14),
                ),
              ] else
                Text(
                  t('uye_kural', {'ad': sahip?.ad ?? t('uye_biri')}),
                  style: TextStyle(color: r.soluk, fontSize: 14),
                ),
              const SizedBox(height: 10),
              for (final u in depo.agac.uyeler.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: r.avatar,
                    child: Text(trBuyuk(u.ad.isEmpty ? '?' : u.ad.substring(0, 1)),
                        style: TextStyle(color: r.avatarYazi, fontWeight: FontWeight.w800)),
                  ),
                  title: Text(u.id == depo.ben?.id ? t('sen_isaret', {'ad': u.ad}) : u.ad),
                  subtitle: Text(t(u.id == sahip?.id ? 'uye_sahip' : 'uye')),
                  trailing: Text(
                      t('n_ekledi', {'n': depo.agac.kisiler.values.where((k) => k.ekleyen == u.id).length}),
                      style: TextStyle(color: r.soluk, fontSize: 13)),
                ),
            ]),
          if (benimkiler.isNotEmpty)
            _bolum(context, t('gonderdigin'), [
              for (final i in benimkiler) _istekKarti(context, i, onayci: false),
            ]),
          _bolum(context, t('uye_sen'), [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(depo.ben?.ad ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(t('sen_a')),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _adDuzenle(context),
            ),
          ]),
          _bolum(context, t('dil'), [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.translate),
              title: Text(depo.dilTercihi.isEmpty ? t('dil_sistem') : dilAdlari[dilKodlari.indexOf(dil)],
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: depo.dilTercihi.isEmpty ? Text(dilAdlari[dilKodlari.indexOf(dil)]) : null,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _dilSec(context),
            ),
          ]),
          _bolum(context, t('yedek'), [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.upload_file_outlined),
              title: Text(t('web_yedek')),
              subtitle: Text(t('web_yedek_a')),
              onTap: () async {
                try {
                  final m = await depo.yedektenYukle();
                  if (m.isNotEmpty) bildir(m);
                } on YerelHata catch (e) {
                  bildir(e.mesaj);
                }
              },
            ),
          ]),
        ]);
      },
    );
  }
}

// ---------------- yakınını davet et ----------------
Future<void> davetAc(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const DavetSayfasi(),
    );

class DavetSayfasi extends StatefulWidget {
  const DavetSayfasi({super.key});
  @override
  State<DavetSayfasi> createState() => _DavetSayfasiState();
}

class _DavetSayfasiState extends State<DavetSayfasi> {
  final _baglanti = TextEditingController();

  @override
  void dispose() {
    _baglanti.dispose();
    super.dispose();
  }

  String get _dosya => depo.dosyaAdi ?? 'soyagaci.json';

  String _mesaj() {
    final url = _baglanti.text.trim();
    return [
      t('dm_giris'),
      '1) ${t('dm_1', {'app': 'seher'})}',
      '2) ${url.isEmpty ? t('dm_2', {'dosya': _dosya}) : t('dm_2_link', {'url': url})}',
      '3) ${t('dm_3', {'x': t('sec_ac'), 'dosya': _dosya})}',
    ].join('\n');
  }

  Future<void> _calistir(Future<void> Function() islem) async {
    try {
      await islem();
    } on YerelHata catch (e) {
      bildir(e.mesaj);
    }
  }

  Future<void> _yapistir() async {
    final v = await Clipboard.getData(Clipboard.kTextPlain);
    final x = v?.text?.trim() ?? '';
    if (x.isNotEmpty) setState(() => _baglanti.text = x);
  }

  Widget _adim(int n, String baslik, String? aciklama, List<Widget> ek) {
    final r = Renkler.of(context);
    final sema = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: sema.primary,
          child: Text('$n', style: TextStyle(color: sema.onPrimary, fontWeight: FontWeight.w800, fontSize: 14)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(baslik, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
            if (aciklama != null) ...[
              const SizedBox(height: 4),
              Text(aciklama, style: TextStyle(color: r.soluk, fontSize: 14, height: 1.35)),
            ],
            const SizedBox(height: 10),
            ...ek,
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = Renkler.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('davet'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 18),
            _adim(1, t('davet_1_b'), t('davet_1_a', {'dosya': _dosya}), [
              OutlinedButton.icon(
                onPressed: driveAc,
                icon: const Icon(Icons.open_in_new, size: 18),
                label: Text(t('drive_ac')),
              ),
            ]),
            _adim(2, t('davet_2_b'), t('davet_2_a'), [
              OutlinedButton.icon(
                onPressed: () => _calistir(Yerel.uygulamayiPaylas),
                icon: const Icon(Icons.android, size: 18),
                label: Text(t('gonder')),
              ),
            ]),
            _adim(3, t('davet_3_b'), null, [
              TextField(
                controller: _baglanti,
                keyboardType: TextInputType.url,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: t('drive_baglanti'),
                  helperText: t('drive_baglanti_a'),
                  helperMaxLines: 2,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: t('yapistir'),
                    icon: const Icon(Icons.content_paste),
                    onPressed: _yapistir,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: r.kart,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: r.cizgi),
                ),
                child: Text(_mesaj(), style: TextStyle(fontSize: 13.5, color: r.yazi, height: 1.4)),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _calistir(() => Yerel.metinPaylas(_mesaj())),
                  icon: const Icon(Icons.send),
                  label: Text(t('mesaj_gonder')),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

