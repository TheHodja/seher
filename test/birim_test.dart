import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:soyagaci/depo.dart';
import 'package:soyagaci/takvim_dosyasi.dart';
import 'package:soyagaci/dil.dart';
import 'package:soyagaci/disa_aktar.dart';
import 'package:soyagaci/yerlesim.dart';
import 'package:soyagaci/model.dart';
import 'package:soyagaci/yardim.dart';

void main() {
  test('iyelik eki', () {
    expect(iyelik('Ahmet Yılmaz'), "Ahmet Yılmaz'ın");
    expect(iyelik('Ece Kaya'), "Ece Kaya'nın");
    expect(iyelik('Ali Öztürk'), "Ali Öztürk'ün");
    expect(iyelik('Hasan Demir'), "Hasan Demir'in");
    expect(iyelik('Ayşe Koç'), "Ayşe Koç'un");
  });

  test('soyadı gösterimi', () {
    final k = Kisi('p_1')
      ..ad = 'Zeynep'
      ..soyad = 'Yılmaz'
      ..kizlikSoyadi = 'Kaya'
      ..cinsiyet = 'K';
    expect(k.tamAd, 'Zeynep Yılmaz');
    expect(k.kizlikNotu, 'Kaya');
    k.soyadGosterim = 'iki';
    expect(k.tamAd, 'Zeynep Kaya Yılmaz');
    k.soyadGosterim = 'kizlik';
    expect(k.tamAd, 'Zeynep Kaya');
  });

  test('Türkçe sıralama', () {
    final l = ['Şule', 'Ceren', 'Çağla', 'Ömer', 'Osman', 'İsmail', 'Irmak']..sort(trKarsilastir);
    expect(l, ['Ceren', 'Çağla', 'Irmak', 'İsmail', 'Osman', 'Ömer', 'Şule']);
  });

  test('web yedeği okunur', () {
    const metin = '{"app":"soyagaci","surum":1,"kisiler":[{"id":"p_abc","ad":"Hasan","soyad":"Demir",'
        '"cinsiyet":"E","dogum":{"gun":null,"ay":null,"yil":1938},"vefat":true,"vefatYili":2015,'
        '"esIds":["p_def"],"guncelleme":5}],"ayarlar":{"kokId":"p_abc"}}';
    final a = AgacDosyasi.cozumle(metin)!;
    expect(a.kisiler.length, 1);
    expect(a.kisiler['p_abc']!.vefatTarihi.yil, 2015);
    expect(a.kisiler['p_abc']!.hayat, '1938–2015');
    expect(a.kokId, 'p_abc');
  });

  test('birleştirme en yeni hali ve silinenleri korur', () {
    final a = AgacDosyasi(), b = AgacDosyasi();
    a.kisiler['p_1'] = Kisi('p_1')
      ..ad = 'Eski'
      ..guncelleme = 1;
    b.kisiler['p_1'] = Kisi('p_1')
      ..ad = 'Yeni'
      ..guncelleme = 2;
    b.kisiler['p_2'] = Kisi('p_2')
      ..ad = 'Silinecek'
      ..guncelleme = 3;
    a.silinenler['p_2'] = 4;
    final r = AgacDosyasi.birlestir(a, b);
    expect(r.kisiler['p_1']!.ad, 'Yeni');
    expect(r.kisiler.containsKey('p_2'), isFalse);
    final geri = AgacDosyasi.cozumle(r.metin())!;
    expect(geri.kisiler['p_1']!.ad, 'Yeni');
  });

  test('20 dil: çeviri ve tarih biçimi', () async {
    await initializeDateFormatting();
    dilAyarla('tr');
    expect(t('kaydet'), 'Kaydet');
    expect(tAd('olay_dg', 'Ayşe'), "Ayşe'nin doğum günü");
    expect(tarihMetni(gun: 5, ay: 3, yil: 1990), '5 Mart 1990');
    dilAyarla('de');
    expect(t('kaydet'), 'Speichern');
    expect(tAd('olay_dg', 'Ayşe'), 'Geburtstag von Ayşe');
    for (final k in dilKodlari) {
      dilAyarla(k);
      expect(dil, k);
      expect(tarihMetni(gun: 1, ay: 1, yil: 2000).isNotEmpty, isTrue);
      expect(ayAdi(5).isNotEmpty, isTrue);
      expect(t('kaydet').isNotEmpty, isTrue);
    }
    dilAyarla('xx');
    expect(dil, 'en');
    dilAyarla('tr');
  });

  test('eş eklenince çocuklar ortak çocuk olur', () {
    Kisi kisi(String id, String c) => Kisi(id)
      ..ad = id
      ..cinsiyet = c;
    final ben = kisi('p_ben', 'E'), es = kisi('p_es', 'K');
    final cocuk = kisi('p_cocuk', '')..babaId = 'p_ben';
    final baskasi = kisi('p_baskasi', '')
      ..babaId = 'p_ben'
      ..anneId = 'p_eski';
    final eski = kisi('p_eski', 'K');
    depo.agac = AgacDosyasi();
    for (final k in [ben, es, cocuk, baskasi, eski]) {
      depo.agac.kisiler[k.id] = k;
    }
    final d = <String, Kisi>{};
    final l = depo.ortakCocuklariBagla('p_ben', es, d);
    expect(l, [('p_cocuk', 'anne')]);
    expect(d['p_cocuk']!.anneId, 'p_es');
    expect(d.containsKey('p_baskasi'), isFalse);
    // Aynı cinsiyetten "eş" yanlış role yazılmaz.
    expect(depo.ortakCocuklariBagla('p_ben', kisi('p_x', 'E'), <String, Kisi>{}), isEmpty);
  });

  test('takvim dosyası (.ics): her yıl tekrar, 29 Şubat, satır uzunluğu', () {
    depo.agac = AgacDosyasi();
    depo.agac.kisiler['p_uzun'] = Kisi('p_uzun')
      ..ad = 'Şükriye Gülümser Çağlayan Özdemiroğlu'
      ..soyad = 'Karadenizlioğulları'
      ..dogum = Tarih(gun: 29, ay: 2, yil: 1992);
    // Hatırlatması kapalı olanlar dosyaya hiç girmez.
    depo.agac.kisiler['p_kapali'] = Kisi('p_kapali')
      ..ad = 'Gizli'
      ..dogum = Tarih(gun: 3, ay: 4, yil: 1950)
      ..hatirlat = false;
    depo.agac.kisiler['p_vefat'] = Kisi('p_vefat')
      ..ad = 'Anma'
      ..vefat = true
      ..vefatTarihi = Tarih(gun: 5, ay: 6, yil: 2000)
      ..anmaHatirlat = false;
    final ics = takvimDosyasi(depo);
    expect(ics, isNot(contains('p_kapali')));
    expect(ics, isNot(contains('Gizli')));
    expect(ics, isNot(contains('p_vefat')));
    expect('BEGIN:VEVENT'.allMatches(ics).length, 1);
    expect(ics, startsWith('BEGIN:VCALENDAR\r\n'));
    expect(ics, endsWith('END:VCALENDAR\r\n'));
    expect(ics, contains('RRULE:FREQ=YEARLY;BYMONTH=2;BYMONTHDAY=-1'));
    expect(ics, contains('UID:seher-p_uzun-dg@thehodja.github.io'));
    for (final satir in ics.split('\r\n')) {
      expect(utf8.encode(satir).length, lessThanOrEqualTo(75), reason: satir);
    }
  });

  group('dışa aktarma yerleşimi', () {
    Kisi kisi(String id, String c, {String? anne, String? baba, List<String> es = const [], int? yil}) => Kisi(id)
      ..ad = id.substring(2)
      ..cinsiyet = c
      ..anneId = anne
      ..babaId = baba
      ..esIds = [...es]
      ..dogum = Tarih(yil: yil);
    Map<String, Kisi> agac() {
      final l = [
        kisi('p_dede', 'E', es: ['p_nine']),
        kisi('p_nine', 'K', es: ['p_dede']),
        kisi('p_baba', 'E', anne: 'p_nine', baba: 'p_dede'),
        kisi('p_anne', 'K'), // babayla eş bağı yok, ama çocukları ortak
        kisi('p_ben', 'E', anne: 'p_anne', baba: 'p_baba', es: ['p_es'], yil: 1992),
        kisi('p_kardes', 'K', anne: 'p_anne', baba: 'p_baba', yil: 1995),
        kisi('p_es', 'K', es: ['p_ben']),
        kisi('p_cocuk', 'K', anne: 'p_es', baba: 'p_ben'),
        kisi('p_yabanci', 'E'), // bağsız kişi
      ];
      return {for (final k in l) k.id: k};
    }

    test('kişinin alt-üst soyu: atalar, torunlar ve torunların eşleri; kardeş yok', () {
      final k = agac();
      expect(kisiKumesi(k, 'p_ben'),
          {'p_ben', 'p_baba', 'p_anne', 'p_dede', 'p_nine', 'p_es', 'p_cocuk'});
    });

    test('herkes: kutular çakışmaz, kuşaklar sıralı, anne-baba yan yana', () {
      final k = agac();
      final y = yerlesimYap(k, k.keys.toSet(), 'p_ben');
      expect(y.kutular.keys.toSet(), k.keys.toSet());
      final l = y.kutular.entries.toList();
      for (var i = 0; i < l.length; i++) {
        for (var j = i + 1; j < l.length; j++) {
          final a = l[i].value, b = l[j].value;
          final ust = (a.x - b.x).abs() < kutuG && (a.y - b.y).abs() < kutuY;
          expect(ust, isFalse, reason: '${l[i].key} ile ${l[j].key} üst üste');
        }
      }
      final p = y.kutular;
      expect(p['p_dede']!.y, lessThan(p['p_baba']!.y));
      expect(p['p_baba']!.y, lessThan(p['p_ben']!.y));
      expect(p['p_ben']!.y, lessThan(p['p_cocuk']!.y));
      expect(p['p_ben']!.y, p['p_es']!.y);
      expect((p['p_baba']!.x - p['p_anne']!.x).abs(), kutuG + esArasi);
      expect(y.genislik, greaterThan(0));
      expect(y.cizgiler, isNotEmpty);
    });

    test('kutu yazısı: yaşayanda doğum, vefat edende aralık; haç simgesi yok', () {
      final canli = Kisi('p_c')
        ..ad = 'Ali'
        ..dogum = Tarih(gun: 8, ay: 6, yil: 1933);
      expect(kutuMetni(canli)[1], '8.6.1933');
      final olu = Kisi('p_o')
        ..ad = 'Ayşe'
        ..dogum = Tarih(yil: 1889)
        ..vefat = true
        ..vefatTarihi = Tarih(gun: 12, ay: 3, yil: 1960);
      expect(kutuMetni(olu)[1], '1889 – 12.3.1960');
      expect(kutuMetni(Kisi('p_x')..vefat = true)[1], '? – ?');
      expect(kutuMetni(olu).join(), isNot(contains('†')));
    });

    test('dosya adı sade', () {
      expect(sadeAd('Ayşe Gül-Çağlar'), 'ayse-gul-caglar');
      expect(sadeAd('***'), 'kisi');
    });
  });
}

