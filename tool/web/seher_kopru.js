// seher'in tarayıcı köprüsü: Google ile giriş, Drive'daki ağaç dosyası, indirme ve paylaşma.
// Dart tarafı (lib/web_kopru_web.dart) buradaki işlevleri çağırır. Her söz {deger, hata} ile
// çözülür, hiçbir zaman reddedilmez; hata kodları: ayar, giris, popup, yok, ag, oku, yaz.
(function () {
  'use strict';
  var A = window.seherAyar || {};
  var DRIVE = 'https://www.googleapis.com/auth/drive.file';
  var TAKVIM = 'https://www.googleapis.com/auth/calendar.app.created';
  var API = 'https://www.googleapis.com/drive/v3/files/';
  var TAKVIM_API = 'https://www.googleapis.com/calendar/v3/';
  var YUKLE = 'https://www.googleapis.com/upload/drive/v3/files';
  var JETON_ANAHTAR = 'seher_jeton';

  var jeton = null;
  var bitis = 0;
  var jetonKapsam = '';
  try {
    var kayitli = JSON.parse(localStorage.getItem(JETON_ANAHTAR) || 'null');
    if (kayitli && kayitli[1] > Date.now() + 60000) {
      jeton = kayitli[0];
      bitis = kayitli[1];
      jetonKapsam = kayitli[2] || DRIVE;
    }
  } catch (e) {}

  // Takvim izni bir kez istendiyse, yenilenen her oturumda Drive izniyle birlikte istenir.
  function takvimIstendi() {
    try { return localStorage.getItem('seher_takvim_izni') === '1'; } catch (e) { return false; }
  }

  function istenenKapsam(gerekli) {
    var k = [DRIVE];
    if (takvimIstendi() || gerekli.indexOf(TAKVIM) >= 0) k.push(TAKVIM);
    return k.join(' ');
  }

  function kapsiyor(gerekli) {
    var var_ = ' ' + jetonKapsam + ' ';
    return gerekli.split(' ').every(function (s) { return var_.indexOf(' ' + s + ' ') >= 0; });
  }

  function sonuc(deger, hata) {
    return { deger: deger === undefined || deger === null ? null : String(deger), hata: hata || null };
  }

  function sar(soz) {
    return Promise.resolve()
      .then(soz)
      .then(function (d) { return sonuc(d, null); })
      .catch(function (e) {
        var kod = typeof e === 'string' ? e : 'ag';
        if (typeof e !== 'string') console.warn('seher:', e);
        return sonuc(null, kod);
      });
  }

  function betikYukle(adres) {
    return new Promise(function (ok, ret) {
      var s = document.createElement('script');
      s.src = adres;
      s.async = true;
      s.onload = function () { ok(); };
      s.onerror = function () { ret('ag'); };
      document.head.appendChild(s);
    });
  }

  var gisSoz = null;
  function gisHazir() {
    if (window.google && google.accounts && google.accounts.oauth2) return Promise.resolve();
    if (!gisSoz) gisSoz = betikYukle('https://accounts.google.com/gsi/client');
    return gisSoz;
  }

  var pickerSoz = null;
  function pickerHazir() {
    if (window.google && google.picker) return Promise.resolve();
    if (!pickerSoz) {
      var gapiSoz = window.gapi ? Promise.resolve() : betikYukle('https://apis.google.com/js/api.js');
      pickerSoz = gapiSoz.then(function () {
        return new Promise(function (ok, ret) {
          gapi.load('picker', { callback: ok, onerror: function () { ret('ag'); } });
        });
      });
    }
    return pickerSoz;
  }

  // Giriş için istemci kimliği yeter; Drive'dan dosya seçmek için API anahtarı da gerekir.
  function ayarVar() {
    return !!A.istemci;
  }

  function etkilesimVar() {
    var u = navigator.userActivation;
    return !u || u.isActive;
  }

  function jetonAl(gerekli) {
    gerekli = gerekli || DRIVE;
    if (!ayarVar()) return Promise.reject('ayar');
    if (jeton && Date.now() < bitis - 60000 && kapsiyor(gerekli)) return Promise.resolve(jeton);
    // Google penceresi yalnızca kullanıcı bir şeye dokunduğunda açılabilir.
    if (!etkilesimVar()) return Promise.reject('giris');
    return gisHazir().then(function () {
      return new Promise(function (ok, ret) {
        var istemci = google.accounts.oauth2.initTokenClient({
          client_id: A.istemci,
          scope: istenenKapsam(gerekli),
          callback: function (y) {
            if (y && y.access_token) {
              jeton = y.access_token;
              bitis = Date.now() + (Number(y.expires_in) || 3600) * 1000;
              jetonKapsam = y.scope || DRIVE;
              try { localStorage.setItem(JETON_ANAHTAR, JSON.stringify([jeton, bitis, jetonKapsam])); } catch (e) {}
              // Kullanıcı izin ekranında bir izni kaldırmış olabilir.
              if (kapsiyor(gerekli)) ok(jeton);
              else ret('izin');
            } else {
              ret('giris');
            }
          },
          error_callback: function (e) {
            ret(e && e.type === 'popup_failed_to_open' ? 'popup' : 'giris');
          },
        });
        istemci.requestAccessToken({ prompt: '' });
      });
    });
  }

  function jetonuUnut() {
    jeton = null;
    bitis = 0;
    jetonKapsam = '';
    try { localStorage.removeItem(JETON_ANAHTAR); } catch (e) {}
  }

  function istek(adres, secenek, hataKodu, gerekli) {
    return jetonAl(gerekli).then(function (j) {
      var s = secenek || {};
      var basliklar = Object.assign({ Authorization: 'Bearer ' + j }, s.headers || {});
      return fetch(adres, Object.assign({}, s, { headers: basliklar })).catch(function () {
        throw 'ag';
      });
    }).then(function (y) {
      if (y.status === 401) {
        jetonuUnut();
        throw 'giris';
      }
      if (y.status === 404 || y.status === 410) throw 'yok';
      if (!y.ok) throw hataKodu || 'ag';
      return y;
    });
  }

  function kimlik(uri) {
    var s = String(uri || '');
    if (s.indexOf('gdrive:') !== 0) throw 'yok';
    return encodeURIComponent(s.slice(7));
  }

  function dosyaOlustur(ad) {
    return sar(function () {
      var sinir = 'seher' + Date.now();
      var ust = JSON.stringify({ name: ad, mimeType: 'application/json' });
      var govde = '--' + sinir + '\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n' + ust +
        '\r\n--' + sinir + '\r\nContent-Type: application/json\r\n\r\n{}\r\n--' + sinir + '--';
      return istek(YUKLE + '?uploadType=multipart&fields=id', {
        method: 'POST',
        headers: { 'Content-Type': 'multipart/related; boundary=' + sinir },
        body: govde,
      }, 'yaz').then(function (y) { return y.json(); }).then(function (j) { return 'gdrive:' + j.id; });
    });
  }

  function dosyaAc(dil) {
    return sar(function () {
      if (!A.anahtar || !A.uygulama) throw 'ayar';
      return Promise.all([jetonAl(), pickerHazir()]).then(function (r) {
        var j = r[0];
        return new Promise(function (ok) {
          var P = google.picker;
          var tumu = new P.DocsView(P.ViewId.DOCS).setMode(P.DocsViewMode.LIST);
          var paylasilan = new P.DocsView(P.ViewId.DOCS).setMode(P.DocsViewMode.LIST).setOwnedByMe(false);
          var yukle = new P.DocsUploadView();
          new P.PickerBuilder()
            .addView(tumu)
            .addView(paylasilan)
            .addView(yukle)
            .enableFeature(P.Feature.SUPPORT_DRIVES)
            .setOAuthToken(j)
            .setDeveloperKey(A.anahtar)
            .setAppId(A.uygulama)
            .setLocale(dil || 'tr')
            .setCallback(function (v) {
              if (v.action === P.Action.PICKED && v.docs && v.docs.length) ok('gdrive:' + v.docs[0].id);
              else if (v.action === P.Action.CANCEL) ok(null);
            })
            .build()
            .setVisible(true);
        });
      });
    });
  }

  function oku(uri) {
    return sar(function () {
      return istek(API + kimlik(uri) + '?alt=media&supportsAllDrives=true', { cache: 'no-store' }, 'oku')
        .then(function (y) { return y.text(); });
    });
  }

  function yaz(uri, metin) {
    return sar(function () {
      return istek(YUKLE + '/' + kimlik(uri) + '?uploadType=media&supportsAllDrives=true&fields=id', {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: metin,
      }, 'yaz').then(function () { return 'true'; });
    });
  }

  function dosyaAdi(uri) {
    return sar(function () {
      return istek(API + kimlik(uri) + '?fields=name&supportsAllDrives=true', {}, 'oku')
        .then(function (y) { return y.json(); })
        .then(function (j) { return j.name || null; });
    });
  }

  // ---------------- Google Takvim: uygulamanın kendi "seher" takvimi ----------------
  function saatDilimi() {
    try { return Intl.DateTimeFormat().resolvedOptions().timeZone || 'Europe/Istanbul'; } catch (e) { return 'Europe/Istanbul'; }
  }

  function json(adres, yontem, govde) {
    return istek(adres, {
      method: yontem,
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: govde === undefined ? undefined : JSON.stringify(govde),
    }, 'yaz', TAKVIM);
  }

  function takvimKimligi() {
    var id = yerelOku('gtakvim');
    if (id) return Promise.resolve(id);
    return json(TAKVIM_API + 'calendars', 'POST', { summary: 'seher', timeZone: saatDilimi() })
      .then(function (y) { return y.json(); })
      .then(function (j) {
        yerelYaz('gtakvim', j.id);
        return j.id;
      });
  }

  // Etkinlik kimliği kişiden ve türden türetilir; böylece aynı gün iki kez yazılmaz.
  function etkinlikKimligi(anahtar) {
    var b = new TextEncoder().encode(String(anahtar));
    var h = 'seher';
    for (var i = 0; i < b.length; i++) h += (b[i] < 16 ? '0' : '') + b[i].toString(16);
    return h;
  }

  function takvimHazirla() {
    return sar(function () {
      try { localStorage.setItem('seher_takvim_izni', '1'); } catch (e) {}
      return jetonAl(DRIVE + ' ' + TAKVIM)
        .then(function () { return takvimKimligi(); })
        .then(function () { return 'true'; })
        .catch(function (e) {
          if (!yerelOku('gtakvim')) {
            try { localStorage.removeItem('seher_takvim_izni'); } catch (x) {}
          }
          throw e;
        });
    });
  }

  function etkinlikYaz(takvim, govde) {
    var adres = TAKVIM_API + 'calendars/' + encodeURIComponent(takvim) + '/events';
    return json(adres + '/' + govde.id, 'PUT', govde).catch(function (e) {
      if (e !== 'yok') throw e;
      return json(adres, 'POST', govde);
    });
  }

  function takvimYaz(anahtar, baslik, aciklama, baslangic, kural) {
    return sar(function () {
      var bas = new Date(Number(baslangic));
      var son = new Date(Number(baslangic) + 15 * 60000);
      var dilim = saatDilimi();
      var govde = {
        id: etkinlikKimligi(anahtar),
        summary: baslik,
        description: aciklama,
        start: { dateTime: bas.toISOString(), timeZone: dilim },
        end: { dateTime: son.toISOString(), timeZone: dilim },
        recurrence: ['RRULE:' + kural],
        reminders: { useDefault: false, overrides: [{ method: 'popup', minutes: 0 }] },
        transparency: 'transparent',
        status: 'confirmed',
      };
      return takvimKimligi().then(function (t) {
        return etkinlikYaz(t, govde).catch(function (e) {
          if (e !== 'yok') throw e;
          // Takvim Google'da silinmiş: yenisini açıp bir kez daha dene.
          try { localStorage.removeItem('seher_gtakvim'); } catch (x) {}
          return takvimKimligi().then(function (t2) { return etkinlikYaz(t2, govde); });
        });
      }).then(function () { return 'true'; });
    });
  }

  function takvimSil(anahtar) {
    return sar(function () {
      var t = yerelOku('gtakvim');
      if (!t) return 'true';
      var adres = TAKVIM_API + 'calendars/' + encodeURIComponent(t) + '/events/' + etkinlikKimligi(anahtar);
      return json(adres, 'DELETE').then(function () { return 'true'; }, function (e) {
        if (e === 'yok') return 'true';
        throw e;
      });
    });
  }

  function takvimKapat() {
    return sar(function () {
      var t = yerelOku('gtakvim');
      var bitir = function () {
        try {
          localStorage.removeItem('seher_gtakvim');
          localStorage.removeItem('seher_takvim_izni');
        } catch (x) {}
        return 'true';
      };
      if (!t) return bitir();
      return json(TAKVIM_API + 'calendars/' + encodeURIComponent(t), 'DELETE').then(bitir, function (e) {
        if (e === 'yok') return bitir();
        throw e;
      });
    });
  }

  function yerelOku(ad) {
    try { return localStorage.getItem('seher_' + ad); } catch (e) { return null; }
  }

  function yerelYaz(ad, metin) {
    try { localStorage.setItem('seher_' + ad, metin); } catch (e) { console.warn('seher: yerel kayıt sığmadı', e); }
  }

  function kopyala(metin) {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      return navigator.clipboard.writeText(metin).then(function () { return 'kopyalandi'; });
    }
    var t = document.createElement('textarea');
    t.value = metin;
    document.body.appendChild(t);
    t.select();
    document.execCommand('copy');
    t.remove();
    return Promise.resolve('kopyalandi');
  }

  function paylas(metin) {
    return sar(function () {
      if (navigator.share) {
        return navigator.share({ text: metin }).then(function () { return 'paylasildi'; }, function (e) {
          if (e && e.name === 'AbortError') return 'iptal';
          return kopyala(metin);
        });
      }
      return kopyala(metin);
    });
  }

  function blob(bayt, tur) {
    return new Blob([bayt], { type: tur });
  }

  function indirBlob(b, ad) {
    var adres = URL.createObjectURL(b);
    var a = document.createElement('a');
    a.href = adres;
    a.download = ad;
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(function () { URL.revokeObjectURL(adres); }, 60000);
  }

  function indir(bayt, ad, tur) {
    return sar(function () {
      indirBlob(blob(bayt, tur), ad);
      return 'indirildi';
    });
  }

  function dosyaPaylas(bayt, ad, tur) {
    return sar(function () {
      var f = new File([bayt], ad, { type: tur });
      if (navigator.canShare && navigator.share && navigator.canShare({ files: [f] })) {
        return navigator.share({ files: [f] }).then(function () { return 'paylasildi'; }, function (e) {
          if (e && e.name === 'AbortError') return 'iptal';
          indirBlob(f, ad);
          return 'indirildi';
        });
      }
      indirBlob(f, ad);
      return 'indirildi';
    });
  }

  function dosyaGoster(bayt, tur) {
    var adres = URL.createObjectURL(blob(bayt, tur));
    var w = window.open(adres, '_blank');
    setTimeout(function () { URL.revokeObjectURL(adres); }, 600000);
    return !!w;
  }

  function adresAc(adres) {
    var w = window.open(adres, '_blank');
    if (w) w.opener = null;
    return !!w;
  }

  window.seherKopru = {
    ayarVar: ayarVar,
    dosyaOlustur: dosyaOlustur,
    dosyaAc: dosyaAc,
    oku: oku,
    yaz: yaz,
    dosyaAdi: dosyaAdi,
    yerelOku: yerelOku,
    yerelYaz: yerelYaz,
    paylas: paylas,
    indir: indir,
    dosyaPaylas: dosyaPaylas,
    dosyaGoster: dosyaGoster,
    adresAc: adresAc,
    takvimHazirla: takvimHazirla,
    takvimYaz: takvimYaz,
    takvimSil: takvimSil,
    takvimKapat: takvimKapat,
  };
})();
