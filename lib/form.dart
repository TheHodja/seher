// Kişi ekleme ve düzenleme formu.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'depo.dart';
import 'dil.dart';
import 'model.dart';
import 'ortak.dart';
import 'yardim.dart';

class KisiFormu extends StatefulWidget {
  final Kisi? kisi;
  final String? iliski; // anne | baba | es | cocuk
  final Kisi? icin;
  const KisiFormu({super.key, this.kisi, this.iliski, this.icin});

  @override
  State<KisiFormu> createState() => _KisiFormuState();
}

class _KisiFormuState extends State<KisiFormu> {
  late final String _id;
  late final bool _ilkKisi;
  final _ad = TextEditingController();
  final _soyad = TextEditingController();
  final _kizlik = TextEditingController();
  final _yil = TextEditingController();
  final _vyil = TextEditingController();
  final _il = TextEditingController();
  final _ilce = TextEditingController();
  final _koy = TextEditingController();
  final _not = TextEditingController();
  int? _gun, _ay, _vgun, _vay;
  String _cinsiyet = '', _gosterim = 'es';
  bool _vefat = false, _hatirlat = true, _anma = true;
  String? _anneId, _babaId;
  List<String> _esler = [];
  String _foto = '';
  String? _hata;

  @override
  void initState() {
    super.initState();
    _ilkKisi = depo.agac.kisiler.isEmpty;
    final e = widget.kisi == null ? null : depo.kisi(widget.kisi!.id);
    final d = e?.kopya() ?? Kisi(depo.yeniId());
    _id = d.id;
    final of = widget.icin;
    if (e == null && of != null) {
      switch (widget.iliski) {
        case 'anne':
          d.cinsiyet = 'K';
          d.soyad = depo.kisi(of.babaId)?.soyad ?? of.babaSoyadi;
          if (of.babaId != null && depo.kisi(of.babaId) != null) d.esIds = [of.babaId!];
          break;
        case 'baba':
          d.cinsiyet = 'E';
          d.soyad = of.babaSoyadi;
          if (of.anneId != null && depo.kisi(of.anneId) != null) d.esIds = [of.anneId!];
          break;
        case 'es':
          d.cinsiyet = of.cinsiyet == 'K' ? 'E' : of.cinsiyet == 'E' ? 'K' : '';
          d.soyad = of.soyad;
          d.esIds = [of.id];
          break;
        case 'cocuk':
          final es = depo.esleri(of);
          final sp = es.length == 1 ? es.first : null;
          final baba = of.cinsiyet == 'E' ? of : (sp != null && sp.cinsiyet == 'E' ? sp : null);
          final anne = of.cinsiyet == 'K' ? of : (sp != null && sp.cinsiyet == 'K' ? sp : null);
          d.babaId = baba?.id;
          d.anneId = anne?.id;
          d.soyad = baba?.soyad ?? of.soyad;
          if (d.babaId != of.id && d.anneId != of.id) {
            if (of.cinsiyet == 'K') {
              d.anneId = of.id;
            } else {
              d.babaId = of.id;
            }
          }
          break;
      }
    }
    _ad.text = d.ad;
    _soyad.text = d.soyad;
    _kizlik.text = d.kizlikSoyadi;
    _cinsiyet = d.cinsiyet;
    _gosterim = d.soyadGosterim;
    _gun = d.dogum.gun;
    _ay = d.dogum.ay;
    _yil.text = d.dogum.yil?.toString() ?? '';
    _il.text = d.il;
    _ilce.text = d.ilce;
    _koy.text = d.koy;
    _vefat = d.vefat;
    _vgun = d.vefatTarihi.gun;
    _vay = d.vefatTarihi.ay;
    _vyil.text = d.vefatTarihi.yil?.toString() ?? '';
    _anneId = depo.kisi(d.anneId) != null ? d.anneId : null;
    _babaId = depo.kisi(d.babaId) != null ? d.babaId : null;
    _esler = d.esIds.where((x) => depo.kisi(x) != null).toList();
    _not.text = d.not;
    _foto = d.foto;
    _hatirlat = e != null ? depo.olayAcik(e, 'dg') : true;
    _anma = e != null ? depo.olayAcik(e, 'an') : true;
  }

  @override
  void dispose() {
    for (final c in [_ad, _soyad, _kizlik, _yil, _vyil, _il, _ilce, _koy, _not]) {
      c.dispose();
    }
    super.dispose();
  }

  Kisi get _onizleme => Kisi(_id)
    ..ad = _ad.text.trim()
    ..soyad = _soyad.text.trim()
    ..kizlikSoyadi = _cinsiyet == 'K' ? _kizlik.text.trim() : ''
    ..cinsiyet = _cinsiyet
    ..soyadGosterim = _gosterim
    ..vefat = _vefat
    ..foto = _foto;

