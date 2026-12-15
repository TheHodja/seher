import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'agac.dart';
import 'depo.dart';
import 'dil.dart';
import 'disa_aktar.dart';
import 'ekranlar.dart';
import 'ortak.dart';
import 'yardim.dart';
import 'yerel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  Yerel.haber = bildir;
  depo.onarim.addListener(() {
    final l = depo.onarim.value;
    if (l.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => bildir(
        t('onarim_bag', {'n': l.length}),
        eylem: t('geri_al'),
        islem: () => depo.baglariCoz(l)));
  });
  await depo.yukle();
  dilAyarla(depo.dilTercihi);
  runApp(const SoyAgacim());
}

ThemeData _tema(Brightness b) {
  final koyu = b == Brightness.dark;
  final sema = ColorScheme.fromSeed(seedColor: yesil, brightness: b).copyWith(
    primary: koyu ? const Color(0xFF9FD3B6) : yesil,
    secondary: koyu ? const Color(0xFFFF6F61) : nar,
    surface: koyu ? const Color(0xFF0E1813) : Colors.white,
  );
  return ThemeData(
    colorScheme: sema,
    useMaterial3: true,
    scaffoldBackgroundColor: sema.surface,
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

class SoyAgacim extends StatelessWidget {
  const SoyAgacim({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: dilDegisti,
      builder: (context, kod, _) => MaterialApp(
        title: 'seher',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: mesajci,
        locale: Locale(kod),
        supportedLocales: [for (final k in dilKodlari) Locale(k)],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: _tema(Brightness.light),
        darkTheme: _tema(Brightness.dark),
        builder: kIsWeb ? _genisEkran : null,
        home: ListenableBuilder(
          listenable: depo,
          // Dil değişince bütün ekranlar yeni dilde yeniden kurulsun.
          builder: (context, _) => KeyedSubtree(
            key: ValueKey(kod),
            child: depo.ben == null || !depo.kurulumBitti ? const Karsilama() : const AnaEkran(),
          ),
        ),
      ),
    );
  }
}

/// Tarayıcıda geniş pencerede uygulama ortada, telefon/tablet genişliğinde durur.
Widget _genisEkran(BuildContext context, Widget? child) {
  const enFazla = 960.0;
  final mq = MediaQuery.of(context);
  if (mq.size.width <= enFazla) return child!;
  final koyu = Theme.of(context).brightness == Brightness.dark;
  return ColoredBox(
    color: koyu ? const Color(0xFF08100C) : const Color(0xFFE9E4DA),
    child: Center(
      child: SizedBox(
        width: enFazla,
        child: MediaQuery(
          data: mq.copyWith(size: Size(enFazla, mq.size.height)),
          child: child!,
        ),
      ),
    ),
  );
}

class Karsilama extends StatefulWidget {
  const Karsilama({super.key});
  @override
  State<Karsilama> createState() => _KarsilamaState();
}

class _KarsilamaState extends State<Karsilama> {
  final _ad = TextEditingController();
  bool _mesgul = false;

  @override
  void dispose() {
    _ad.dispose();
    super.dispose();
  }

  void _devam() {
    if (_ad.text.trim().isEmpty) return;
    setState(() => depo.benAyarla(_ad.text));
  }

  Future<void> _sec(Future<bool> Function() islem) async {
    if (_mesgul) return;
    setState(() => _mesgul = true);
    final ok = await islem();
    if (!mounted) return;
    setState(() => _mesgul = false);
    if (ok) depo.kurulumuBitir();
  }

  Widget _secenek(IconData ikon, String baslik, String aciklama, VoidCallback dokun, {bool oneri = false}) {
    final r = Renkler.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: oneri ? r.kart : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: oneri ? yesil : r.cizgi, width: oneri ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _mesgul ? null : dokun,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(ikon, size: 30, color: oneri ? yesil : r.soluk),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(baslik, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(aciklama, style: TextStyle(color: r.soluk, fontSize: 14)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = Renkler.of(context);
    final adim2 = depo.ben != null;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: ListView(padding: EdgeInsets.zero, children: [
          Container(
            color: r.bant,
            padding: EdgeInsets.fromLTRB(24, MediaQuery.of(context).padding.top + 40, 24, 36),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset('assets/ikon.png', width: 76, height: 76),
              ),
              const SizedBox(height: 18),
              Text(adim2 ? t('merhaba', {'ad': depo.ben!.ad}) : t('app_ad'),
                  style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w800, height: 1.05)),
              const SizedBox(height: 10),
              Text(
                  adim2
                      ? t('hos_alt2')
                      : t('hos_alt1'),
                  style: const TextStyle(color: Colors.white70, fontSize: 16)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: adim2
                ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(t('nerede'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 14),
                    _secenek(
                      Icons.add_to_drive,
                      t('sec_yeni'),
                      t('sec_yeni_a'),
                      () => _sec(yeniDosyaAkisi),
                      oneri: true,
                    ),
                    _secenek(
                      Icons.folder_open_outlined,
                      t('sec_ac'),
                      t('sec_ac_a'),
                      () => _sec(() => dosyaAcAkisi(context)),
                    ),
                    _secenek(
                      Icons.phone_android,
                      t(kIsWeb ? 'sec_yerel_w' : 'sec_yerel'),
                      t('sec_yerel_a'),
                      () => depo.kurulumuBitir(),
                    ),
                    if (_mesgul) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(t('adin_ne'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(t('adin_a'), style: TextStyle(color: r.soluk, fontSize: 15)),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _ad,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(labelText: t('adin'), border: const OutlineInputBorder()),
                      onSubmitted: (_) => _devam(),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: r.vurgu, minimumSize: const Size(0, 52)),
                      onPressed: _devam,
                      child: Text(t('devam'), style: const TextStyle(fontSize: 16)),
                    ),
                  ]),
          ),
        ]),
      ),
    );
  }
}

