"""Rend toutes les images du jeu.  Usage : python render_all.py OUT_DIR [groupe ...]
Groupes : buildings turrets walls units misc ground (par défaut : tous)."""
import sys, os, json, math, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
import models as M

OUT = os.path.abspath(sys.argv[1])
GROUPS = sys.argv[2:] or ['buildings', 'turrets', 'walls', 'units', 'misc', 'thumbs', 'ground']
MAN = os.path.join(OUT, 'manifest.json')
man = json.load(open(MAN)) if os.path.exists(MAN) else {}
T0 = time.time()


def save():
    json.dump(man, open(MAN, 'w'), indent=0, sort_keys=True)


def job(name, build, samples=28, ppu=PPU, catcher=None, anchor=(0, 0, 0), only=None):
    reset(samples)
    if catcher:
        shadow_catcher(catcher)
    objs = build()
    sel = None
    if only is not None:
        sel = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o.name != 'catcher' and o.get('keep')]
    man[name] = render(os.path.join(OUT, name + '.png'), objects=sel, ppu=ppu, anchor_world=anchor)
    print('%-22s %s  t=%ds' % (name, man[name], time.time() - T0), flush=True)


def mark_new(before):
    for o in bpy.context.scene.objects:
        if o.name not in before:
            o['keep'] = 1


SIDES = (('p', False), ('e', True))

if 'buildings' in GROUPS:
    for t, fn in M.BUILD.items():
        for sd, en in SIDES:
            for tier in range(4):
                job('b/%s_%s%d' % (t, sd, tier), lambda: fn(M.Pal(tier, en)), catcher=M.SIZE[t])
    save()

if 'turrets' in GROUPS:
    for t, fn, s in (('laser', M.b_laser, 2), ('cannon', M.b_cannon, 3)):
        for sd, en in SIDES:
            for tier in range(4):
                job('b/%s_%s%d' % (t, sd, tier), lambda: fn(M.Pal(tier, en), 'base'), catcher=s)
                for k in range(16):
                    a = k * math.tau / 16
                    def head():
                        P = M.Pal(tier, en)
                        before = set(o.name for o in bpy.context.scene.objects)
                        fn(P, 'head', a)
                        mark_new(before)
                    job('b/%s_%s%d_h%02d' % (t, sd, tier, k), head, samples=20, only=True)
        save()

if 'walls' in GROUPS:
    for sd, en in SIDES:
        for tier in range(4):
            job('b/wall_%s%d_post' % (sd, tier), lambda: M.b_wall_post(M.Pal(tier, en)), catcher=1)
            for ax in 'xy':
                job('b/wall_%s%d_%s' % (sd, tier, ax), lambda: M.b_wall_seg(M.Pal(tier, en), ax), samples=20,
                    anchor=(0, 0, 0))
    save()

if 'units' in GROUPS:
    UPPU = PPU * 2.8
    for u, (fn, frames, _) in M.UNITS.items():
        air = u in ('fighter', 'cruiser')
        for d in range(8):
            for f in range(frames):
                def build():
                    Mt = M.umats()
                    fn(Mt, f / frames)
                    root = bpy.data.objects.new('root', None)
                    bpy.context.scene.collection.objects.link(root)
                    for o in list(bpy.context.scene.objects):
                        if o.type == 'MESH' and o.parent is None and o.name != 'catcher':
                            o.parent = root
                    root.rotation_euler[2] = d * math.tau / 8
                    bpy.context.view_layer.update()
                job('u/%s_d%d_f%d' % (u, d, f), build, samples=20, ppu=UPPU, catcher=None)
    job('u/drone', M.u_drone, samples=20, ppu=UPPU)
    save()

if 'misc' in GROUPS:
    job('b/rock', M.b_rock, catcher=2)
    for s in (1, 2, 3, 4):
        job('b/rubble%d' % s, lambda: M.b_rubble(s), samples=20)
    for s in (2, 3, 4):
        job('b/scaf%d' % s, lambda: M.b_scaffold(s), samples=20)
    for k in ('cr', 'pl', 'et'):
        job('ui/ic_' + k, lambda: M.icon(k), samples=24, ppu=PPU * 0.9)
    save()

if 'thumbs' in GROUPS:
    for t, fn, s in (('laser', M.b_laser, 2), ('cannon', M.b_cannon, 3)):
        for tier in range(4):
            job('b/%s_p%d_full' % (t, tier), lambda: fn(M.Pal(tier, False), 'all', -math.pi / 4), catcher=s)
    save()

if 'ground' in GROUPS:
    for th in ('home', 'battle'):
        job('g/ground_' + th, lambda: M.ground(th), samples=24, ppu=PPU * 0.75, anchor=(-14, 14, 0))
    save()

print('DONE', int(time.time() - T0), 's')
