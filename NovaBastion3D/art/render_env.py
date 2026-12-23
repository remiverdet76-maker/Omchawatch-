"""Rendu des décors autour de la base.  Usage : python render_env.py OUT_DIR [home battle outpost] [--preview]"""
import sys, os, json, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
import env as E

args = [a for a in sys.argv[1:] if not a.startswith('--')]
OUT = os.path.abspath(args[0])
THEMES = args[1:] or ['home', 'battle', 'outpost']
PREVIEW = '--preview' in sys.argv
SCALE = 0.08 if PREVIEW else 0.36          # résolution par rapport au monde du jeu
MAN = os.path.join(OUT, 'manifest.json')
man = json.load(open(MAN)) if os.path.exists(MAN) else {}
T0 = time.time()
if '--grounds' in sys.argv:
    # sols haute définition du plateau, découpés par le relief environnant
    import models as M
    for th in THEMES:
        reset(24)
        M.ground(th, seed=9 if th == 'outpost' else 5)
        objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
        E.env(th, holdout_only=True)
        name = 'g/ground_' + th
        man[name] = render(os.path.join(OUT, name + '.png'), objects=objs, ppu=PPU * 0.75, anchor_world=(-14, 14, 0))
        json.dump(man, open(MAN, 'w'), indent=0, sort_keys=True)
        print('%-16s %s  t=%ds' % (name, man[name], time.time() - T0), flush=True)
    sys.exit(0)

for th in THEMES:
    reset(6 if PREVIEW else 20)
    bpy.context.scene.cycles.max_bounces = 3
    E.env(th)
    # cadrage sur le relief réel (la boîte englobante du terrain, tourné de 45°, serait bien trop grande)
    ter = bpy.data.objects['terrain']
    pts = [ter.matrix_world @ v.co for v in ter.data.vertices]
    objs = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o.name not in ('liquid', 'terrain')]
    name = 'g/env_' + th
    a = render(os.path.join(OUT, name + '.png'), objects=objs, margin=0.0, ppu=PPU * SCALE, anchor_world=(-14, 14, 0),
               extra_points=pts)
    if not PREVIEW:
        man[name] = a
        json.dump(man, open(MAN, 'w'), indent=0, sort_keys=True)
    print('%-16s %s  objets=%d  t=%ds' % (name, a, len(objs), time.time() - T0), flush=True)
