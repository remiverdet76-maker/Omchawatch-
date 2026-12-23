"""Modèles du lot 2 : héros, pièges, forge de sorts, vaisseau-mère, avant-poste, badges, coffre, fioles."""
import math, random
from lib import *
import models as M
from models import plate, strips, pylon, Pal, TAU


# ------------------------------------------------------------ héros : Commandante Vega
def u_hero(Mt, phase):
    s = math.sin(phase * TAU) * 0.35
    gold = Mt['gold']
    white = mat('hwhite', hexc('#f4f6fb'), metal=0.3, rough=0.25, coat=0.8)
    cape = mat('hcape', hexc('#6a2bd8'), rough=0.6)
    for side, sw in ((-1, s), (1, -s)):
        o = box(sw * 0.1, side * 0.08, 0.0, 0.1, 0.09, 0.3, Mt['dark'], bevel=0.02)
        o.rotation_euler = (0, sw * 0.5, 0)
        box(sw * 0.16, side * 0.08, 0.0, 0.14, 0.1, 0.05, gold, bevel=0.01)
    box(0, 0, 0.28, 0.22, 0.3, 0.26, white, bevel=0.06)
    box(0.115, 0, 0.36, 0.02, 0.16, 0.06, Mt['glow'], bevel=0)
    for side in (-1, 1):
        sphere(0, side * 0.18, 0.52, 0.08, gold)
    o = box(-0.14, 0, 0.18, 0.04, 0.3, 0.38, cape, bevel=0.01)
    o.rotation_euler = (0, -0.25 - abs(s) * 0.2, 0)
    # jetpack
    box(-0.15, 0, 0.32, 0.1, 0.18, 0.2, Mt['dark'], bevel=0.03)
    for side in (-1, 1):
        cone(-0.16, side * 0.06, 0.24, 0.04, 0.02, 0.08, Mt['glow'], verts=12)
    # tête et casque
    sphere(0, 0, 0.64, 0.11, white)
    box(0.07, 0, 0.63, 0.06, 0.15, 0.05, Mt['glow'], bevel=0.01)
    cone(-0.02, 0, 0.72, 0.03, 0.0, 0.14, gold, verts=8).rotation_euler = (0, -0.6, 0)
    # épée d'énergie
    o = box(0.2, 0.2, 0.36, 0.5, 0.04, 0.05, mat('blade', hexc('#ffd25a'), emit=hexc('#ffd25a'), estr=6), bevel=0.01)
    o.rotation_euler = (0, -0.35, 0)
    box(0.02, 0.2, 0.36, 0.08, 0.06, 0.06, Mt['dark'], bevel=0.01)


# ------------------------------------------------------------ pièges (visibles dans la colonie)
def b_trap(kind):
    P = Pal(1)
    box(0, 0, 0, 0.7, 0.7, 0.05, P.dark, bevel=0.03)
    if kind == 'pmine':
        cyl(0, 0, 0.05, 0.24, 0.08, P.armor2, verts=24)
        sphere(0, 0, 0.13, 0.12, mat('red', hexc('#ff3a2a'), emit=hexc('#ff3a2a'), estr=4), sz=0.6)
        for a in range(6):
            ang = a / 6 * TAU
            box(math.cos(ang) * 0.27, math.sin(ang) * 0.27, 0.05, 0.08, 0.04, 0.04, P.trim, bevel=0, rot=ang)
    elif kind == 'stasis':
        torus(0, 0, 0.08, 0.26, 0.04, P.armor)
        torus(0, 0, 0.1, 0.16, 0.025, mat('ice', hexc('#8fd8ff'), emit=hexc('#8fd8ff'), estr=4))
        cyl(0, 0, 0.05, 0.08, 0.12, P.dark, verts=16)
        sphere(0, 0, 0.2, 0.06, mat('ice', hexc('#8fd8ff'), emit=hexc('#8fd8ff'), estr=4))
    elif kind == 'amine':
        cyl(0, 0, 0.05, 0.05, 0.3, P.steel, verts=12)
        sphere(0, 0, 0.45, 0.14, P.armor)
        for a in range(8):
            ang = a / 8 * TAU
            o = cone(math.cos(ang) * 0.14, math.sin(ang) * 0.14, 0.4, 0.035, 0, 0.12, P.accent, verts=8)
            o.rotation_euler = (0, math.pi / 2, ang)
        sphere(0, 0, 0.45, 0.05, mat('red', hexc('#ff3a2a'), emit=hexc('#ff3a2a'), estr=6))


