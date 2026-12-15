// Dil seçimi, çeviri ve tarih biçimleri.
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import 'ceviri.dart';
import 'yardim.dart';

const dilKodlari = [
  'tr', 'en', 'de', 'fr', 'es', 'it', 'pt', 'nl', 'pl', 'ru',
  'uk', 'el', 'bg', 'ar', 'fa', 'az', 'zh', 'ja', 'ko', 'hi'
];
const dilAdlari = [
  'Türkçe', 'English', 'Deutsch', 'Français', 'Español', 'Italiano', 'Português', 'Nederlands',
  'Polski', 'Русский', 'Українська', 'Ελληνικά', 'Български', 'العربية', 'فارسی', 'Azərbaycan dili',
  '中文', '日本語', '한국어', 'हिन्दी'
];

final dilDegisti = ValueNotifier<String>('tr');
int _i = 0;

String get dil => dilKodlari[_i];

/// [tercih] boşsa telefonun dili kullanılır; listede yoksa İngilizce.
void dilAyarla(String tercih) {
  var kod = tercih;
  if (kod.isEmpty) kod = ui.PlatformDispatcher.instance.locale.languageCode;
  var i = dilKodlari.indexOf(kod);
  if (i < 0) i = 1;
  _i = i;
  Intl.defaultLocale = dilKodlari[i];
  dilDegisti.value = dilKodlari[i];
}

String t(String anahtar, [Map<String, Object?> degerler = const {}]) {
  final l = ceviri[anahtar];
  var s = l == null ? anahtar : l[_i];
  degerler.forEach((k, v) => s = s.replaceAll('{$k}', '${v ?? ''}'));
  return s;
}

/// Kişi adı geçen cümleler: Türkçede "Ahmet'in" gibi iyelik eki {adin} ile gelir.
String tAd(String anahtar, String ad, [Map<String, Object?> degerler = const {}]) =>
    t(anahtar, {...degerler, 'ad': ad, 'adin': iyelik(ad)});

String _bicim(DateFormat Function(String) f, DateTime d) {
  try {
    return f(dil).format(d);
  } catch (_) {
    return f('en').format(d);
  }
}

String ayAdi(int ay) => _bicim(DateFormat.LLLL, DateTime(2020, ay));
String ayKisa(int ay) => _bicim(DateFormat.LLL, DateTime(2020, ay));
String ayYil(DateTime d) => _bicim(DateFormat.yMMMM, d);

String tarihMetni({int? gun, int? ay, int? yil}) {
  if (gun != null && ay != null && yil != null) return _bicim(DateFormat.yMMMMd, DateTime(yil, ay, gun));
  if (gun != null && ay != null) return _bicim(DateFormat.MMMMd, DateTime(2020, ay, gun));
  if (ay != null && yil != null) return _bicim(DateFormat.yMMMM, DateTime(yil, ay));
  if (ay != null) return ayAdi(ay);
  if (yil != null) return '$yil';
  return '';
}

String saatMetni(int s, int d) => '${iki(s)}:${iki(d)}';
