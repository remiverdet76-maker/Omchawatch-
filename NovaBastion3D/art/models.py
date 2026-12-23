"""Modèles 3D procéduraux des bâtiments et unités de Nova Bastion.

Faces visibles par la caméra : +X (avant-droit) et -Y (avant-gauche).
"""
import math
from lib import *

TAU = math.tau
PH = 0.0  # phase d'animation (0..1)


def set_phase(v):
    global PH
    PH = v


class Pal:
    """Palette selon le palier visuel (0..3) et le camp."""
    PLAYER = [
        dict(armor='#c3ccd8', dark='#3a4456', trim='#3fd6ff', energy='#46eaff', accent='#2a6dff'),
        dict(armor='#eef2f7', dark='#2c3850', trim='#1ff0ff', energy='#46eaff', accent='#2f7bff'),
        dict(armor='#f3efe6', dark='#33304a', trim='#ffc83a', energy='#46eaff', accent='#e8a520'),
        dict(armor='#6f60b8', dark='#241d3a', trim='#d27bff', energy='#c76bff', accent='#ffd25a'),
    ]
    ENEMY = [
        dict(armor='#878b93', dark='#2a2427', trim='#ff4a3a', energy='#ff6a3d', accent='#c23a2a'),
        dict(armor='#a06a50', dark='#2a1e1c', trim='#ff7a2a', energy='#ff8a3d', accent='#d2541e'),
        dict(armor='#666a75', dark='#18161c', trim='#ff3a5a', energy='#ff5a3d', accent='#e0b040'),
        dict(armor='#5a2a3a', dark='#160c12', trim='#ff2f6f', energy='#ff3f5f', accent='#ff9a3a'),
    ]

    def __init__(self, tier, enemy=False):
        d = (self.ENEMY if enemy else self.PLAYER)[tier]
        self.tier = tier
        self.enemy = enemy
        self.armor = mat('armor', hexc(d['armor']), metal=0.25, rough=0.36, coat=0.5)
        self.armor2 = mat('armor2', tuple(c * 0.72 for c in hexc(d['armor'])), metal=0.3, rough=0.4, coat=0.3)
        self.dark = mat('dark', hexc(d['dark']), metal=0.75, rough=0.42)
        self.steel = mat('steel', hexc('#9aa4b2'), metal=0.9, rough=0.3)
        self.accent = mat('accent', hexc(d['accent']), metal=0.6, rough=0.3, coat=0.4)
        self.trim = mat('trim', hexc(d['trim']), rough=0.3, emit=hexc(d['trim']), estr=2.2)
        self.energy = mat('energy', hexc(d['energy']), rough=0.1, emit=hexc(d['energy']), estr=3.5)
        self.glass = mat('glass', tuple(c*0.6 for c in hexc(d['energy'])), rough=0.08, trans=0.6, coat=1.0, alpha=0.75)
        self.trim_rgb = hexc(d['trim'])
        self.energy_rgb = hexc(d['energy'])
        self.crystal = mat('crystal', hexc('#ff4fd0'), rough=0.08, trans=0.55, emit=hexc('#ff4fd0'), estr=1.2 + 0.5 * math.sin(PH * TAU), coat=1)
        self.plasma = mat('plasma', hexc('#3fe4ff'), rough=0.05, trans=0.5, emit=hexc('#3fe4ff'), estr=2, coat=1)
        self.ground = mat('pad', hexc('#2a3042' if not enemy else '#3a2a28'), metal=0.4, rough=0.6)


def plate(P, s, h=0.14):
    box(0, 0, 0, s - 0.12, s - 0.12, h, P.dark, bevel=0.05)
    box(0, 0, h, s - 0.28, s - 0.28, 0.05, P.ground, bevel=0.02)
    # liserés lumineux avant
    for sx, sy, w, d in ((s / 2 - 0.1, 0, 0.03, s - 0.5), (0, -(s / 2 - 0.1), s - 0.5, 0.03)):
        box(sx, sy, h * 0.45, w, d, 0.035, P.trim, bevel=0)
    return h + 0.05


def strips(P, x, y, z, sx, sy, n=2, gap=0.12, front_only=True):
    """Fenêtres lumineuses sur les faces avant d'un bloc centré en (x, y) de taille sx, sy."""
    for i in range(n):
        zz = z + i * gap
        box(x + sx / 2 + 0.005, y, zz, 0.02, sy * 0.7, 0.04, P.trim, bevel=0)
        box(x, y - sy / 2 - 0.005, zz, sx * 0.7, 0.02, 0.04, P.trim, bevel=0)


def pylon(P, x, y, z, h):
    box(x, y, z, 0.2, 0.2, h, P.armor2, bevel=0.03)
    box(x, y, z + h, 0.24, 0.24, 0.06, P.dark, bevel=0.015)
    sphere(x, y, z + h + 0.12, 0.07, P.trim)


