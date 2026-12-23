"""Décor autour de la base : le plateau de jeu (28 x 28 cases) devient une mesa posée au milieu d'un vaste paysage.

Repères (unités Blender = cases) : le plateau occupe |X|, |Y| <= 14.  À l'écran, u = X + Y va de gauche à droite
et v = X - Y du haut (loin) vers le bas (près de la caméra).  Le terrain couvre |u| <= U, |v| <= V : une fois
rendu, l'image est un rectangle qui remplit tout l'écran quel que soit le zoom.

Thèmes : 'home' (colonie, régolithe bleu-gris), 'battle' (monde pirate volcanique), 'outpost' (glace).
"""
import math, random
import bpy
from mathutils import Vector, noise
from lib import *
from lib import _add, _finish
import models as M

U, V = 62.0, 110.0
BASE = -2.7
STEP = 0.8


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def uv2xy(u, v):
    return (u + v) / 2.0, (u - v) / 2.0


# ---------------------------------------------------------------- relief
class Terrain:
    def __init__(self, theme, seed):
        self.theme = theme
        self.seed = seed
        self.craters = []
        self.flats = []      # zones aplanies pour les installations : (x, y, r)
        self.chans = []      # chenaux (lave / glace) : liste de polylignes [(x, y), ...]

    def plateau_dist(self, x, y):
        dx = max(abs(x) - 14.0, 0.0); dy = max(abs(y) - 14.0, 0.0)
        return math.hypot(dx, dy)

    def h(self, x, y):
        s = self.seed
        u = x + y; v = x - y
        d = self.plateau_dist(x, y)
        n = noise.fractal(Vector((x * 0.045, y * 0.045, s)), 0.7, 2.0, 5)
        z = BASE + 0.55 * n * smooth(3.0, 12.0, d)
        # petites ondulations proches
        z += 0.12 * noise.noise(Vector((x * 0.3, y * 0.3, s + 3)))
        # montagnes au loin (haut de l'écran) et collines sur les flancs
        far = smooth(50.0, 82.0, -v) * (1 - 0.75 * smooth(98.0, V, -v))
        if far > 0:
            r = noise.ridged_multi_fractal(Vector((x * 0.05, y * 0.05, s + 7)), 0.9, 2.1, 5, 1.0, 2.0)
            z += far * (3.5 + 4.5 * r + 3.0 * far)
        side = smooth(44.0, 60.0, abs(u)) * smooth(-30.0, 10.0, -v)
        if side > 0:
            z += side * (1.2 + 1.4 * noise.fractal(Vector((x * 0.08, y * 0.08, s + 11)), 0.8, 2.0, 4))
        near = smooth(70.0, 105.0, v)
        z += near * 1.2 * noise.fractal(Vector((x * 0.06, y * 0.06, s + 13)), 0.8, 2.0, 3)
        # cratères
        for (cx, cy, R, dep) in self.craters:
            r = math.hypot(x - cx, y - cy)
            if r < R * 1.8:
                if r < R:
                    z -= dep * (1 - (r / R) ** 2)
                z += dep * 0.55 * math.exp(-((r - R) / (0.32 * R)) ** 2)
        # chenaux
        for pl in self.chans:
            dmin = 1e9
            for (a, b) in zip(pl, pl[1:]):
                dmin = min(dmin, _seg_dist(x, y, a, b))
            if dmin < 2.2:
                z -= 0.55 * (1 - smooth(0.6, 2.2, dmin))
        # zones aplanies
        for (fx, fy, fr) in self.flats:
            k = smooth(fr, fr + 3.5, math.hypot(x - fx, y - fy))
            z = BASE + (z - BASE) * k
        # pied de la mesa : éboulis qui raccordent le plateau au sol
        if d < 3.2:
            z += (1 - smooth(0.0, 3.2, d)) * (0.9 + 0.4 * noise.noise(Vector((x * 0.7, y * 0.7, s + 5))))
        return z


def _seg_dist(x, y, a, b):
    ax, ay = a; bx, by = b
    dx, dy = bx - ax, by - ay
    L = dx * dx + dy * dy
    t = 0.0 if L == 0 else max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / L))
    return math.hypot(x - ax - t * dx, y - ay - t * dy)