# ------------------------------------------------------------ forge de sorts
def b_forge(P):
    t = P.tier
    z = plate(P, 3)
    cyl(0, 0, z, 1.0, 0.25, P.dark, verts=6, bevel=0.04).rotation_euler[2] = math.pi / 6
    z += 0.25
    cyl(0, 0, z, 0.72, 0.5, P.armor, verts=48, bevel=0.05)
    torus(0, 0, z + 0.25, 0.73, 0.03, P.trim)
    brew = mat('brew', hexc('#b45bff'), rough=0.05, trans=0.4, emit=hexc('#b45bff'), estr=2.5)
    cyl(0, 0, z + 0.5, 0.6, 0.05, brew, verts=48, bevel=0)
    torus(0, 0, z + 0.52, 0.64, 0.05, P.dark)
    cols = ('#3fe89a', '#8fd8ff', '#ffd25a')
    for i, c in enumerate(cols):
        a = i / 3 * TAU + 0.6
        x, y = math.cos(a) * 1.05, math.sin(a) * 1.05
        cyl(x, y, z - 0.25, 0.14, 0.1, P.dark, verts=16)
        liquid = mat('vial%d' % i, hexc(c), rough=0.05, trans=0.3, emit=hexc(c), estr=2.5)
        cyl(x, y, z - 0.15, 0.1, 0.45 + t * 0.06, liquid, verts=16, bevel=0)
        sphere(x, y, z + 0.32 + t * 0.06, 0.1, mat('glassv', (0.8, 0.9, 1.0), rough=0.05, trans=0.9, alpha=0.5))
    for k in range(2 + t):
        sphere(math.cos(k * 2.1) * 0.25, math.sin(k * 2.1) * 0.25, z + 0.7 + k * 0.12, 0.05 + k * 0.01, brew)
    light_point(0, 0, z + 0.8, hexc('#b45bff'), power=50, radius=0.3)


# ------------------------------------------------------------ vaisseau-mère (boss)
def b_mothership(P):
    t = P.tier
    z = plate(P, 4)
    for x, y in ((1.2, 1.2), (-1.2, 1.2), (1.2, -1.2), (-1.2, -1.2)):
        cyl(x, y, z, 0.16, 0.6, P.dark, verts=16)
        sphere(x, y, z + 0.62, 0.08, P.trim)
    zc = z + 1.0
    hull = mat('hull', hexc('#4a3a48' if t < 2 else '#3a2030'), metal=0.6, rough=0.35, coat=0.4)
    o = sphere(0, 0, zc, 1.7, hull, sz=0.32)
    o.scale = (1.0, 0.75, 1.0)
    box(0.3, 0, zc + 0.3, 1.4, 0.9, 0.35, hull, bevel=0.1)
    box(-0.4, 0, zc + 0.6, 0.7, 0.6, 0.45, P.armor, bevel=0.08)
    box(-0.1, 0, zc + 0.75, 0.04, 0.5, 0.12, P.energy, bevel=0)
    for side in (-1, 1):
        box(-0.2, side * 1.05, zc - 0.05, 1.8, 0.3, 0.18, P.dark, bevel=0.05)
        for k in range(3):
            sphere(-1.1, side * (0.9 + k * 0.12), zc, 0.07, P.energy)
        cyl(0.7, side * 0.55, zc + 0.48, 0.14, 0.18, P.dark, verts=16)
        o = cyl(1.15, side * 0.55, zc + 0.57, 0.06, 0.8, P.steel, verts=12)
        o.location.z = zc + 0.57
        o.rotation_euler = (0, math.radians(90), 0)
    for k in range(5):
        sphere(-1.55, (k - 2) * 0.22, zc, 0.11, P.energy)
    o = sphere(0, 0, zc - 0.45, 0.5, P.energy, sz=0.4)
    light_point(0, 0, zc - 0.6, P.energy_rgb, power=120, radius=0.5)
    light_point(-1.6, 0, zc, P.energy_rgb, power=60, radius=0.3)