# ============================================================ BÂTIMENTS
def b_core(P):
    t = P.tier
    z = plate(P, 4)
    cyl(0, 0, z, 1.78, 0.3, P.dark, verts=8, bevel=0.05).rotation_euler[2] = math.pi / 8
    z += 0.3
    box(0, 0, z, 2.6, 2.6, 0.62, P.armor, bevel=0.09)
    strips(P, 0, 0, z + 0.2, 2.6, 2.6, n=2, gap=0.18)
    # porte avant
    box(1.31, 0, z, 0.06, 0.7, 0.46, P.dark, bevel=0.02)
    box(1.33, 0, z + 0.05, 0.03, 0.5, 0.32, P.energy, bevel=0)
    for px, py in ((1.45, 1.45), (-1.45, 1.45), (1.45, -1.45), (-1.45, -1.45)):
        pylon(P, px, py, z - 0.3, 0.75 + t * 0.18)
    z += 0.62
    box(0, 0, z, 1.9, 1.9, 0.14, P.dark, bevel=0.04)
    z += 0.14
    cyl(0, 0, z, 0.92, 0.62 + t * 0.12, P.armor, verts=48, bevel=0.06)
    torus(0, 0, z + 0.32, 0.93, 0.045, P.trim)
    if t >= 1:
        for i in range(6):
            a = i / 6 * TAU + 0.3
            box(math.cos(a) * 0.95, math.sin(a) * 0.95, z, 0.16, 0.16, 0.5 + t * 0.1, P.accent, bevel=0.03, rot=a)
    z += 0.62 + t * 0.12
    cyl(0, 0, z, 0.62, 0.12, P.dark, verts=48)
    z += 0.12
    sphere(0, 0, z + 0.1, 0.52, P.glass, sz=0.95)
    sphere(0, 0, z + 0.12, 0.27, P.energy)
    torus(0, 0, z + 0.2, 0.7, 0.03, P.trim, rot=(math.radians(18), math.radians(-10), PH * TAU))
    if t >= 2:
        torus(0, 0, z + 0.22, 0.82, 0.025, P.accent, rot=(math.radians(-25), math.radians(30), -PH * TAU))
    if t >= 1:
        for sx in (-1, 1):
            cyl(sx * 0.5, sx * 0.5, z, 0.04, 0.9 + t * 0.15, P.steel, verts=12, bevel=0)
            sphere(sx * 0.5, sx * 0.5, z + 0.92 + t * 0.15, 0.06, P.trim)
    light_point(0, 0, z + 0.15, P.energy_rgb, power=60 + t * 20, radius=0.3)


def b_mine(P):
    t = P.tier
    z = plate(P, 3)
    # gisement de cristaux (arrière-gauche)
    cx, cy = 0.45, -0.45
    ico(cx, cy, z - 0.02, 0.7, mat('rock', hexc('#5a5068'), rough=0.85), sz=0.4, sub=2)
    import random
    random.seed(7 + t)
    for k in range(9 + t * 2):
        a = k * 2.4
        rr = 0.0 if k == 0 else 0.18 + (k % 3) * 0.14
        h = (1.15 + t * 0.15) if k == 0 else 0.35 + random.random() * 0.55
        shard(cx + math.cos(a) * rr, cy + math.sin(a) * rr, z - 0.02, 0.09 + h * 0.12, h, P.crystal,
              tilt=(math.sin(a) * 0.45 * (rr > 0), -math.cos(a) * 0.45 * (rr > 0)))
    light_point(cx, cy, z + 0.6, hexc('#ff4fd0'), power=40, radius=0.3)
    # foreuse
    bx, by = -0.5, 0.45
    box(bx, by, z, 1.2, 1.1, 0.35, P.armor, bevel=0.06)
    strips(P, bx, by, z + 0.14, 1.2, 1.1, n=1)
    h = 1.55 + t * 0.2
    for ox, oy in ((-0.25, -0.25), (0.25, -0.25), (-0.25, 0.25), (0.25, 0.25)):
        box(bx + ox, by + oy, z + 0.35, 0.07, 0.07, h, P.steel, bevel=0.01)
    for k in range(3):
        zz = z + 0.35 + (k + 1) * h / 3.2
        box(bx, by, zz, 0.6, 0.6, 0.05, P.dark, bevel=0.01)
    box(bx, by, z + 0.35 + h, 0.7, 0.7, 0.22, P.accent, bevel=0.05, rot=PH * math.pi / 2)
    sphere(bx, by, z + 0.35 + h + 0.32, 0.09, P.trim)
    cyl(bx, by, z + 0.35, 0.12, h, P.armor2, verts=16)
    # bras de transfert vers les cristaux
    o = box((bx + cx) / 2, (by + cy) / 2, z + 0.7, 0.12, 1.4, 0.12, P.dark, bevel=0.02)
    o.rotation_euler = (math.radians(20), 0, math.atan2(-(cx - bx), cy - by))


def b_reactor(P):
    t = P.tier
    z = plate(P, 3)
    for ox, oy in ((-0.85, 0.85), (0.85, 0.85), (-0.85, -0.85)):
        cyl(ox, oy, z, 0.26, 0.9, P.armor2, verts=24)
        torus(ox, oy, z + 0.9, 0.22, 0.03, P.trim)
        cyl(ox, oy, z + 0.86, 0.18, 0.06, P.energy, verts=24, bevel=0)
    h = 1.0 + t * 0.12
    cyl(0, 0, z, 0.95, 0.22, P.dark, verts=48)
    cyl(0, 0, z + 0.22, 0.82, h, P.armor, verts=48, bevel=0.05)
    for k in range(2):
        torus(0, 0, z + 0.45 + k * 0.4, 0.83, 0.04, P.trim)
    ring_of(8, 0.84, lambda x, y, zz, a: box(x, y, z + 0.22, 0.1, 0.1, h, P.dark, bevel=0.02, rot=a), phase=0.2 + PH * TAU / 8)
    zt = z + 0.22 + h
    cyl(0, 0, zt, 0.7, 0.1, P.dark, verts=48)
    sphere(0, 0, zt + 0.1, 0.62, P.glass, sz=0.75)
    sphere(0, 0, zt + 0.18, 0.36 * (1 + 0.1 * math.sin(PH * TAU)), P.plasma)
    sphere(0, 0, zt + 0.18, 0.18 * (1 + 0.25 * math.sin(PH * TAU)), P.energy)
    light_point(0, 0, zt + 0.25, hexc('#3fe4ff'), power=70, radius=0.3)
    # tuyaux
    for a in (0.6, 2.2):
        o = cyl(math.cos(a) * 1.05, math.sin(a) * 1.05, z, 0.06, 0.8, P.steel, verts=12, bevel=0)


