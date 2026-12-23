"""Recadre chaque PNG rendu sur son contenu (alpha > 0) et met à jour les ancrages du manifeste."""
import json, os, sys
from PIL import Image
OUT = os.path.abspath(sys.argv[1])
man = json.load(open(os.path.join(OUT, 'manifest.json')))
saved = 0
for name, (ax, ay, w, h) in man.items():
    p = os.path.join(OUT, name + '.png')
    im = Image.open(p)
    if im.size != (w, h):
        continue  # déjà recadré
    a = im.getchannel('A').point(lambda v: 255 if v > 3 else 0)
    bb = a.getbbox()
    if not bb:
        continue
    x0, y0, x1, y1 = max(0, bb[0] - 2), max(0, bb[1] - 2), min(w, bb[2] + 2), min(h, bb[3] + 2)
    before = os.path.getsize(p)
    im.crop((x0, y0, x1, y1)).save(p, optimize=True)
    saved += before - os.path.getsize(p)
    man[name] = [round(ax - x0, 2), round(ay - y0, 2), x1 - x0, y1 - y0]
json.dump(man, open(os.path.join(OUT, 'manifest.json'), 'w'), indent=0, sort_keys=True)
print('ok', len(man), 'images, gain', saved // 1024, 'Ko')