# ------------------------------------------------------------ avant-poste : chantier naval et bouclier planétaire
def b_naval(P):
    t = P.tier
    z = plate(P, 4)
    box(0, 0, z, 3.2, 3.2, 0.1, P.ground, bevel=0.03)
    for x in (-1.3, 1.3):
        for y in (-1.3, 1.3):
            box(x, y, z, 0.18, 0.18, 1.5 + t * 0.15, P.accent, bevel=0.02)
    for y in (-1.3, 1.3):
        box(0, y, z + 1.45 + t * 0.15, 2.8, 0.16, 0.14, P.accent, bevel=0.02)
    box(0.2, 0, z + 1.45 + t * 0.15, 0.3, 2.7, 0.12, P.dark, bevel=0.02)
    # carcasse de croiseur en construction
    hull = P.armor
    box(0, 0, z + 0.35, 2.0, 0.7, 0.35, hull, bevel=0.1)
    box(0.95, 0, z + 0.35, 0.5, 0.5, 0.3, hull, bevel=0.1).rotation_euler[2] = math.pi / 4
    for k in range(5 + t):
        box(-0.9 + k * 0.32, 0, z + 0.7, 0.05, 0.75, 0.3, P.steel, bevel=0.01)
    for k in (-0.2, 0, 0.2):
        sphere(-1.05, k, z + 0.5, 0.08, P.energy)
    for x in (-0.5, 0.4):
        cyl(x, -0.9, z, 0.04, 1.2, P.steel, verts=8, bevel=0)
    sphere(0.2, 0, z + 1.3 + t * 0.15, 0.06, mat('weld', hexc('#ffe07a'), emit=hexc('#ffe07a'), estr=12))
    light_point(0.2, 0, z + 1.1, hexc('#ffe07a'), power=30, radius=0.1)


def b_shield(P):
    t = P.tier
    z = plate(P, 2)
    cyl(0, 0, z, 0.7, 0.2, P.dark, verts=8, bevel=0.04)
    z += 0.2
    cyl(0, 0, z, 0.45, 0.35, P.armor, verts=40, bevel=0.04)
    torus(0, 0, z + 0.2, 0.46, 0.03, P.trim)
    cyl(0, 0, z + 0.35, 0.08, 1.0 + t * 0.15, P.steel, verts=12)
    for k in range(3):
        torus(0, 0, z + 0.6 + k * 0.25, 0.22 - k * 0.04, 0.025, P.trim)
    zt = z + 1.35 + t * 0.15
    sphere(0, 0, zt, 0.14, P.energy)
    hexm = mat('hexdome', P.energy_rgb, rough=0.1, alpha=0.18, emit=P.energy_rgb, estr=0.8)
    o = ico(0, 0, z - 0.2, 0.95, hexm, sz=0.9, sub=2)
    w = o.modifiers.new('w', 'WIREFRAME')
    w.thickness = 0.02
    w.use_replace = False
    light_point(0, 0, zt, P.energy_rgb, power=50, radius=0.2)