def b_silo(P):
    t = P.tier
    z = plate(P, 3)
    h = 1.15 + t * 0.12
    cyl(0, 0, z, 1.08, 0.18, P.dark, verts=48)
    cyl(0, 0, z + 0.18, 0.98, h, P.armor, verts=48, bevel=0.05)
    ring_of(10, 0.99, lambda x, y, zz, a: box(x, y, z + 0.18, 0.08, 0.14, h, P.armor2, bevel=0.02, rot=a))
    torus(0, 0, z + 0.18 + h * 0.5, 1.0, 0.04, P.trim)
    zt = z + 0.18 + h
    cyl(0, 0, zt, 1.02, 0.1, P.dark, verts=48)
    for i in range(7):
        a = i * 0.9
        r = 0.15 + (i % 3) * 0.25
        shard(math.cos(a) * r, math.sin(a) * r, zt + 0.05, 0.12, 0.45 + (i % 2) * 0.25, P.crystal,
              tilt=(math.sin(a) * 0.3, math.cos(a) * 0.3))
    sphere(0, 0, zt + 0.08, 0.9, mat('silo_glass', hexc('#ffb6ef'), rough=0.05, trans=0.9, coat=1), sz=0.62)
    light_point(0, 0, zt + 0.3, hexc('#ff4fd0'), power=50, radius=0.3)


def b_tank(P):
    t = P.tier
    z = plate(P, 3)
    for ox, oy in ((0.55, 0.55), (-0.55, 0.55), (0.55, -0.55), (-0.55, -0.55)):
        box(ox, oy, z, 0.18, 0.18, 0.55, P.dark, bevel=0.03)
    cyl(0, 0, z, 0.5, 0.4, P.armor2, verts=32)
    r = 0.95 + t * 0.04
    zc = z + 0.5 + r
    sphere(0, 0, zc, r, P.armor)
    torus(0, 0, zc, r + 0.02, 0.06, P.dark)
    torus(0, 0, zc, r + 0.03, 0.025, P.trim)
    # hublot de niveau (avant)
    o = cyl(r * 0.72, -r * 0.62, zc - 0.05, 0.22, 0.08, P.plasma, verts=24, bevel=0)
    o.rotation_euler = (math.radians(90), 0, math.radians(45 + 90))
    cyl(0, 0, zc + r - 0.05, 0.2, 0.15, P.dark, verts=24)
    sphere(0, 0, zc + r + 0.14, 0.08, P.trim)
    light_point(r * 0.9, -r * 0.9, zc, hexc('#3fe4ff'), power=25, radius=0.2)


def b_hub(P):
    z = plate(P, 2)
    cyl(0, 0, z, 0.72, 0.06, P.dark, verts=48)
    torus(0, 0, z + 0.07, 0.62, 0.025, P.trim)
    torus(0, 0, z + 0.07, 0.38, 0.02, P.trim)
    for i in range(4):
        a = i / 4 * TAU + math.pi / 4
        cyl(math.cos(a) * 0.82, math.sin(a) * 0.82, z, 0.07, 0.12, P.dark, verts=12)
        sphere(math.cos(a) * 0.82, math.sin(a) * 0.82, z + 0.15, 0.05, P.trim)
    box(-0.75, 0.75, z, 0.32, 0.32, 0.45, P.armor, bevel=0.04)
    sphere(-0.75, 0.75, z + 0.55, 0.06, P.trim)


def b_yard(P):
    t = P.tier
    z = plate(P, 3)
    bx, by = -0.1, 0.1
    box(bx, by, z, 2.0, 1.6, 0.95 + t * 0.08, P.armor, bevel=0.08)
    h = 0.95 + t * 0.08
    # toit arrondi
    o = cyl(bx, by, z + h - 0.35, 0.85, 1.95, P.armor2, verts=40, bevel=0.03)
    o.rotation_euler = (0, math.radians(90), 0)
    o.scale = (0.7, 1, 1)
    # grande porte face +X
    box(bx + 1.0, by, z, 0.05, 1.1, 0.8, P.dark, bevel=0.02)
    for k in range(4):
        box(bx + 1.03, by, z + 0.12 + k * 0.17, 0.02, 1.0, 0.03, P.trim, bevel=0)
    strips(P, bx, by, z + 0.45, 2.0, 1.6, n=1)
    # grue
    gx, gy = 0.95, -0.95
    box(gx, gy, z, 0.18, 0.18, 2.0 + t * 0.2, P.accent, bevel=0.02)
    o = box(gx - 0.55, gy + 0.55, z + 1.95 + t * 0.2, 1.4, 0.1, 0.1, P.accent, bevel=0.02)
    o.rotation_euler[2] = math.radians(-45)
    sphere(gx, gy, z + 2.1 + t * 0.2, 0.06, mat('red', hexc('#ff3030'), emit=hexc('#ff3030'), estr=8))


