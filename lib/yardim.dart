// Türkçe yardımcılar: ay adları, iyelik eki, harf sıralaması, iller.

const aylar = [
  'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
  'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'
];
const aylarKisa = [
  'Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz',
  'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'
];

String trKucuk(String s) =>
    s.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

String trBuyuk(String s) =>
    s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

const _alfabe = 'abcçdefgğhıijklmnoöprsştuüvyz';

List<int> _anahtar(String s) {
  final out = <int>[];
  for (final r in trKucuk(s).runes) {
    final ch = String.fromCharCode(r);
    final i = _alfabe.indexOf(ch);
    out.add(i >= 0 ? i + 1 : (ch == ' ' ? 0 : 100 + r));
  }
  return out;
}

int trKarsilastir(String a, String b) {
  final x = _anahtar(a), y = _anahtar(b);
  for (var i = 0; i < x.length && i < y.length; i++) {
    if (x[i] != y[i]) return x[i] - y[i];
  }
  return x.length - y.length;
}

/// "Yılmaz" -> "Yılmaz'ın", "Kaya" -> "Kaya'nın", "Öztürk" -> "Öztürk'ün"
String iyelik(String ad) {
  final s = ad.trim();
  if (s.isEmpty) return s;
  final low = trKucuk(s);
  const unluler = 'aıoueiöü';
  var son = '';
  for (final r in low.runes) {
    final ch = String.fromCharCode(r);
    if (unluler.contains(ch)) son = ch;
  }
  const ek = {
    'a': 'ı', 'ı': 'ı', 'o': 'u', 'u': 'u',
    'e': 'i', 'i': 'i', 'ö': 'ü', 'ü': 'ü'
  };
  final v = ek[son] ?? 'i';
  final sonHarf = String.fromCharCode(low.runes.last);
  return "$s'${unluler.contains(sonHarf) ? 'n' : ''}${v}n";
}

bool artikYil(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

DateTime gunOlustur(int y, int ay, int gun) =>
    (ay == 2 && gun == 29 && !artikYil(y)) ? DateTime(y, 2, 28) : DateTime(y, ay, gun);

DateTime bugun() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

int gunFarki(DateTime d) {
  final b = bugun();
  return DateTime.utc(d.year, d.month, d.day)
      .difference(DateTime.utc(b.year, b.month, b.day))
      .inDays;
}

String iki(int n) => n.toString().padLeft(2, '0');

const iller = [
  'Adana', 'Adıyaman', 'Afyonkarahisar', 'Ağrı', 'Aksaray', 'Amasya', 'Ankara',
  'Antalya', 'Ardahan', 'Artvin', 'Aydın', 'Balıkesir', 'Bartın', 'Batman',
  'Bayburt', 'Bilecik', 'Bingöl', 'Bitlis', 'Bolu', 'Burdur', 'Bursa',
  'Çanakkale', 'Çankırı', 'Çorum', 'Denizli', 'Diyarbakır', 'Düzce', 'Edirne',
  'Elazığ', 'Erzincan', 'Erzurum', 'Eskişehir', 'Gaziantep', 'Giresun',
  'Gümüşhane', 'Hakkari', 'Hatay', 'Iğdır', 'Isparta', 'İstanbul', 'İzmir',
  'Kahramanmaraş', 'Karabük', 'Karaman', 'Kars', 'Kastamonu', 'Kayseri',
  'Kırıkkale', 'Kırklareli', 'Kırşehir', 'Kilis', 'Kocaeli', 'Konya',
  'Kütahya', 'Malatya', 'Manisa', 'Mardin', 'Mersin', 'Muğla', 'Muş',
  'Nevşehir', 'Niğde', 'Ordu', 'Osmaniye', 'Rize', 'Sakarya', 'Samsun',
  'Siirt', 'Sinop', 'Sivas', 'Şanlıurfa', 'Şırnak', 'Tekirdağ', 'Tokat',
  'Trabzon', 'Tunceli', 'Uşak', 'Van', 'Yalova', 'Yozgat', 'Zonguldak'
];