# ------------------------------------------------------------ badges de ligue, coffre, fioles
LEAGUES = [('bronze', '#c77a3a', '#ffb070'), ('argent', '#b8c4d4', '#ffffff'), ('or', '#ffc83a', '#fff2a8'),
           ('cristal', '#c75bff', '#ffb0ff'), ('nova', '#3fd6ff', '#ffffff')]


def badge(i):
    from mathutils import Vector
    name, c, g = LEAGUES[i]
    metal = mat('bm', hexc(c), metal=0.95, rough=0.22)
    dark = mat('bd', tuple(x * 0.35 for x in hexc(c)), metal=0.8, rough=0.4)
    gem = mat('bg', hexc(g), rough=0.05, trans=0.3, emit=hexc(g), estr=1.2 + i * 0.3, coat=1)
    root = bpy.data.objects.new('root', None)
    bpy.context.scene.collection.objects.link(root)
    parts = [cyl(0, 0, -0.08, 0.5, 0.16, metal, verts=6, bevel=0.03),
             cyl(0, 0, 0.0, 0.4, 0.1, dark, verts=6, bevel=0.02),
             ico(0, 0, 0.12, 0.2 + i * 0.02, gem, sz=0.7, sub=1)]
    for k in range(i + 1):
        a = math.pi / 2 + (k - i / 2) * 0.42
        parts.append(sphere(math.cos(a) * 0.62, math.sin(a) * 0.62, 0.0, 0.06, gem))
    for k in range(6):
        a = k / 6 * TAU
        parts.append(cone(math.cos(a) * 0.5, math.sin(a) * 0.5, -0.05, 0.08, 0, 0.1, metal, verts=4))
    for o in parts:
        o.parent = root
    cam = bpy.context.scene.camera
    d = cam.matrix_world.to_3x3() @ Vector((0, 0, 1))
    root.rotation_mode = 'QUATERNION'
    root.rotation_quaternion = d.to_track_quat('Z', 'Y')
    root.location = (0, 0, 0.6)
    bpy.context.view_layer.update()


def chest(open_):
    wood = mat('cw', hexc('#3a4a7a'), metal=0.5, rough=0.35, coat=0.5)
    gold = mat('cg', hexc('#ffc83a'), metal=0.95, rough=0.25)
    box(0, 0, 0, 0.9, 0.6, 0.45, wood, bevel=0.06)
    for x in (-0.3, 0.3):
        box(x, 0, 0, 0.08, 0.62, 0.47, gold, bevel=0.01)
    lid = box(0, 0, 0.45, 0.9, 0.6, 0.18, wood, bevel=0.06)
    if open_:
        bpy.data.objects.remove(lid, do_unlink=True)
        box(0, 0.39, 0.42, 0.9, 0.18, 0.6, wood, bevel=0.06)
        glow = mat('cglow', hexc('#ffe07a'), emit=hexc('#ffe07a'), estr=8)
        for k in range(7):
            shard((k % 3 - 1) * 0.18, (k // 3 - 1) * 0.12, 0.35, 0.06, 0.3, M.Pal(0).crystal if k % 2 else glow,
                  tilt=(0.2 * (k % 3 - 1), 0.2))
        light_point(0, 0, 0.7, hexc('#ffe07a'), power=40, radius=0.2)
    else:
        box(0.46, 0, 0.35, 0.04, 0.16, 0.18, gold, bevel=0.01)


def vial(color):
    glass = mat('vg', (0.85, 0.92, 1.0), rough=0.03, trans=0.95, alpha=0.4, coat=1)
    liq = mat('vl', hexc(color), rough=0.05, trans=0.3, emit=hexc(color), estr=2.5)
    sphere(0, 0, 0.35, 0.33, glass)
    sphere(0, 0, 0.32, 0.29, liq, sz=0.85)
    cyl(0, 0, 0.6, 0.1, 0.25, glass, verts=24, bevel=0)
    cyl(0, 0, 0.82, 0.12, 0.1, mat('cork', hexc('#8a5a3a'), rough=0.8), verts=24)