def b_camp(P):
    z = plate(P, 3)
    cyl(0, 0, z, 1.25, 0.05, P.dark, verts=64)
    torus(0, 0, z + 0.05, 1.05, 0.025, P.trim)
    torus(0, 0, z + 0.05, 0.6, 0.02, P.trim)
    for i in range(8):
        a = i / 8 * TAU
        cyl(math.cos(a) * 1.28, math.sin(a) * 1.28, z, 0.05, 0.1, P.dark, verts=10)
        sphere(math.cos(a) * 1.28, math.sin(a) * 1.28, z + 0.12, 0.045, P.trim)
    # tentes / modules d'habitation
    for (x, y) in ((-0.95, 0.95), (0.95, 0.95), (-0.95, -0.95)):
        box(x, y, z, 0.5, 0.5, 0.32, P.armor, bevel=0.06)
        box(x, y, z + 0.32, 0.38, 0.38, 0.08, P.dark, bevel=0.02)
    box(1.05, -1.05, z, 0.16, 0.16, 1.1, P.steel, bevel=0.01)
    o = box(1.05 + 0.18, -1.05 - 0.02, z + 0.85, 0.36, 0.02, 0.24, P.trim, bevel=0)


def b_lab(P):
    t = P.tier
    z = plate(P, 3)
    cyl(0, 0, z, 1.15, 0.35, P.armor, verts=8, bevel=0.06).rotation_euler[2] = math.pi / 8
    torus(0, 0, z + 0.2, 1.09, 0.03, P.trim)
    z += 0.35
    sphere(0, 0, z, 0.95, mat('labglass', hexc('#7ff7ff'), rough=0.03, trans=0.92, coat=1), sz=0.95)
    cyl(0, 0, z, 0.25, 0.45, P.dark, verts=24)
    sphere(0, 0, z + 0.55, 0.16, P.energy)
    for k in range(3):
        torus(0, 0, z + 0.55, 0.38, 0.018, P.trim, rot=(math.radians(70), 0, k * 2 * math.pi / 3 + PH * 2 * math.pi / 3))
    light_point(0, 0, z + 0.55, P.energy_rgb, power=45, radius=0.2)
    box(-0.9, 0.9, z - 0.35, 0.3, 0.3, 0.9 + t * 0.15, P.armor2, bevel=0.03)
    o = cyl(-0.9, 0.9, z + 0.6 + t * 0.15, 0.3, 0.05, P.steel, verts=24, bevel=0)
    o.rotation_euler = (math.radians(35), 0, math.radians(-45))


def turret_base(P, s, h):
    z = plate(P, s)
    cyl(0, 0, z, 0.62 if s == 2 else 0.95, 0.22, P.dark, verts=8 if s == 3 else 40, bevel=0.04)
    z += 0.22
    cyl(0, 0, z, 0.42 if s == 2 else 0.7, h, P.armor, verts=40, bevel=0.04)
    torus(0, 0, z + h * 0.5, 0.43 if s == 2 else 0.71, 0.025, P.trim)
    return z + h


def b_laser(P, part='all', ang=0.0):
    t = P.tier
    zt = 0.19 + 0.22 + 0.3 + t * 0.05
    if part in ('all', 'base'):
        turret_base(P, 2, 0.3 + t * 0.05)
    if part in ('all', 'head'):
        sphere(0, 0, zt + 0.25, 0.33, P.armor)
        cyl(0, 0, zt, 0.22, 0.12, P.dark, verts=24)
        for side in (-1, 1):
            ox, oy = -math.sin(ang) * 0.14 * side, math.cos(ang) * 0.14 * side
            o = cyl(ox + math.cos(ang) * 0.45, oy + math.sin(ang) * 0.45, zt + 0.25, 0.055, 0.7, P.dark, verts=16, bevel=0)
            o.location.z = zt + 0.25
            o.rotation_euler = (0, math.radians(90), ang)
            sphere(ox + math.cos(ang) * 0.82, oy + math.sin(ang) * 0.82, zt + 0.25, 0.06, P.trim)
        sphere(math.cos(ang) * 0.26, math.sin(ang) * 0.26, zt + 0.32, 0.09, P.energy)
    return zt + 0.25


def b_cannon(P, part='all', ang=0.0):
    t = P.tier
    zt = 0.19 + 0.22 + 0.25
    if part in ('all', 'base'):
        turret_base(P, 3, 0.25)
    if part in ('all', 'head'):
        cyl(0, 0, zt, 0.55, 0.14, P.dark, verts=40)
        sphere(0, 0, zt + 0.42, 0.55, P.armor, sz=0.85)
        torus(0, 0, zt + 0.3, 0.55, 0.04, P.trim)
        L = 0.95
        o = cyl(math.cos(ang) * (0.3 + L / 2), math.sin(ang) * (0.3 + L / 2), 0, 0.17 + t * 0.01, L, P.dark, verts=24)
        o.location.z = zt + 0.45
        o.rotation_euler = (0, math.radians(90), ang)
        for k in (0.55, 0.95):
            o = torus(math.cos(ang) * (0.3 + k), math.sin(ang) * (0.3 + k), zt + 0.45, 0.19, 0.035, P.accent,
                      rot=(0, math.radians(90), ang))
        sphere(math.cos(ang) * (1.27), math.sin(ang) * 1.27, zt + 0.45, 0.13, mat('ion', hexc('#7aa8ff'),
               emit=hexc('#7aa8ff'), estr=10))
    return zt + 0.45