def terrain_mat(name, c1, c2, cliff, top=None, scale=0.12):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes['Principled BSDF']
    p.inputs['Roughness'].default_value = 0.92
    tc = nt.nodes.new('ShaderNodeTexCoord')
    n1 = nt.nodes.new('ShaderNodeTexNoise'); n1.inputs['Scale'].default_value = scale; n1.inputs['Detail'].default_value = 6
    n2 = nt.nodes.new('ShaderNodeTexNoise'); n2.inputs['Scale'].default_value = 1.6; n2.inputs['Detail'].default_value = 8
    nt.links.new(tc.outputs['Object'], n1.inputs['Vector'])
    nt.links.new(tc.outputs['Object'], n2.inputs['Vector'])
    mix = nt.nodes.new('ShaderNodeMath'); mix.operation = 'MULTIPLY_ADD'
    nt.links.new(n1.outputs['Fac'], mix.inputs[0]); mix.inputs[1].default_value = 0.7
    mix2 = nt.nodes.new('ShaderNodeMath'); mix2.operation = 'MULTIPLY'
    nt.links.new(n2.outputs['Fac'], mix2.inputs[0]); mix2.inputs[1].default_value = 0.3
    nt.links.new(mix2.outputs[0], mix.inputs[2])
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = 0.38; ramp.color_ramp.elements[0].color = (*c1, 1)
    ramp.color_ramp.elements[1].position = 0.66; ramp.color_ramp.elements[1].color = (*c2, 1)
    nt.links.new(mix.outputs[0], ramp.inputs['Fac'])
    # pente -> roche
    geo = nt.nodes.new('ShaderNodeNewGeometry')
    sep = nt.nodes.new('ShaderNodeSeparateXYZ')
    nt.links.new(geo.outputs['Normal'], sep.inputs[0])
    mr = nt.nodes.new('ShaderNodeMapRange')
    mr.inputs['From Min'].default_value = 0.96; mr.inputs['From Max'].default_value = 0.8
    nt.links.new(sep.outputs['Z'], mr.inputs['Value'])
    cm = nt.nodes.new('ShaderNodeMix'); cm.data_type = 'RGBA'
    A = [i for i in cm.inputs if i.name == 'A' and i.type == 'RGBA'][0]
    B = [i for i in cm.inputs if i.name == 'B' and i.type == 'RGBA'][0]
    out = [o for o in cm.outputs if o.type == 'RGBA'][0]
    nt.links.new(mr.outputs['Result'], cm.inputs['Factor'])
    nt.links.new(ramp.outputs['Color'], A)
    B.default_value = (*cliff, 1)
    last = out
    if top:
        # sommets (neige, cendres claires) selon l'altitude
        sep2 = nt.nodes.new('ShaderNodeSeparateXYZ')
        nt.links.new(geo.outputs['Position'], sep2.inputs[0])
        mr2 = nt.nodes.new('ShaderNodeMapRange')
        mr2.inputs['From Min'].default_value = 3.0; mr2.inputs['From Max'].default_value = 6.5
        nt.links.new(sep2.outputs['Z'], mr2.inputs['Value'])
        cm2 = nt.nodes.new('ShaderNodeMix'); cm2.data_type = 'RGBA'
        A2 = [i for i in cm2.inputs if i.name == 'A' and i.type == 'RGBA'][0]
        B2 = [i for i in cm2.inputs if i.name == 'B' and i.type == 'RGBA'][0]
        nt.links.new(mr2.outputs['Result'], cm2.inputs['Factor'])
        nt.links.new(out, A2)
        B2.default_value = (*top, 1)
        last = [o for o in cm2.outputs if o.type == 'RGBA'][0]
    nt.links.new(last, p.inputs['Base Color'])
    bp = nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = 0.35
    nt.links.new(n2.outputs['Fac'], bp.inputs['Height'])
    nt.links.new(bp.outputs['Normal'], p.inputs['Normal'])
    return m


