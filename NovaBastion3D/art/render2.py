"""Rendu du lot 2.  Usage : python render2.py OUT_DIR [groupe ...]"""
import sys, os, json, math, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
import models as M
import models2 as M2

OUT = os.path.abspath(sys.argv[1])
GROUPS = sys.argv[2:] or ['misc', 'hero', 'pirates', 'buildings', 'anims', 'ground']
MAN = os.path.join(OUT, 'manifest.json')
man = json.load(open(MAN)) if os.path.exists(MAN) else {}
T0 = time.time()
UPPU = PPU * 2.8


def save():
    json.dump(man, open(MAN, 'w'), indent=0, sort_keys=True)


def job(name, build, samples=28, ppu=PPU, catcher=None, anchor=(0, 0, 0)):
    reset(samples)
    if catcher:
        shadow_catcher(catcher)
    build()
    man[name] = render(os.path.join(OUT, name + '.png'), ppu=ppu, anchor_world=anchor)
    print('%-24s %s  t=%ds' % (name, man[name], time.time() - T0), flush=True)


def unit_job(name, fn, d, f, frames, team=None):
    def build():
        Mt = M.umats(team)
        fn(Mt, f / frames)
        root = bpy.data.objects.new('root', None)
        bpy.context.scene.collection.objects.link(root)
        for o in list(bpy.context.scene.objects):
            if o.type == 'MESH' and o.parent is None:
                o.parent = root
        root.rotation_euler[2] = d * math.tau / 8
        bpy.context.view_layer.update()
    job(name, build, samples=20, ppu=UPPU)


if 'misc' in GROUPS:
    for k in ('pmine', 'stasis', 'amine'):
        job('b/trap_' + k, lambda: M2.b_trap(k), catcher=1)
    for i in range(5):
        job('ui/league%d' % i, lambda: M2.badge(i), samples=24, ppu=PPU * 1.1)
    for o in (0, 1):
        job('ui/chest%d' % o, lambda: M2.chest(o), samples=24, ppu=PPU * 1.3, catcher=1)
    for k, c in (('heal', '#3fe89a'), ('freeze', '#8fd8ff'), ('haste', '#ffd25a')):
        job('ui/sp_' + k, lambda: M2.vial(c), samples=24, ppu=PPU * 1.1)
    save()

if 'hero' in GROUPS:
    for d in range(8):
        for f in range(4):
            unit_job('u/hero_d%d_f%d' % (d, f), M2.u_hero, d, f, 4)
    save()

if 'pirates' in GROUPS:
    for u, (fn, frames, _) in M.UNITS.items():
        for d in range(8):
            for f in range(frames):
                unit_job('u/p_%s_d%d_f%d' % (u, d, f), fn, d, f, frames, M.PIRATE)
    save()

if 'buildings' in GROUPS:
    for sd, en in (('p', False), ('e', True)):
        for tier in range(4):
            job('b/forge_%s%d' % (sd, tier), lambda: M2.b_forge(M.Pal(tier, en)), catcher=3)
    for tier in range(4):
        job('b/boss_e%d' % tier, lambda: M2.b_mothership(M.Pal(tier, True)), catcher=4)
        job('b/naval_p%d' % tier, lambda: M2.b_naval(M.Pal(tier, False)), catcher=4)
        job('b/shield_p%d' % tier, lambda: M2.b_shield(M.Pal(tier, False)), catcher=2)
    save()

if 'anims' in GROUPS:
    for t in ('core', 'mine', 'reactor', 'lab'):
        for sd, en in (('p', False), ('e', True)):
            for tier in range(4):
                for f in range(6):
                    M.set_phase(f / 6)
                    job('b/%s_%s%d_a%d' % (t, sd, tier, f), lambda: M.BUILD[t](M.Pal(tier, en)), samples=24, catcher=M.SIZE[t])
        save()
    M.set_phase(0)

if 'labfix' in GROUPS:
    for sd, en in (('p', False), ('e', True)):
        for tier in range(4):
            M.set_phase(0)
            job('b/lab_%s%d' % (sd, tier), lambda: M.BUILD['lab'](M.Pal(tier, en)), samples=28, catcher=M.SIZE['lab'])
            for f in range(6):
                M.set_phase(f / 6)
                job('b/lab_%s%d_a%d' % (sd, tier, f), lambda: M.BUILD['lab'](M.Pal(tier, en)), samples=24, catcher=M.SIZE['lab'])
    M.set_phase(0)
    save()

if 'ground' in GROUPS:
    job('g/ground_outpost', lambda: M.ground('outpost', seed=9), samples=24, ppu=PPU * 0.75, anchor=(-14, 14, 0))
    save()

print('DONE', int(time.time() - T0), 's')