def b_missile(P):
    t = P.tier
    z = plate(P, 3)
    box(0, 0, z, 2.2, 2.2, 0.25, P.dark, bevel=0.05)
    z += 0.25
    box(0, 0, z, 1.7, 1.7, 0.55, P.armor, bevel=0.08)
    strips(P, 0, 0, z + 0.25, 1.7, 1.7, n=1)
    z += 0.55
    box(0, 0, z, 1.5, 1.5, 0.08, P.dark, bevel=0.02)
    z += 0.08
    for i in range(3):
        for j in range(3):
            x, y = (i - 1) * 0.42, (j - 1) * 0.42
            cyl(x, y, z, 0.13, 0.45, P.steel, verts=20, bevel=0.01)
            cone(x, y, z + 0.45, 0.13, 0, 0.24, mat('mtip', hexc('#ff4a3a' if P.enemy else '#ff5a4a'), rough=0.3, coat=0.6))
            torus(x, y, z + 0.1, 0.14, 0.02, P.trim)


def b_arc(P):
    t = P.tier
    z = plate(P, 2)
    cyl(0, 0, z, 0.6, 0.2, P.dark, verts=6, bevel=0.04)
    z += 0.2
    cyl(0, 0, z, 0.08, 1.7 + t * 0.12, P.steel, verts=16)
    copper = mat('copper', hexc('#e08a3a'), metal=1.0, rough=0.28)
    n = 7 + t
    for k in range(n):
        r = 0.36 - k * 0.025
        torus(0, 0, z + 0.2 + k * 0.2, r, 0.05, copper)
    zt = z + 1.7 + t * 0.12
    sphere(0, 0, zt + 0.12, 0.27, P.armor)
    sphere(0, 0, zt + 0.12, 0.16, P.energy)
    torus(0, 0, zt + 0.12, 0.32, 0.03, P.trim, rot=(math.radians(90), 0, math.radians(45)))
    for a in (0, 2.1, 4.2):
        box(math.cos(a) * 0.45, math.sin(a) * 0.45, z - 0.2, 0.12, 0.12, 0.5, P.armor2, bevel=0.02, rot=a)
    light_point(0, 0, zt + 0.12, P.energy_rgb, power=60, radius=0.2)


def b_wall_post(P):
    t = P.tier
    h = 0.62 + t * 0.06
    box(0, 0, 0, 0.42, 0.42, 0.12, P.dark, bevel=0.03)
    box(0, 0, 0.12, 0.3, 0.3, h, P.armor, bevel=0.05)
    box(0, 0, 0.12 + h, 0.36, 0.36, 0.08, P.dark, bevel=0.02)
    sphere(0, 0, 0.12 + h + 0.14, 0.07, P.trim)
    return h


def b_wall_seg(P, axis):
    """Barrière d'énergie vers la case voisine (+X ou -Y en Blender)."""
    t = P.tier
    h = 0.62 + t * 0.06
    dx, dy = (1, 0) if axis == 'x' else (0, -1)
    L = 0.7
    cxm, cym = dx * 0.5, dy * 0.5
    sx, sy = (L, 0.08) if axis == 'x' else (0.08, L)
    box(cxm, cym, 0.0, sx, sy, 0.1, P.dark, bevel=0.02)
    box(cxm, cym, 0.1, sx, sy * 0.6, h * 0.9, mat('field', P.energy_rgb, rough=0.1, alpha=0.35,
                                                       emit=P.energy_rgb, estr=1.6), bevel=0)
    for zz in (0.18, 0.1 + h * 0.9):
        box(cxm, cym, zz, sx, sy * 0.9, 0.04, P.trim, bevel=0)


def b_rock(P=None):
    rockm = mat('rockm', hexc('#6c6578'), rough=0.9)
    rockd = mat('rockd', hexc('#4a4452'), rough=0.95)
    ico(-0.35, 0.25, 0.0, 0.62, rockm, sz=0.75, sub=2)
    ico(0.45, -0.2, 0.0, 0.45, rockd, sz=0.8, sub=2)
    ico(0.1, -0.6, 0.0, 0.3, rockm, sz=0.7, sub=1)
    eth = mat('ether', hexc('#3fe89a'), rough=0.08, trans=0.5, emit=hexc('#3fe89a'), estr=3, coat=1)
    shard(-0.1, -0.05, 0.25, 0.08, 0.5, eth, tilt=(0.3, 0.2))
    shard(0.25, 0.1, 0.2, 0.06, 0.38, eth, tilt=(-0.2, 0.4))
    shard(-0.45, -0.2, 0.2, 0.05, 0.3, eth, tilt=(0.4, -0.3))


def b_rubble(s):
    import random
    random.seed(s * 31)
    dark = mat('scorch', hexc('#1c1618'), rough=0.95)
    deb = mat('debris', hexc('#4a4650'), metal=0.6, rough=0.5)
    ember = mat('ember', hexc('#ff6a1a'), emit=hexc('#ff6a1a'), estr=5)
    box(0, 0, 0, s * 0.85, s * 0.85, 0.05, dark, bevel=0.03)
    for i in range(int(6 * s)):
        x = (random.random() - 0.5) * s * 0.75; y = (random.random() - 0.5) * s * 0.75
        w = 0.08 + random.random() * 0.25
        o = box(x, y, 0.04, w, w * (0.5 + random.random()), 0.05 + random.random() * 0.2, deb, bevel=0.01)
        o.rotation_euler = (random.random() * 0.6, random.random() * 0.6, random.random() * 3)
    for i in range(int(3 * s)):
        sphere((random.random() - 0.5) * s * 0.6, (random.random() - 0.5) * s * 0.6, 0.05, 0.04, ember)