  int? _yilAl(String s) {
    final n = int.tryParse(s.trim());
    return n != null && n >= 1000 && n <= 2200 ? n : null;
  }

  void _cinsiyetSec(String c) {
    setState(() {
      if (c == 'K' && _kizlik.text.trim().isEmpty && _esler.isEmpty && _soyad.text.trim().isNotEmpty) {
        _kizlik.text = _soyad.text.trim();
        _soyad.text = '';
      } else if (c == 'E' && _soyad.text.trim().isEmpty && _kizlik.text.trim().isNotEmpty) {
        _soyad.text = _kizlik.text.trim();
        _kizlik.text = '';
      }
      _cinsiyet = c;
    });
  }

  Future<void> _fotoSec(ImageSource kaynak) async {
    try {
      final x = await ImagePicker().pickImage(source: kaynak, maxWidth: 480, maxHeight: 480, imageQuality: 80);
      if (x == null) return;
      final b = await x.readAsBytes();
      final tur = b.length > 3 && b[0] == 0x89 && b[1] == 0x50 ? 'png' : 'jpeg';
      setState(() => _foto = 'data:image/$tur;base64,${base64Encode(b)}');
    } catch (_) {
      bildir(t('foto_acilamadi'));
    }
  }

  void _kaydet() {
    final ad = _ad.text.trim();
    if (ad.isEmpty) {
      setState(() => _hata = t('ad_bos'));
      return;
    }
    final y = _yilAl(_yil.text), vy = _yilAl(_vyil.text);
    if (_vefat && y != null && vy != null && vy < y) {
      setState(() => _hata = t('vefat_once'));
      return;
    }
    final eski = widget.kisi == null ? null : depo.kisi(widget.kisi!.id);
    final p = eski?.kopya() ?? Kisi(_id);
    p.ad = ad;
    p.soyad = _soyad.text.trim();
    p.cinsiyet = _cinsiyet;
    p.kizlikSoyadi = _cinsiyet == 'K' ? _kizlik.text.trim() : '';
    p.soyadGosterim = _cinsiyet == 'K' ? _gosterim : 'es';
    p.dogum = Tarih(gun: _gun, ay: _ay, yil: y);
    p.il = _il.text.trim();
    p.ilce = _ilce.text.trim();
    p.koy = _koy.text.trim();
    p.vefat = _vefat;
    p.vefatTarihi = _vefat ? Tarih(gun: _vgun, ay: _vay, yil: vy) : Tarih();
    p.anneId = _anneId;
    p.babaId = _babaId;
    p.not = _not.text.trim();
    p.foto = _foto;

    final degisen = <String, Kisi>{};
    Kisi al(String id) => degisen[id] ??= depo.kisi(id)!.kopya();

    final once = Set<String>.from(eski?.esIds ?? const <String>[]);
    final sonra = _esler.where((x) => depo.kisi(x) != null && x != p.id).toSet();
    p.esIds = sonra.toList();
    for (final id in once.difference(sonra)) {
      if (depo.kisi(id) != null) {
        final o = al(id);
        o.esIds = o.esIds.where((x) => x != p.id).toList();
      }
    }
    for (final id in sonra) {
      final o = al(id);
      if (!o.esIds.contains(p.id)) o.esIds = [...o.esIds, p.id];
    }
    final of = widget.icin;
    if (eski == null && of != null && depo.kisi(of.id) != null) {
      if (widget.iliski == 'anne') al(of.id).anneId = p.id;
      if (widget.iliski == 'baba') al(of.id).babaId = p.id;
      if (widget.iliski == 'cocuk' && p.anneId != of.id && p.babaId != of.id) {
        if (of.cinsiyet == 'K') {
          p.anneId = of.id;
        } else {
          p.babaId = of.id;
        }
      }
    }
    degisen[p.id] = p;
    // Yeni kurulan her eş bağında: iki tarafın öbür ebeveyni boş çocukları ortak çocuk sayılır.
    final baglanan = <(String, String)>[];
    for (final id in sonra.difference(once)) {
      final o = degisen[id] ?? depo.kisi(id);
      if (o == null) continue;
      baglanan.addAll(depo.ortakCocuklariBagla(p.id, o, degisen));
      baglanan.addAll(depo.ortakCocuklariBagla(id, p, degisen));
    }
    final istek = depo.kaydet(degisen.values.toList());
    depo.olayAyarla(p, _vefat ? 'an' : 'dg', _vefat ? _anma : _hatirlat);
    if (_ilkKisi || depo.kisi(depo.kokId) == null) depo.kokYap(p.id);
    if (eski == null && of == null) depo.odakla(p.id);
    Navigator.of(context).pop();
    if (istek > 0) {
      bildir(t('onaya_gitti', {'ad': depo.uyeAdi(eski?.ekleyen)}));
    } else if (baglanan.isNotEmpty) {
      bildir(t('cocuk_baglandi', {'n': baglanan.length}),
          eylem: t('geri_al'), islem: () => depo.baglariCoz(baglanan));
    } else {
      bildir(eski == null ? t('eklendi', {'ad': p.tamAd}) : t('kaydedildi'));
    }
  }

