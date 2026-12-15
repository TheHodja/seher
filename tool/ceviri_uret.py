"""tool/ceviri/*.txt dosyalarından lib/ceviri.dart üretir.

Satır biçimi: anahtar|tr|en|de|fr|es|it|pt|nl|pl|ru|uk|el|bg|ar|fa|az|zh|ja|ko|hi
"""
import glob
import os

KOK = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def dart(s):
    return "'" + s.replace('\\', '\\\\').replace("'", "\\'").replace('$', '\\$') + "'"


satirlar = []
for f in sorted(glob.glob(os.path.join(KOK, 'tool', 'ceviri', '*.txt'))):
    for l in open(f, encoding='utf-8'):
        if l.startswith('#') or not l.strip():
            continue
        p = l.rstrip('\n').split('|')
        assert len(p) == 21, (f, p[0], len(p))
        satirlar.append(f"  {dart(p[0])}: [{', '.join(dart(x) for x in p[1:])}],")

with open(os.path.join(KOK, 'lib', 'ceviri.dart'), 'w', encoding='utf-8') as o:
    o.write('// Bu dosya tool/ceviri/*.txt dosyalarından üretilir: python3 tool/ceviri_uret.py\n')
    o.write('// Diller: tr en de fr es it pt nl pl ru uk el bg ar fa az zh ja ko hi\n\n')
    o.write('const Map<String, List<String>> ceviri = {\n')
    o.write('\n'.join(satirlar))
    o.write('\n};\n')
print(len(satirlar), 'anahtar yazıldı')