def b_scaffold(s):
    y = mat('scaf', hexc('#ffc94a'), metal=0.6, rough=0.4, emit=hexc('#ffb020'), estr=0.6)
    h = 0.6 + s * 0.35
    c = s / 2 - 0.15
    for x, yy in ((c, c), (-c, c), (c, -c), (-c, -c)):
        box(x, yy, 0, 0.06, 0.06, h, y, bevel=0)
    for z in (h * 0.5, h):
        for (x, yy, sx, sy) in ((0, c, 2 * c, 0.05), (0, -c, 2 * c, 0.05), (c, 0, 0.05, 2 * c), (-c, 0, 0.05, 2 * c)):
            box(x, yy, z - 0.03, sx, sy, 0.05, y, bevel=0)


BUILD = dict(core=b_core, mine=b_mine, reactor=b_reactor, silo=b_silo, tank=b_tank, hub=b_hub, yard=b_yard,
             camp=b_camp, lab=b_lab, missile=b_missile, arc=b_arc)
SIZE = dict(core=4, mine=3, reactor=3, silo=3, tank=3, hub=2, yard=3, camp=3, lab=3, laser=2, cannon=3,
            missile=3, arc=2, wall=1, rock=2)


# ============================================================ UNITÉS (camp joueur)
TEAM = dict(body='#2a9fd8', dark='#1b2a44', light='#e8f6ff', glow='#46eaff')
PIRATE = dict(body='#c8382a', dark='#2a1414', light='#f0d8c8', glow='#ff7a2a')


def umats(team=None):
    TEAM = team or globals()['TEAM']
    return dict(body=mat('ubody', hexc(TEAM['body']), metal=0.3, rough=0.35, coat=0.6),
                dark=mat('udark', hexc(TEAM['dark']), metal=0.6, rough=0.45),
                light=mat('ulight', hexc(TEAM['light']), metal=0.1, rough=0.3, coat=0.6),
                glow=mat('uglow', hexc(TEAM['glow']), emit=hexc(TEAM['glow']), estr=10),
                gold=mat('ugold', hexc('#ffc83a'), metal=0.9, rough=0.3))


def _limb(x, y, z0, z1, r, m, dx=0.0):
    h = z1 - z0
    o = cyl(x, y, z0, r, h, m, verts=12, bevel=0)
    o.rotation_euler = (0, dx, 0)
    return o


def u_marine(M, phase):
    s = math.sin(phase * TAU) * 0.35
    # jambes (marche le long de +X)
    for side, sw in ((-1, s), (1, -s)):
        o = cyl(0, side * 0.06, 0.0, 0.045, 0.2, M['dark'], verts=12, bevel=0)
        o.location = (sw * 0.12, side * 0.06, 0.1); o.rotation_euler = (0, sw, 0)
    box(0, 0, 0.18, 0.2, 0.22, 0.2, M['body'], bevel=0.04)
    box(0, 0, 0.36, 0.16, 0.18, 0.05, M['dark'], bevel=0.01)
    sphere(0.0, 0, 0.47, 0.1, M['light'])
    box(0.08, 0, 0.45, 0.05, 0.14, 0.04, M['glow'], bevel=0.01)
    box(-0.11, 0, 0.22, 0.08, 0.16, 0.16, M['dark'], bevel=0.02)
    o = box(0.17, 0.1, 0.29, 0.32, 0.05, 0.05, M['dark'], bevel=0.01)
    sphere(0.33, 0.1, 0.31, 0.025, M['glow'])


def u_looter(M, phase):
    box(0, 0, 0.12, 0.5, 0.22, 0.1, M['body'], bevel=0.05)
    box(0.18, 0, 0.2, 0.12, 0.18, 0.04, M['glow'], bevel=0.01)
    sphere(-0.05, 0, 0.32, 0.09, M['light'])
    box(-0.05, 0, 0.18, 0.12, 0.14, 0.12, M['dark'], bevel=0.02)
    box(-0.26, 0, 0.16, 0.14, 0.2, 0.14, M['gold'], bevel=0.03)
    sphere(-0.3, 0, 0.12, 0.06, M['glow'])


def u_sapper(M, phase):
    sphere(0, 0, 0.25, 0.17, M['dark'])
    torus(0, 0, 0.25, 0.17, 0.03, M['gold'])
    sphere(0.05, -0.05, 0.38, 0.05, mat('ured', hexc('#ff3030'), emit=hexc('#ff3030'), estr=12))
    cyl(0, 0, 0.4, 0.012, 0.12, M['light'], verts=6, bevel=0)


def u_titan(M, phase):
    s = math.sin(phase * TAU) * 0.3
    for side, sw in ((-1, s), (1, -s)):
        box(sw * 0.12, side * 0.14, 0.0, 0.18, 0.12, 0.05, M['dark'], bevel=0.01)
        o = box(sw * 0.06, side * 0.14, 0.04, 0.1, 0.1, 0.36, M['dark'], bevel=0.02)
        o.rotation_euler = (0, sw * 0.6, 0)
    bob = abs(s) * 0.04
    box(0, 0, 0.38 + bob, 0.42, 0.46, 0.34, M['body'], bevel=0.06)
    box(0.2, 0, 0.5 + bob, 0.05, 0.26, 0.08, M['glow'], bevel=0.01)
    for side in (-1, 1):
        box(0, side * 0.3, 0.6 + bob, 0.22, 0.16, 0.16, M['light'], bevel=0.04)
        o = box(0.22, side * 0.3, 0.62 + bob, 0.38, 0.07, 0.07, M['dark'], bevel=0.01)
        sphere(0.41, side * 0.3, 0.655 + bob, 0.035, M['glow'])