  // ---------------- görünüm ----------------
  InputDecoration _kutu(String etiket, {String? ipucu, String? yardim}) => InputDecoration(
        labelText: etiket,
        hintText: ipucu,
        helperText: yardim,
        helperMaxLines: 3,
        border: const OutlineInputBorder(),
      );

  Widget _acilir<T>(String etiket, T? deger, List<DropdownMenuItem<T?>> ogeler, ValueChanged<T?> degisti) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: etiket,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T?>(value: deger, isExpanded: true, items: ogeler, onChanged: degisti),
      ),
    );
  }

  List<DropdownMenuItem<int?>> get _gunler => [
        const DropdownMenuItem<int?>(value: null, child: Text('—')),
        for (var i = 1; i <= 31; i++) DropdownMenuItem<int?>(value: i, child: Text('$i')),
      ];

  List<DropdownMenuItem<int?>> get _aylar => [
        const DropdownMenuItem<int?>(value: null, child: Text('—')),
        for (var i = 1; i <= 12; i++) DropdownMenuItem<int?>(value: i, child: Text(ayAdi(i))),
      ];

  List<DropdownMenuItem<String?>> _kisiSecenekleri(String cins) => [
        DropdownMenuItem<String?>(value: null, child: Text(t('secilmedi'))),
        for (final k in depo.sirali)
          if (k.id != _id && (k.cinsiyet == cins || k.cinsiyet.isEmpty))
            DropdownMenuItem<String?>(
                value: k.id,
                child: Text('${k.tamAd}${k.dogum.yil != null ? ' (${k.dogum.yil})' : ''}',
                    overflow: TextOverflow.ellipsis)),
      ];

  Widget _baslik(String s) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(s, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      );

  Widget _tarihSatiri(int? gun, int? ay, TextEditingController yil, void Function(int?) gunDegisti,
      void Function(int?) ayDegisti) {
    return Row(children: [
      SizedBox(width: 84, child: _acilir<int>(t('gun'), gun, _gunler, gunDegisti)),
      const SizedBox(width: 8),
      Expanded(child: _acilir<int>(t('ay'), ay, _aylar, ayDegisti)),
      const SizedBox(width: 8),
      SizedBox(
        width: 96,
        child: TextField(
          controller: yil,
          keyboardType: TextInputType.number,
          maxLength: 4,
          decoration: _kutu(t('yil')).copyWith(counterText: ''),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final r = Renkler.of(context);
    final kadin = _cinsiyet == 'K';
    const iliskiAdi = {'anne': 'k_anne', 'baba': 'k_baba', 'es': 'n_es', 'cocuk': 'n_cocuk'};
    final baslik = widget.kisi != null
        ? t('duzenle')
        : widget.iliski != null && iliskiAdi[widget.iliski] != null
            ? t('ekle_x', {'x': t(iliskiAdi[widget.iliski]!)})
            : t(_ilkKisi ? 'kendini_ekle' : 'kisi_ekle');
    final eslerSecilebilir = depo.sirali.where((k) => k.id != _id && !_esler.contains(k.id)).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(baslik),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: r.vurgu),
              onPressed: _kaydet,
              child: Text(t('kaydet')),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 48),
        children: [
          if (widget.icin != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(t('icin', {'ad': widget.icin!.tamAd}), style: TextStyle(color: r.soluk, fontSize: 15)),
            ),
          Row(children: [
            Avatar(_onizleme, boyut: 92),
            const SizedBox(width: 16),
            Expanded(
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton.icon(
                    onPressed: () => _fotoSec(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(t('galeri'))),
                OutlinedButton.icon(
                    onPressed: () => _fotoSec(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(t('kamera'))),
                if (_foto.isNotEmpty)
                  TextButton(onPressed: () => setState(() => _foto = ''), child: Text(t('foto_kaldir'))),
              ]),
            ),
          ]),
          const SizedBox(height: 18),
          TextField(
            controller: _ad,
            textCapitalization: TextCapitalization.words,
            decoration: _kutu(t('ad')),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          Text(t('cinsiyet'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'K', label: Text(t('kadin'))),
              ButtonSegment(value: 'E', label: Text(t('erkek'))),
            ],
            selected: _cinsiyet.isEmpty ? <String>{} : {_cinsiyet},
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            onSelectionChanged: (s) => _cinsiyetSec(s.isEmpty ? '' : s.first),
          ),
          const SizedBox(height: 14),
          if (kadin) ...[
            TextField(
              controller: _kizlik,
              textCapitalization: TextCapitalization.words,
              decoration: _kutu(t('kizlik_soyadi'), yardim: t('babasinin')),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
          ],
          TextField(
            controller: _soyad,
            textCapitalization: TextCapitalization.words,
            decoration: _kutu(
              t(kadin ? (_esler.isNotEmpty ? 'esinin_soyadi' : 'soyad_evliyse') : 'soyad'),
              yardim: kadin ? t('evlenmediyse') : null,
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (kadin) ...[
            const SizedBox(height: 14),
            Text(t('hangi_soyad'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'es', label: Text(t('s_es'))),
                ButtonSegment(value: 'iki', label: Text(t('s_iki'))),
                ButtonSegment(value: 'kizlik', label: Text(t('s_kizlik'))),
              ],
              selected: {_gosterim},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _gosterim = s.first),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(t('bosandiysa', {'x': t('s_kizlik')}),
                  style: TextStyle(color: r.soluk, fontSize: 13)),
            ),
          ],
          Container(
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: r.kart, borderRadius: BorderRadius.circular(12)),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: t('gorunen_ad'), style: TextStyle(color: r.soluk)),
              TextSpan(
                  text: _ad.text.trim().isEmpty && _onizleme.soyadlar.isEmpty ? '—' : _onizleme.tamAd,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ])),
          ),
          _baslik(t('dogum_tarihi')),
          _tarihSatiri(_gun, _ay, _yil, (v) => setState(() => _gun = v), (v) => setState(() => _ay = v)),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(t('bilmedigin'),
                style: TextStyle(color: r.soluk, fontSize: 13)),
          ),
          _baslik(t('dogum_yeri')),
          Autocomplete<String>(
            initialValue: TextEditingValue(text: _il.text),
            optionsBuilder: (v) {
              final q = trKucuk(v.text.trim());
              if (q.isEmpty) return const Iterable<String>.empty();
              return iller.where((x) => trKucuk(x).startsWith(q));
            },
            onSelected: (s) => _il.text = s,
            fieldViewBuilder: (context, ctrl, odak, gonder) => TextField(
              controller: ctrl,
              focusNode: odak,
              textCapitalization: TextCapitalization.words,
              decoration: _kutu(t('il')),
              onChanged: (t) => _il.text = t,
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: TextField(
                    controller: _ilce,
                    textCapitalization: TextCapitalization.words,
                    decoration: _kutu(t('ilce')))),
            const SizedBox(width: 8),
            Expanded(
                child: TextField(
                    controller: _koy,
                    textCapitalization: TextCapitalization.words,
                    decoration: _kutu(t('koy')))),
          ]),
          _baslik(t('vefat')),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(t('vefat_etti')),
            value: _vefat,
            onChanged: (v) => setState(() => _vefat = v ?? false),
          ),
          if (_vefat) ...[
            _tarihSatiri(_vgun, _vay, _vyil, (v) => setState(() => _vgun = v), (v) => setState(() => _vay = v)),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(t('vefat_hatirlat')),
              value: _anma,
              onChanged: (v) => setState(() => _anma = v ?? false),
            ),
          ],
          _baslik(t('aile_baglari')),
          _acilir<String>(t('annesi'), _anneId, _kisiSecenekleri('K'), (v) => setState(() => _anneId = v)),
          const SizedBox(height: 12),
          _acilir<String>(t('babasi'), _babaId, _kisiSecenekleri('E'), (v) => setState(() => _babaId = v)),
          const SizedBox(height: 12),
          Text(t('k_esi'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final id in _esler)
              if (depo.kisi(id) != null)
                InputChip(
                  label: Text(depo.kisi(id)!.tamAd),
                  onDeleted: () => setState(() => _esler.remove(id)),
                ),
          ]),
          const SizedBox(height: 6),
          _acilir<String>(
            t(_esler.isEmpty ? 'es_sec' : 'baska_es'),
            null,
            [
              DropdownMenuItem<String?>(value: null, child: Text(t('sec'))),
              for (final k in eslerSecilebilir)
                DropdownMenuItem<String?>(value: k.id, child: Text(k.tamAd, overflow: TextOverflow.ellipsis)),
            ],
            (v) {
              if (v != null) setState(() => _esler.add(v));
            },
          ),
          _baslik(t('diger')),
          if (!_vefat)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t('dg_hatirlat')),
              value: _hatirlat,
              onChanged: (v) => setState(() => _hatirlat = v),
            ),
          const SizedBox(height: 8),
          TextField(controller: _not, maxLines: 3, decoration: _kutu(t('not'))),
          if (_hata != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(_hata!, style: TextStyle(color: r.vurgu, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}