class AnaEkran extends StatefulWidget {
  const AnaEkran({super.key});
  @override
  State<AnaEkran> createState() => _AnaEkranState();
}

class _AnaEkranState extends State<AnaEkran> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) depo.esitle();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: sekme,
      builder: (context, s, _) => ListenableBuilder(
        listenable: depo,
        builder: (context, _) => _govde(context, s),
      ),
    );
  }

  /// "Bugün Ayşe'nin doğum günü · 30 yaşına girdi" — ad kalın; dil şablonundaki yerine yerleşir.
  List<InlineSpan> _bantMetni(Olay o) {
    final sablon = t(o.tur == 'dg' ? 'banner_dg' : 'banner_an');
    final m = RegExp(r'\{adin\}|\{ad\}').firstMatch(sablon);
    final ad = m != null && m.group(0) == '{adin}' ? iyelik(o.kisi.tamAd) : o.kisi.tamAd;
    final ek = o.kacinci != null
        ? ' · ${t(o.tur == 'dg' ? 'yas_girdi' : 'yil_n', {'n': o.kacinci})}'
        : '';
    const kalin = TextStyle(fontWeight: FontWeight.w800, color: Color(0xFFFFD9D3));
    if (m == null) return [TextSpan(text: '$sablon$ek')];
    return [
      TextSpan(text: sablon.substring(0, m.start)),
      TextSpan(text: ad, style: kalin),
      TextSpan(text: '${sablon.substring(m.end)}$ek'),
    ];
  }

  Widget _govde(BuildContext context, int s) {
    final r = Renkler.of(context);
    final n = depo.agac.kisiler.length;
    final odak = depo.odak;
    final bugunler = depo.olaylar().where((o) => gunFarki(o.sonraki) == 0).toList();
    final bekleyen = depo.bekleyenler.length;
    final altBaslik = s == 0 && odak != null
        ? t('ust_odak', {'n': n, 'ad': odak.tamAd})
        : n > 0
            ? t('ust_sayi', {'n': n})
            : t('ust_bos');
    IconData bulut;
    switch (depo.durum) {
      case 'bagli':
        bulut = Icons.cloud_done_outlined;
        break;
      case 'esitleniyor':
        bulut = Icons.cloud_sync_outlined;
        break;
      case 'hata':
        bulut = Icons.cloud_off_outlined;
        break;
      default:
        bulut = Icons.cloud_outlined;
    }
    final kokFarkli = s == 0 && depo.kokId != null && depo.kisi(depo.kokId) != null && odak?.id != depo.kokId;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(children: [
          Container(
            width: double.infinity,
            color: r.bant,
            padding: EdgeInsets.fromLTRB(18, MediaQuery.of(context).padding.top + 12, 8, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t('app_ad'),
                        style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800, height: 1.05)),
                    const SizedBox(height: 2),
                    Text(altBaslik,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 14)),
                  ]),
                ),
                if (kokFarkli)
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    onPressed: () => depo.odakla(depo.kokId!),
                    child: Text(t('kendime_don')),
                  ),
                if (s == 0 && n > 0)
                  IconButton(
                    tooltip: t('disa_aktar'),
                    color: Colors.white,
                    onPressed: () => disaAktarAc(context, kisiId: depo.odak?.id),
                    icon: const Icon(Icons.download_outlined),
                  ),
                IconButton(
                  tooltip: t('agac_dosyasi'),
                  color: Colors.white,
                  onPressed: () => sekme.value = 3,
                  icon: Icon(bulut),
                ),
              ]),
              for (final o in bugunler)
                Padding(
                  padding: const EdgeInsets.only(top: 8, right: 10),
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => kisiAc(context, o.kisi.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Text.rich(
                          TextSpan(children: _bantMetni(o)),
                          style: const TextStyle(color: Colors.white, fontSize: 15),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          if (kIsWeb && depo.girisGerek)
            Material(
              color: r.kart,
              child: InkWell(
                onTap: depo.esitle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(children: [
                    Icon(Icons.login, color: r.vurgu, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(t('web_giris'),
                          style: TextStyle(color: r.yazi, fontSize: 14, fontWeight: FontWeight.w700)),
                    ),
                    Icon(Icons.chevron_right, color: r.soluk),
                  ]),
                ),
              ),
            ),
          if (depo.durum == 'yerel' && n > 0)
            Material(
              color: r.kart,
              child: InkWell(
                onTap: () => sekme.value = 3,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(children: [
                    Icon(Icons.cloud_off_outlined, color: r.soluk, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(t(kIsWeb ? 'yerel_uyari_w' : 'yerel_uyari'),
                          style: TextStyle(color: r.yazi, fontSize: 14)),
                    ),
                    Icon(Icons.chevron_right, color: r.soluk),
                  ]),
                ),
              ),
            ),
          Expanded(
            child: IndexedStack(index: s, children: const [
              AgacGorunumu(),
              KisilerEkrani(),
              TakvimEkrani(),
              AyarlarEkrani(),
            ]),
          ),
        ]),
        floatingActionButton: (s == 1 || (s == 0 && n > 0))
            ? FloatingActionButton.extended(
                backgroundColor: r.vurgu,
                foregroundColor: Colors.white,
                onPressed: () => formAc(context),
                icon: const Icon(Icons.person_add_alt_1),
                label: Text(t('kisi_ekle')),
              )
            : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: s,
          onDestinationSelected: (i) => sekme.value = i,
          destinations: [
            NavigationDestination(icon: const Icon(Icons.account_tree_outlined), label: t('sekme_agac')),
            NavigationDestination(icon: const Icon(Icons.people_outline), label: t('sekme_kisiler')),
            NavigationDestination(icon: const Icon(Icons.event_outlined), label: t('sekme_takvim')),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: bekleyen > 0,
                label: Text('$bekleyen'),
                child: const Icon(Icons.settings_outlined),
              ),
              label: t('sekme_ayarlar'),
            ),
          ],
        ),
      ),
    );
  }
}