def build_mesh(T, m):
    nu = int(2 * U / STEP) + 1
    nv = int(2 * V / STEP) + 1
    verts = []
    for j in range(nv):
        v = -V + j * STEP
        for i in range(nu):
            u = -U + i * STEP
            x, y = uv2xy(u, v)
            verts.append((x, y, T.h(x, y)))
    faces = []
    for j in range(nv - 1):
        for i in range(nu - 1):
            a = j * nu + i
            faces.append((a, a + 1, a + nu + 1, a + nu))
    me = bpy.data.meshes.new('terrain')
    me.from_pydata(verts, [], faces)
    me.update()
    o = bpy.data.objects.new('terrain', me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(m)
    for p in me.polygons:
        p.use_smooth = True
    return o


# ---------------------------------------------------------------- éléments
def piv(o):
    """Ramène l'origine de l'objet au centre de sa géométrie (les primitives ont leur transformation appliquée)."""
    from mathutils import Matrix
    c = sum((Vector(b) for b in o.bound_box), Vector()) / 8
    o.data.transform(Matrix.Translation(-c))
    o.location = o.location + c
    return o


def tube(a, b, r, m):
    """Cylindre horizontal ou incliné entre deux points 3D."""
    a = Vector(a); b = Vector(b)
    d = b - a
    o = _add(bpy.ops.mesh.primitive_cylinder_add, vertices=16, radius=r, depth=d.length, location=(a + b) / 2)
    o.rotation_mode = 'QUATERNION'
    o.rotation_quaternion = d.to_track_quat('Z', 'Y')
    return _finish(o, m, 0)


class Kit:
    """Matériaux partagés d'un thème."""
    def __init__(self, theme):
        self.theme = theme
        if theme == 'battle':
            self.metal = mat('e_metal', hexc('#5a4a48'), metal=0.6, rough=0.5)
            self.dark = mat('e_dark', hexc('#241818'), metal=0.4, rough=0.6)
            self.accent = mat('e_acc', hexc('#b8402a'), metal=0.3, rough=0.5)
            self.glow = mat('e_glow', hexc('#ff6a2a'), emit=hexc('#ff6a2a'), estr=6)
            self.rock = M.noise_mat('e_rock', hexc('#2a1a18'), hexc('#4a3028'), scale=1.2, bump=0.6)
            self.cry = mat('e_cry', hexc('#ff4a3a'), emit=hexc('#ff4a3a'), estr=2.5, rough=0.2)
            self.cry2 = mat('e_cry2', hexc('#ffa02a'), emit=hexc('#ffa02a'), estr=2.5, rough=0.2)
        elif theme == 'outpost':
            self.metal = mat('e_metal', hexc('#a8b8c8'), metal=0.6, rough=0.35, coat=0.3)
            self.dark = mat('e_dark', hexc('#2a3448'), metal=0.5, rough=0.5)
            self.accent = mat('e_acc', hexc('#3a7ad8'), metal=0.3, rough=0.4)
            self.glow = mat('e_glow', hexc('#9ff0ff'), emit=hexc('#9ff0ff'), estr=5)
            self.rock = M.noise_mat('e_rock', hexc('#5a7890'), hexc('#a8c8dc'), scale=1.2, bump=0.6)
            self.cry = mat('e_cry', hexc('#7fe9ff'), emit=hexc('#7fe9ff'), estr=2.2, rough=0.1, trans=0.3)
            self.cry2 = mat('e_cry2', hexc('#c8f4ff'), emit=hexc('#c8f4ff'), estr=1.5, rough=0.1, trans=0.4)
        else:
            self.metal = mat('e_metal', hexc('#a0a8c0'), metal=0.6, rough=0.35, coat=0.3)
            self.dark = mat('e_dark', hexc('#2a2e44'), metal=0.5, rough=0.5)
            self.accent = mat('e_acc', hexc('#2f7bff'), metal=0.3, rough=0.4)
            self.glow = mat('e_glow', hexc('#5fd8ff'), emit=hexc('#5fd8ff'), estr=5)
            self.rock = M.noise_mat('e_rock', hexc('#2a2840'), hexc('#4c4a64'), scale=1.2, bump=0.6)
            self.cry = mat('e_cry', hexc('#ff5ad8'), emit=hexc('#ff5ad8'), estr=2.5, rough=0.2)
            self.cry2 = mat('e_cry2', hexc('#46eaff'), emit=hexc('#46eaff'), estr=2.5, rough=0.2)
        self.road = mat('e_road', hexc('#3a2a26') if theme == 'battle' else (hexc('#8aa4bc') if theme == 'outpost' else hexc('#1a1c2a')), rough=0.95)
        self.red = mat('e_red', hexc('#ff3a3a'), emit=hexc('#ff3a3a'), estr=8)
        self.win = mat('e_win', hexc('#ffd88a'), emit=hexc('#ffd88a'), estr=4)
        self.glass = mat('e_glass', hexc('#9fd8ff'), rough=0.05, trans=0.85, coat=0.5)
        self.panel = mat('e_panel', hexc('#16285a'), metal=0.7, rough=0.25, coat=0.6)


def boulder(T, K, x, y, r):
    z = T.h(x, y)
    o = piv(ico(x, y, z + r * 0.25, r, K.rock, sz=0.55 + random.random() * 0.4, sub=2))
    o.rotation_euler[2] = random.random() * 6.28
    return o


def crystals(T, K, x, y, n=5, s=1.0):
    z = T.h(x, y) - 0.1
    for i in range(n):
        a = random.random() * 6.28; d = random.random() * 0.8 * s
        shard(x + math.cos(a) * d, y + math.sin(a) * d, z, (0.12 + random.random() * 0.12) * s,
              (0.7 + random.random() * 1.1) * s, K.cry if random.random() < 0.6 else K.cry2,
              tilt=((random.random() - 0.5) * 0.7, (random.random() - 0.5) * 0.7), rot=random.random() * 3)


def beacon(T, K, x, y, h=1.4):
    z = T.h(x, y)
    cyl(x, y, z, 0.07, h, K.metal, verts=10, bevel=0)
    sphere(x, y, z + h + 0.08, 0.12, K.red if K.theme == 'battle' else K.glow, seg=12)


def pipeline(T, K, pts, hgt=0.9):
    """Conduite surélevée sur pylônes suivant une polyligne (x, y)."""
    prev = None
    for (a, b) in zip(pts, pts[1:]):
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        n = max(1, int(L / 3.0))
        for k in range(n + 1):
            t = k / n
            x = a[0] + (b[0] - a[0]) * t; y = a[1] + (b[1] - a[1]) * t
            z = T.h(x, y)
            top = max(z + hgt, BASE + hgt)
            p = (x, y, top)
            if k == 0 and prev is not None:
                continue
            box(x, y, z - 0.2, 0.18, 0.18, top - z + 0.15, K.dark, bevel=0)
            if prev is not None:
                tube(prev, p, 0.2, K.metal)
                if random.random() < 0.5:
                    sphere(p[0], p[1], p[2] + 0.22, 0.06, K.glow, seg=10)
            prev = p


def road(T, K, pts, w=1.1):
    """Piste damée bordée de balises, posée sur le relief."""
    rm = K.road
    for (a, b) in zip(pts, pts[1:]):
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        ang = math.atan2(b[1] - a[1], b[0] - a[0])
        n = max(1, int(L / 1.2))
        for k in range(n):
            t = (k + 0.5) / n
            x = a[0] + (b[0] - a[0]) * t; y = a[1] + (b[1] - a[1]) * t
            box(x, y, T.h(x, y) - 0.06, L / n + 0.15, w, 0.1, rm, bevel=0, rot=ang)
            if k % 3 == 0:
                for d in (-1, 1):
                    sx = x - math.sin(ang) * d * (w / 2 + 0.15); sy = y + math.cos(ang) * d * (w / 2 + 0.15)
                    sphere(sx, sy, T.h(sx, sy) + 0.05, 0.06, K.glow, seg=8)


def landing_pad(T, K, x, y, ship=True):
    z = BASE
    cyl(x, y, z - 0.2, 4.2, 0.45, K.dark, verts=64, bevel=0.05)
    cyl(x, y, z + 0.25, 3.8, 0.04, K.metal, verts=64, bevel=0)
    torus(x, y, z + 0.3, 3.4, 0.06, K.glow)
    for k in range(8):
        a = k / 8 * math.tau
        sphere(x + math.cos(a) * 4.0, y + math.sin(a) * 4.0, z + 0.3, 0.1, K.glow if k % 2 else K.red, seg=10)
    for d in (-1, 1):
        box(x + d * 0.7, y, z + 0.29, 0.25, 2.2, 0.02, K.glow, bevel=0)
    box(x, y, z + 0.29, 1.4, 0.25, 0.02, K.glow, bevel=0)
    if ship:
        cargo_ship(K, x + 0.3, y - 0.2, z + 0.3, 0.6)


def cargo_ship(K, x, y, z, ang):
    hull = piv(sphere(x, y, z + 1.0, 1.0, K.metal, sz=0.45))
    hull.scale = (2.6, 1.0, 1.0); hull.rotation_euler[2] = ang
    nose = sphere(x + math.cos(ang) * 2.2, y + math.sin(ang) * 2.2, z + 1.05, 0.55, K.glass, sz=0.6)
    for d in (-1, 1):
        wx = x - math.sin(ang) * d * 1.6 - math.cos(ang) * 0.6
        wy = y + math.cos(ang) * d * 1.6 - math.sin(ang) * 0.6
        w = box(wx, wy, z + 0.85, 1.8, 1.4, 0.12, K.accent, rot=ang)
        ex = x - math.cos(ang) * 2.6 - math.sin(ang) * d * 0.6
        ey = y - math.sin(ang) * 2.6 + math.cos(ang) * d * 0.6
        e = _add(bpy.ops.mesh.primitive_cylinder_add, vertices=20, radius=0.32, depth=0.9, location=(ex, ey, z + 1.0))
        e.rotation_euler = (0, math.pi / 2, ang)
        _finish(e, K.dark, 0.03)
        g = _add(bpy.ops.mesh.primitive_cylinder_add, vertices=20, radius=0.24, depth=0.1,
                 location=(ex - math.cos(ang) * 0.46, ey - math.sin(ang) * 0.46, z + 1.0))
        g.rotation_euler = (0, math.pi / 2, ang)
        _finish(g, K.glow, 0)
        for s in (-1, 1):
            cyl(x + math.cos(ang) * s * 1.2 - math.sin(ang) * d * 0.6, y + math.sin(ang) * s * 1.2 + math.cos(ang) * d * 0.6,
                z, 0.08, 0.7, K.dark, verts=8, bevel=0)


def control_tower(T, K, x, y):
    z = T.h(x, y)
    cyl(x, y, z - 0.3, 0.9, 0.6, K.dark, verts=24)
    cyl(x, y, z, 0.45, 3.6, K.metal, verts=24)
    cyl(x, y, z + 3.6, 1.1, 0.7, K.metal, verts=24)
    cyl(x, y, z + 3.75, 1.13, 0.35, K.win, verts=24, bevel=0)
    cone(x, y, z + 4.3, 1.0, 0.2, 0.5, K.dark, verts=24)
    cyl(x, y, z + 4.8, 0.04, 1.2, K.metal, verts=8, bevel=0)
    sphere(x, y, z + 6.05, 0.12, K.red, seg=10)


def derrick(T, K, x, y, h=4.0):
    z = T.h(x, y)
    box(x, y, z - 0.3, 2.0, 2.0, 0.5, K.dark)
    for (dx, dy) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        tube((x + dx * 0.8, y + dy * 0.8, z + 0.2), (x + dx * 0.2, y + dy * 0.2, z + h), 0.07, K.metal)
    for k in range(1, 4):
        hh = z + 0.2 + k * (h - 0.2) / 4; w = 0.8 - 0.6 * k / 4
        torus(x, y, hh, w * 1.3, 0.04, K.metal, rot=(0, 0, math.pi / 4))
    box(x, y, z + h, 0.9, 0.9, 0.6, K.accent)
    sphere(x, y, z + h + 0.8, 0.14, K.red, seg=10)
    cyl(x, y, z + 0.2, 0.18, h * 0.8, K.glow, verts=12, bevel=0)


def tank_farm(T, K, x, y):
    for (dx, dy) in ((0, 0), (2.2, 0.3), (0.6, 2.3), (2.7, 2.6)):
        z = T.h(x + dx, y + dy)
        cyl(x + dx, y + dy, z - 0.2, 0.95, 1.6, K.metal, verts=32)
        sphere(x + dx, y + dy, z + 1.4, 0.95, K.metal, sz=0.35)
        torus(x + dx, y + dy, z + 0.9, 0.97, 0.05, K.glow)


def solar_field(T, K, x, y, nx=6, ny=4):
    for i in range(nx):
        for j in range(ny):
            px = x + (i - nx / 2) * 1.6; py = y + (j - ny / 2) * 1.6
            z = T.h(px, py)
            box(px, py, z - 0.2, 0.12, 0.12, 0.9, K.dark, bevel=0)
            o = piv(box(px, py, z + 0.75, 1.4, 1.0, 0.06, K.panel, bevel=0.01))
            o.rotation_euler = (math.radians(28), 0, math.radians(-45))
            o2 = piv(box(px, py, z + 0.79, 1.42, 0.04, 0.03, K.metal, bevel=0))
            o2.rotation_euler = (math.radians(28), 0, math.radians(-45))


def radar(T, K, x, y, s=1.0):
    z = T.h(x, y)
    cyl(x, y, z - 0.3, 1.0 * s, 0.6, K.dark, verts=24)
    cyl(x, y, z, 0.25 * s, 2.0 * s, K.metal, verts=16)
    d = piv(sphere(x, y, z + 2.6 * s, 1.5 * s, K.metal, sz=0.35, seg=32))
    d.rotation_euler = (math.radians(35), 0, math.radians(-60))
    cyl(x, y, z + 2.4 * s, 0.05, 1.2 * s, K.dark, verts=8, bevel=0)
    sphere(x, y, z + 3.7 * s, 0.12, K.red, seg=10)


def antenna(T, K, x, y, h=5.0):
    z = T.h(x, y)
    cyl(x, y, z - 0.2, 0.5, 0.4, K.dark, verts=16)
    cone(x, y, z, 0.25, 0.05, h, K.metal, verts=8)
    for k in range(3):
        box(x, y, z + h * (0.4 + 0.2 * k), 0.9 - 0.2 * k, 0.05, 0.05, K.metal, bevel=0, rot=math.pi / 4)
    sphere(x, y, z + h + 0.1, 0.13, K.red, seg=10)


def domes(T, K, x, y):
    spots = [(0, 0, 2.6), (4.2, 1.0, 1.8), (-1.0, 4.0, 1.6), (3.6, 4.6, 1.2), (-3.8, 0.6, 1.3)]
    for (dx, dy, r) in spots:
        z = BASE
        cyl(x + dx, y + dy, z - 0.2, r + 0.2, 0.4, K.dark, verts=48)
        sphere(x + dx, y + dy, z + 0.2, r * 0.75, K.win, sz=0.5, seg=24)
        sphere(x + dx, y + dy, z + 0.2, r, K.glass, sz=0.7, seg=40)
        torus(x + dx, y + dy, z + 0.22, r + 0.05, 0.06, K.glow)
    for (a, b) in ((0, 1), (0, 2), (1, 3), (2, 3), (0, 4)):
        p = spots[a]; q = spots[b]
        tube((x + p[0], y + p[1], BASE + 0.45), (x + q[0], y + q[1], BASE + 0.45), 0.3, K.metal)


def wreck(T, K, x, y):
    z = T.h(x, y)
    burnt = mat('e_burnt', hexc('#1a1414'), metal=0.5, rough=0.8)
    h = piv(sphere(x, y, z + 0.2, 1.3, K.metal, sz=0.5))
    h.scale = (3.0, 1.0, 1.0); h.rotation_euler = (0.25, -0.18, 0.9)
    h2 = piv(sphere(x + 4.2, y + 2.6, z, 1.0, burnt, sz=0.5))
    h2.scale = (1.6, 1.0, 1.0); h2.rotation_euler = (-0.3, 0.4, 2.0)
    w = piv(box(x - 1.0, y + 2.2, z + 0.2, 2.6, 0.9, 0.12, K.accent, rot=0.4))
    w.rotation_euler[0] = 0.6
    for k in range(7):
        ico(x + 2 + random.random() * 4, y + random.random() * 4 - 1, z + 0.05, 0.2 + random.random() * 0.3, burnt, sz=0.6)
    for k in range(4):
        sphere(x + random.random() * 4, y + random.random() * 3 - 0.5, z + 0.25, 0.12, K.glow, seg=10)
    # traînée de glissade
    for k in range(10):
        px = x - 2 - k * 1.1; py = y - 1.4 - k * 0.7
        if abs(px + py) > U - 2 or abs(px - py) > V - 2:
            break
        cyl(px, py, T.h(px, py) - 0.02, 0.9 - k * 0.05, 0.06, burnt, verts=20, bevel=0)


def pump_station(T, K, x, y):
    z = BASE
    box(x, y, z - 0.3, 4.0, 3.0, 1.6, K.metal)
    box(x, y, z + 1.3, 3.6, 2.6, 0.2, K.dark)
    for k in range(3):
        box(x + 2.01, y - 1 + k, z + 0.6, 0.02, 0.6, 0.25, K.win, bevel=0)
    cyl(x - 1.0, y - 0.6, z + 1.3, 0.35, 1.8, K.dark, verts=16)
    cyl(x - 1.0, y - 0.6, z + 3.1, 0.38, 0.1, K.glow, verts=16, bevel=0)
    cyl(x + 0.8, y + 0.7, z + 1.3, 0.25, 1.2, K.dark, verts=16)


def scrap_tower(T, K, x, y, h=4.5):
    """Tour pirate faite de plaques de récupération."""
    z = T.h(x, y)
    for k in range(5):
        s = 1.6 - k * 0.22
        box(x + (random.random() - .5) * 0.3, y + (random.random() - .5) * 0.3, z - 0.2 + k * h / 5, s, s, h / 5,
            K.metal if k % 2 else K.dark, rot=random.random() * 0.6)
    box(x, y, z + h, 2.0, 0.2, 0.2, K.accent, rot=0.8)
    sphere(x, y, z + h + 0.4, 0.2, K.glow, seg=12)
    torus(x, y, z + h * 0.6, 1.0, 0.05, K.glow)


def volcano(T, K, x, y, r=7.0, h=6.0):
    z = T.h(x, y) - 2.5
    h += 1.5
    o = cone(x, y, z, r * 1.2, r * 0.25, h, K.rock, verts=48)
    cyl(x, y, z + h - 0.25, r * 0.22, 0.3, K.glow, verts=32, bevel=0)
    for k in range(5):
        a = random.random() * 6.28
        g = piv(box(x + math.cos(a) * r * 0.4, y + math.sin(a) * r * 0.4, z + h * 0.55, 0.25, r * 0.6, 0.05, K.glow,
                    bevel=0))
        g.rotation_euler = (0.55, 0, a + math.pi / 2)
    return o


def ice_spike(T, K, x, y, h):
    z = T.h(x, y) - 0.2
    o = piv(cone(x, y, z, h * 0.22, 0.02, h, K.cry2 if random.random() < 0.6 else K.cry, verts=6))
    o.rotation_euler = ((random.random() - .5) * 0.4, (random.random() - .5) * 0.4, random.random() * 3)


# ---------------------------------------------------------------- scène
def env(theme, seed=5, holdout_only=False):
    random.seed(seed * 31 + len(theme))
    T = Terrain(theme, seed * 1.7)
    K = Kit(theme)
    # sites (u, v) -> (x, y)
    S = {k: uv2xy(*uvp) for k, uvp in {
        'port': (-38, 28), 'mine': (40, 26), 'solar': (40, -30), 'radar': (-40, -28),
        'city': (0, -46), 'wreck': (2, 46), 'west': (-48, 2), 'east': (48, 2),
        'south': (-30, 58), 'south2': (34, 60)}.items()}
    T.flats = [(S['port'][0], S['port'][1], 5.5), (S['city'][0], S['city'][1], 7.0), (S['east'][0], S['east'][1], 4.5),
               (S['solar'][0], S['solar'][1], 6.0), (S['mine'][0], S['mine'][1], 3.5), (S['radar'][0], S['radar'][1], 3.0)]
    # cratères
    for i in range(46):
        for _ in range(30):
            u = (random.random() * 2 - 1) * (U - 4); v = (random.random() * 2 - 1) * (V - 6)
            x, y = uv2xy(u, v)
            R = 1.5 + random.random() ** 2 * 6.0
            if T.plateau_dist(x, y) < R + 4:
                continue
            if any(math.hypot(x - fx, y - fy) < fr + R + 2 for (fx, fy, fr) in T.flats):
                continue
            T.craters.append((x, y, R, 0.35 + 0.17 * R))
            break
    if theme in ('battle', 'outpost'):
        # chenaux sinueux (rivières de lave / de glace)
        for (u0, v0, u1, v1) in ((-60, -20, -20, 70), (60, -40, 22, 80), (-55, 40, 55, 34)):
            pts = []
            for k in range(13):
                t = k / 12
                u = u0 + (u1 - u0) * t + 6 * math.sin(t * 9 + u0)
                v = v0 + (v1 - v0) * t + 5 * math.cos(t * 7 + v0)
                pts.append(uv2xy(u, v))
            pts = [p for p in pts if T.plateau_dist(*p) > 6]
            if len(pts) > 2:
                T.chans.append(pts)

    if theme == 'battle':
        tm = terrain_mat('terr', hexc('#2e1a1a'), hexc('#74442e'), hexc('#1a1012'), top=hexc('#9a7a64'), scale=0.09)
        liquid = mat('lava', hexc('#e8380c'), emit=hexc('#ff4a10'), estr=2.0)
    elif theme == 'outpost':
        tm = terrain_mat('terr', hexc('#5a7c9a'), hexc('#c8e0f0'), hexc('#2e4660'), top=hexc('#dce8f4'), scale=0.09)
        liquid = mat('ice', hexc('#8ab8d8'), rough=0.06, coat=1.0, emit=hexc('#3a88c0'), estr=0.12)
    else:
        tm = terrain_mat('terr', hexc('#22263a'), hexc('#5a5e80'), hexc('#151726'), top=hexc('#6e7290'), scale=0.09)
        liquid = None
    ter = build_mesh(T, tm)
    if holdout_only:
        # sert à découper les rochers du sprite du plateau sous le niveau du sol environnant
        ter.is_holdout = True
        return T
    if liquid is not None:
        # nappe qui affleure dans les creux (cratères, chenaux)
        o = _add(bpy.ops.mesh.primitive_plane_add, size=1, location=(0, 0, BASE - 0.42))
        o.name = 'liquid'
        o.scale = (2 * U / math.sqrt(2), 2 * V / math.sqrt(2), 1)
        o.rotation_euler[2] = math.pi / 4
        _finish(o, liquid, 0)

    # plateau : mesa reprise du sol de jeu (le sprite haute définition se superpose exactement)
    M.ground('outpost' if theme == 'outpost' else ('home' if theme == 'home' else 'battle'), seed=9 if theme == 'outpost' else 5)
    # éboulis au pied de la mesa sur les 4 faces
    rockm = K.rock
    for i in range(140):
        t = random.random() * 30 - 15
        side = random.randrange(4)
        off = 14.3 + random.random() * 1.8
        x, y = [(off, t), (-off, t), (t, off), (t, -off)][side]
        r = 0.4 + random.random() * 0.9
        ico(x, y, T.h(x, y) + r * 0.1, r, rockm, sz=0.7 + random.random() * 0.5, sub=2)

    # installations
    if theme == 'home':
        landing_pad(T, K, *S['port'])
        control_tower(T, K, S['port'][0] + 6.5, S['port'][1] + 1.0)
        tank_farm(T, K, S['port'][0] - 3, S['port'][1] + 5.5)
        derrick(T, K, *S['mine'])
        derrick(T, K, S['mine'][0] + 4.5, S['mine'][1] - 3.5, 3.2)
        for k in range(4):
            crystals(T, K, S['mine'][0] - 3 + random.random() * 8, S['mine'][1] + 3 + random.random() * 4, 6, 1.2)
        solar_field(T, K, *S['solar'])
        radar(T, K, *S['radar'], 1.3)
        antenna(T, K, S['radar'][0] + 4, S['radar'][1] + 3.5, 6.0)
        antenna(T, K, S['radar'][0] - 2.5, S['radar'][1] - 4, 4.5)
        domes(T, K, *S['city'])
        wreck(T, K, *S['wreck'])
        pump_station(T, K, *S['east'])
        pipeline(T, K, [(14.5, 4.0), S['mine'][0:2]])
        pipeline(T, K, [(5.0, 14.5), (S['east'][0] - 2.5, S['east'][1] - 0.5)])
        pipeline(T, K, [(S['east'][0] + 1.0, S['east'][1] + 1.5), (S['solar'][0] - 2, S['solar'][1] - 4)])
        pipeline(T, K, [(-14.5, -3.0), (S['port'][0] + 4.6, S['port'][1] + 3.6)])
        landing_pad(T, K, *S['south'], ship=False)
        tank_farm(T, K, *S['south2'])
        for k in range(10):
            crystals(T, K, *uv2xy((random.random() * 2 - 1) * 55, (random.random() * 2 - 1) * 90), 4, 1.0)
    elif theme == 'battle':
        for k in ('port', 'mine', 'radar', 'east', 'south2'):
            scrap_tower(T, K, *S[k], 3.5 + random.random() * 2.5)
            scrap_tower(T, K, S[k][0] + 3.5, S[k][1] - 2.0, 2.5 + random.random() * 2)
        wreck(T, K, *S['wreck'])
        wreck(T, K, *S['west'])
        cargo_ship(K, S['solar'][0], S['solar'][1], T.h(*S['solar']) - 0.4, 2.2)
        radar(T, K, S['city'][0] + 5, S['city'][1], 1.2)
        for (u, v, r, h) in ((-32, -74, 8, 7), (28, -72, 7, 6.5), (-2, -84, 10, 8.5), (46, -56, 5.5, 5)):
            volcano(T, K, *uv2xy(u, v), r, h)
        for k in range(14):
            crystals(T, K, *uv2xy((random.random() * 2 - 1) * 55, (random.random() * 2 - 1) * 90), 4, 1.0)
        pipeline(T, K, [(14.5, 2.0), S['mine'][0:2]])
    else:
        domes(T, K, *S['city'])
        radar(T, K, *S['radar'], 1.2)
        antenna(T, K, S['radar'][0] + 4, S['radar'][1] + 3.5, 5.0)
        solar_field(T, K, *S['solar'], 5, 3)
        landing_pad(T, K, *S['port'])
        derrick(T, K, *S['mine'], 3.6)
        pump_station(T, K, *S['east'])
        pipeline(T, K, [(14.5, 4.0), S['mine'][0:2]])
        pipeline(T, K, [(5.0, 14.5), (S['east'][0] - 2.5, S['east'][1] - 0.5)])
        for k in range(70):
            x, y = uv2xy((random.random() * 2 - 1) * 58, (random.random() * 2 - 1) * 100)
            if T.plateau_dist(x, y) > 4 and not any(math.hypot(x - fx, y - fy) < fr + 1 for (fx, fy, fr) in T.flats):
                for j in range(3):
                    ice_spike(T, K, x + random.random() * 1.5, y + random.random() * 1.5, 0.8 + random.random() * 2.2)
        for k in range(10):
            crystals(T, K, *uv2xy((random.random() * 2 - 1) * 55, (random.random() * 2 - 1) * 90), 4, 1.0)
    # pistes entre la mesa et les installations
    for k in ('port', 'city', 'radar', 'wreck', 'solar'):
        tx, ty = S[k]
        dx, dy = tx, ty
        L = math.hypot(dx, dy)
        sx, sy = dx / L, dy / L
        t0 = 14.0 / max(abs(sx), abs(sy)) + 2.0
        a = (sx * t0, sy * t0)
        mid = (sx * (t0 + L) / 2 + sy * 3.0, sy * (t0 + L) / 2 - sx * 3.0)
        b = (tx - sx * 6.5, ty - sy * 6.5)
        road(T, K, [a, mid, b])
    # balises le long des accès
    for k in range(10):
        a = k / 10
        beacon(T, K, -15.5 - a * 18, -2 - a * 20)
        beacon(T, K, 15.5 + a * 15, 2.5 + a * 4)
    # rochers en amas
    centers = [uv2xy((random.random() * 2 - 1) * U, (random.random() * 2 - 1) * V) for _ in range(30)]
    for i in range(200):
        cx, cy = random.choice(centers)
        x = cx + random.gauss(0, 3.0); y = cy + random.gauss(0, 3.0)
        if abs(x + y) > U - 1 or abs(x - y) > V - 1:
            continue
        if T.plateau_dist(x, y) < 3.5:
            continue
        if any(math.hypot(x - fx, y - fy) < fr + 1.5 for (fx, fy, fr) in T.flats):
            continue
        boulder(T, K, x, y, 0.25 + random.random() ** 3 * 1.8)
    return T