def u_fighter(M, phase):
    import bmesh
    me = bpy.data.meshes.new('wing'); o = bpy.data.objects.new('wing', me)
    bpy.context.scene.collection.objects.link(o)
    bm = bmesh.new()
    pts = [(0.45, 0, 0), (-0.3, 0.32, 0), (-0.18, 0, 0), (-0.3, -0.32, 0)]
    vs = [bm.verts.new(p) for p in pts]
    bm.faces.new(vs)
    bmesh.ops.extrude_face_region(bm, geom=bm.faces[:])
    for v in bm.verts[4:]:
        v.co.z += 0.05
    bm.to_mesh(me); bm.free()
    o.location.z = 0.0
    o.data.materials.append(M['body'])
    b = o.modifiers.new('b', 'BEVEL'); b.width = 0.015; b.segments = 2
    sphere(0.1, 0, 0.06, 0.1, M['light'], sz=0.6)
    cyl(-0.05, 0, 0.0, 0.08, 0.08, M['dark'], verts=16)
    sphere(-0.22, 0, 0.03, 0.06, M['glow'])


def u_cruiser(M, phase):
    box(0, 0, 0, 1.2, 0.42, 0.18, M['body'], bevel=0.06)
    box(0.55, 0, 0, 0.3, 0.3, 0.14, M['body'], bevel=0.06).rotation_euler[2] = math.pi / 4
    box(-0.1, 0, 0.18, 0.5, 0.26, 0.14, M['light'], bevel=0.04)
    box(0.12, 0, 0.32, 0.12, 0.2, 0.05, M['glow'], bevel=0.01)
    for side in (-1, 1):
        box(-0.1, side * 0.32, 0.02, 0.7, 0.12, 0.1, M['dark'], bevel=0.03)
        cyl(0.25, side * 0.18, 0.18, 0.05, 0.08, M['dark'], verts=12)
    for k in (-0.14, 0, 0.14):
        sphere(-0.62, k, 0.08, 0.07, M['glow'])
    for i in range(4):
        sphere(-0.4 + i * 0.22, 0.215, 0.1, 0.025, M['gold'])


UNITS = dict(marine=(u_marine, 4, 0.0), looter=(u_looter, 1, 0.0), sapper=(u_sapper, 1, 0.0),
             titan=(u_titan, 4, 0.0), fighter=(u_fighter, 1, 0.0), cruiser=(u_cruiser, 1, 0.0))


def u_drone():
    M = umats()
    y = mat('dy', hexc('#ffc83a'), metal=0.5, rough=0.3, coat=0.6)
    box(0, 0, 0, 0.22, 0.22, 0.1, y, bevel=0.04)
    sphere(0.08, -0.08, 0.05, 0.05, M['dark'])
    for a in range(4):
        ang = a / 4 * TAU + math.pi / 4
        box(math.cos(ang) * 0.17, math.sin(ang) * 0.17, 0.05, 0.22, 0.04, 0.03, M['dark'], bevel=0, rot=ang)
        cyl(math.cos(ang) * 0.27, math.sin(ang) * 0.27, 0.08, 0.1, 0.01,
            mat('rotor', (0.85, 0.9, 1.0), alpha=0.35), verts=20, bevel=0)
    sphere(0, 0, -0.02, 0.04, M['glow'])


# ============================================================ SOL DE L'ASTÉROÏDE
def noise_mat(name, c1, c2, scale=3.0, rough=0.85, metal=0.0, bump=0.3):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes['Principled BSDF']
    p.inputs['Roughness'].default_value = rough
    p.inputs['Metallic'].default_value = metal
    tc = nt.nodes.new('ShaderNodeTexCoord')
    nz = nt.nodes.new('ShaderNodeTexNoise')
    nz.inputs['Scale'].default_value = scale
    nz.inputs['Detail'].default_value = 8
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[0].color = (*c1, 1)
    ramp.color_ramp.elements[1].position = 0.7
    ramp.color_ramp.elements[1].color = (*c2, 1)
    nt.links.new(tc.outputs['Object'], nz.inputs['Vector'])
    nt.links.new(nz.outputs['Fac'], ramp.inputs['Fac'])
    nt.links.new(ramp.outputs['Color'], p.inputs['Base Color'])
    bp = nt.nodes.new('ShaderNodeBump')
    bp.inputs['Strength'].default_value = bump
    nt.links.new(nz.outputs['Fac'], bp.inputs['Height'])
    nt.links.new(bp.outputs['Normal'], p.inputs['Normal'])
    return m


