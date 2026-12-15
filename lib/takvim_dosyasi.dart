// Doğum ve anma günlerini her takvim uygulamasının açabildiği bir .ics dosyasına yazar
// (iPhone Takvim, Outlook, Google Takvim'e içe aktarma...).
import 'dart:convert';

import 'depo.dart';
import 'yardim.dart';

String _iki(int n) => n.toString().padLeft(2, '0');

String _kacis(String m) => m
    .replaceAll('\\', '\\\\')
    .replaceAll(';', '\\;')
    .replaceAll(',', '\\,')
    .replaceAll('\r', '')
    .replaceAll('\n', '\\n');

/// RFC 5545: satırlar 75 baytı geçmesin; devam satırı bir boşlukla başlar.
String _katla(String satir) {
  final b = StringBuffer();
  var uzunluk = 0;
  for (final r in satir.runes) {
    final h = String.fromCharCode(r);
    final n = utf8.encode(h).length;
    if (uzunluk + n > 74) {
      b.write('\r\n ');
      uzunluk = 1;
    }
    b.write(h);
    uzunluk += n;
  }
  return b.toString();
}

String takvimDosyasi(Depo d) {
  final b = StringBuffer();
  void s(String x) => b.write('${_katla(x)}\r\n');
  final u = DateTime.now().toUtc();
  final damga = '${u.year}${_iki(u.month)}${_iki(u.day)}T${_iki(u.hour)}${_iki(u.minute)}${_iki(u.second)}Z';

  s('BEGIN:VCALENDAR');
  s('VERSION:2.0');
  s('PRODID:-//seher//family tree//TR');
  s('CALSCALE:GREGORIAN');
  s('METHOD:PUBLISH');
  s('X-WR-CALNAME:seher');
  for (final o in d.olaylar()) {
    if (!o.acik) continue;
    final g = gunOlustur(bugun().year, o.ay, o.gun);
    s('BEGIN:VEVENT');
    s('UID:seher-${o.anahtar.replaceAll(':', '-')}@thehodja.github.io');
    s('DTSTAMP:$damga');
    s('DTSTART:${g.year}${_iki(g.month)}${_iki(g.day)}T${_iki(d.saat)}${_iki(d.dakika)}00');
    s('DURATION:PT15M');
    s('RRULE:${o.kural}');
    s('SUMMARY:${_kacis(o.baslik)}');
    s('DESCRIPTION:${_kacis(d.olayAciklama(o))}');
    s('TRANSP:TRANSPARENT');
    s('BEGIN:VALARM');
    s('ACTION:DISPLAY');
    s('DESCRIPTION:${_kacis(o.baslik)}');
    s('TRIGGER:PT0M');
    s('END:VALARM');
    s('END:VEVENT');
  }
  s('END:VCALENDAR');
  return b.toString();
}
