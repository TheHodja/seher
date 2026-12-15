"""flutter create sonrası Android ve web projelerini seher için ayarlar."""
import glob
import json
import os
import re
import shutil

KOK = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(KOK)

def android():
    # 1) Kotlin tarafı: dosya ve takvim kanalı
    for eski in glob.glob('android/app/src/main/**/MainActivity.*', recursive=True):
        os.remove(eski)
    hedef = 'android/app/src/main/kotlin/com/ailem/soyagaci/MainActivity.kt'
    os.makedirs(os.path.dirname(hedef), exist_ok=True)
    shutil.copy('tool/MainActivity.kt', hedef)

    # 2) Manifest: takvim izinleri ve uygulama adı
    yol = 'android/app/src/main/AndroidManifest.xml'
    m = open(yol, encoding='utf-8').read()
    izinler = ''.join(
        f'    <uses-permission android:name="android.permission.{p}"/>\n'
        for p in ['READ_CALENDAR', 'WRITE_CALENDAR']
        if f'android.permission.{p}' not in m
    )
    m = m.replace('<application', izinler + '    <application', 1) if izinler else m
    m = re.sub(r'android:label="[^"]*"', 'android:label="seher"', m, count=1)
    if 'ApkSaglayici' not in m:
        saglayici = ('        <provider android:name="com.ailem.soyagaci.ApkSaglayici"\n'
                     '            android:authorities="com.ailem.soyagaci.apk"\n'
                     '            android:exported="false"\n'
                     '            android:grantUriPermissions="true"/>\n')
        m = m.replace('</application>', saglayici + '    </application>', 1)
    # Android 11+ paket görünürlüğü: Google Drive uygulamasını açabilmek için
    if 'com.google.android.apps.docs' not in m:
        paket = '<package android:name="com.google.android.apps.docs"/>'
        if '<queries>' in m:
            m = m.replace('<queries>', '<queries>\n        ' + paket, 1)
        else:
            m = m.replace('</manifest>', '    <queries>\n        ' + paket + '\n    </queries>\n</manifest>', 1)
    open(yol, 'w', encoding='utf-8').write(m)

    # 3) Uygulama simgesi: eski tip simgeler + Android 8+ uyarlanabilir simge (ön plan, arka plan, tek renk)
    shutil.copytree('tool/ikon/res', 'android/app/src/main/res', dirs_exist_ok=True)
    print('Android projesi hazır.')


def web():
    shutil.copy('tool/web/seher_kopru.js', 'web/seher_kopru.js')
    shutil.copy('tool/web/ayar.js', 'web/ayar.js')
    shutil.copy('tool/web/favicon.png', 'web/favicon.png')
    shutil.copy('tool/web/privacy.html', 'web/privacy.html')
    shutil.copytree('tool/web/icons', 'web/icons', dirs_exist_ok=True)

    yol = 'web/index.html'
    h = open(yol, encoding='utf-8').read()
    h = re.sub(r'<title>.*?</title>', '<title>seher</title>', h, count=1, flags=re.S)
    h = re.sub(r'<meta name="description" content="[^"]*">',
               '<meta name="description" content="seher — calendar-integrated family tree app">', h, count=1)
    h = re.sub(r'<meta name="apple-mobile-web-app-title" content="[^"]*">',
               '<meta name="apple-mobile-web-app-title" content="seher">', h, count=1)
    ek = """  <meta name="theme-color" content="#1F4D3A">
  <style>
    #acilis{position:fixed;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;
      gap:14px;background:#FBF9F4;font:800 28px system-ui,sans-serif;color:#1F4D3A;z-index:0}
    #acilis img{width:96px;height:96px;border-radius:22px}
    @media (prefers-color-scheme: dark){#acilis{background:#0E1813;color:#9FD3B6}}
  </style>
  <script src="ayar.js"></script>
  <script src="seher_kopru.js"></script>
  <script src="https://accounts.google.com/gsi/client" async defer></script>
  <script src="https://apis.google.com/js/api.js" async defer></script>
"""
    if 'seher_kopru.js' not in h:
        h = h.replace('</head>', ek + '</head>', 1)
    acilis = """<div id="acilis"><img src="icons/Icon-192.png" alt=""><div>seher</div></div>
  <script>window.addEventListener('flutter-first-frame',function(){var a=document.getElementById('acilis');if(a)a.remove();});</script>
"""
    if 'id="acilis"' not in h:
        h = re.sub(r'(<body[^>]*>)', lambda m: m.group(1) + '\n  ' + acilis, h, count=1)
    open(yol, 'w', encoding='utf-8').write(h)

    yol = 'web/manifest.json'
    if os.path.exists(yol):
        m = json.load(open(yol, encoding='utf-8'))
        m.update({
            'name': 'seher',
            'short_name': 'seher',
            'description': 'Calendar-integrated family tree app',
            'background_color': '#FBF9F4',
            'theme_color': '#1F4D3A',
        })
        json.dump(m, open(yol, 'w', encoding='utf-8'), ensure_ascii=False, indent=2)
    print('Web projesi hazır.')


if os.path.isdir('android'):
    android()
if os.path.isdir('web'):
    web()

# 4) flutter create'in örnek testi bu uygulamaya ait değil
if os.path.exists('test/widget_test.dart'):
    os.remove('test/widget_test.dart')