def ground(theme, N=28, seed=5):
    import random
    random.seed(seed)
    home = theme in ('home', 'outpost')
    if theme == 'outpost':
        top = noise_mat('gtop', hexc('#3a5870'), hexc('#7aa0b8'), scale=0.35)
        side = noise_mat('gside', hexc('#2a3a50'), hexc('#5a7a94'), scale=0.8, bump=0.6)
        crater = mat('gcr', hexc('#2a4058'), rough=0.95)
        panel = mat('gpanel', hexc('#6a88a8'), metal=0.55, rough=0.4, coat=0.3)
        panel2 = mat('gpanel2', hexc('#5a7898'), metal=0.55, rough=0.45)
        glow = mat('gglow', hexc('#9ff0ff'), emit=hexc('#9ff0ff'), estr=3)
    elif home:
        top = noise_mat('gtop', hexc('#2e3350'), hexc('#4a4f6e'), scale=0.35)
        side = noise_mat('gside', hexc('#2a2438'), hexc('#4a4258'), scale=0.8, bump=0.6)
        crater = mat('gcr', hexc('#262a40'), rough=0.95)
        panel = mat('gpanel', hexc('#556086'), metal=0.55, rough=0.45, coat=0.25)
        panel2 = mat('gpanel2', hexc('#4a5478'), metal=0.55, rough=0.5)
        glow = mat('gglow', hexc('#5fd8ff'), emit=hexc('#5fd8ff'), estr=3)
    else:
        top = noise_mat('gtop', hexc('#4a2a2a'), hexc('#74463a'), scale=0.35)
        side = noise_mat('gside', hexc('#2a1616'), hexc('#4e2a24'), scale=0.8, bump=0.6)
        crater = mat('gcr', hexc('#341c1c'), rough=0.95)
        panel = mat('gpanel', hexc('#6a4a44'), metal=0.4, rough=0.6)
        panel2 = mat('gpanel2', hexc('#5e403a'), metal=0.4, rough=0.65)
        glow = mat('gglow', hexc('#ff7a3a'), emit=hexc('#ff7a3a'), estr=3)
    lava = mat('lava', hexc('#ff5a1a'), emit=hexc('#ff5a1a'), estr=4)
    h = N / 2
    box(0, 0, -0.5, N, N, 0.5, top, bevel=0.2)
    # falaises : roches empilées sur les deux flancs visibles
    for i in range(120):
        t = random.random() * (N + 1) - h - 0.5
        if random.random() < 0.5:
            x, y = h - 0.1 + random.random() * 0.25, t
        else:
            x, y = t, -h + 0.1 - random.random() * 0.25
        r = 0.35 + random.random() * 0.6
        ico(x, y, -0.55 - random.random() * 0.9, r, side, sz=0.9 + random.random() * 0.6, sub=2)
    for i in range(60):
        t = random.random() * (N + 1) - h - 0.5
        if random.random() < 0.5:
            x, y = h - 0.4, t
        else:
            x, y = t, -h + 0.4
        ico(x, y, -1.6 - random.random() * 0.8, 0.5 + random.random() * 0.5, side, sz=1.2, sub=2)
    # dalles de la zone construite
    for i in range(N):
        for j in range(N):
            x = i - h + 0.5; y = -(j - h + 0.5)
            inner = 3 <= i < N - 3 and 3 <= j < N - 3
            if inner and home and random.random() < 0.97:
                box(x, y, 0, 0.95, 0.95, 0.03, panel if (i + j) % 2 else panel2, bevel=0.02)
            elif inner and not home and random.random() < 0.55:
                box(x, y, 0, 0.95, 0.95, 0.02, panel if random.random() < 0.5 else panel2, bevel=0.03)
    # cratères et cailloux dans la bordure
    def border(x, y, m):
        return abs(x) > h - 3 - m or abs(y) > h - 3 - m
    for i in range(26):
        x = (random.random() - 0.5) * (N - 1.5); y = (random.random() - 0.5) * (N - 1.5)
        r = 0.3 + random.random() * 0.55
        if not border(x, y, -r) and home:
            continue
        cyl(x, y, -0.01, r, 0.02, crater, verts=32, bevel=0)
        o = torus(x, y, 0.0, r, r * 0.16, top)
        o.scale.z = 0.5
    for i in range(90):
        x = (random.random() - 0.5) * (N - 0.8); y = (random.random() - 0.5) * (N - 0.8)
        if not border(x, y, 0) and home:
            continue
        ico(x, y, 0.0, 0.05 + random.random() * 0.12, side, sz=0.7, sub=1)
    # balises lumineuses autour de la zone construite
    for k in range(3, N - 2, 2):
        for (x, y) in ((k - h, h - 2.8), (k - h, -h + 2.8), (h - 2.8, k - h), (-h + 2.8, k - h)):
            sphere(x, y, 0.04, 0.05, glow)
    if not home:
        for i in range(14):
            x = (random.random() - 0.5) * (N - 2); y = (random.random() - 0.5) * (N - 2)
            for k in range(5):
                box(x, y, -0.01, 0.5 + random.random() * 0.5, 0.05, 0.03, lava, bevel=0, rot=random.random() * 3)
                x += (random.random() - 0.5) * 1.2; y += (random.random() - 0.5) * 1.2


def icon(kind):
    if kind == 'cr':
        m = mat('ic', hexc('#ff4fd0'), rough=0.1, trans=0.3, emit=hexc('#ff4fd0'), estr=1.0, coat=1)
        shard(0, 0, 0, 0.32, 1.2, m)
        shard(0.3, -0.1, 0, 0.18, 0.7, m, tilt=(0.3, 0.4))
        shard(-0.25, 0.1, 0, 0.16, 0.6, m, tilt=(-0.3, -0.3))
    elif kind == 'pl':
        m = mat('ic', hexc('#3fe4ff'), rough=0.05, trans=0.3, emit=hexc('#3fe4ff'), estr=1.2, coat=1)
        sphere(0, 0, 0.45, 0.45, m)
        cone(0, 0, 0.7, 0.36, 0, 0.6, m)
    elif kind == 'et':
        m = mat('ic', hexc('#3fe89a'), rough=0.05, trans=0.3, emit=hexc('#3fe89a'), estr=1.0, coat=1)
        cone(0, 0, 0.5, 0.5, 0, 0.6, m, verts=6)
        o = cone(0, 0, 0.0, 0.0, 0.5, 0.5, m, verts=6)
