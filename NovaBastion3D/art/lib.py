"""Bibliothèque de modélisation et de rendu isométrique pour Nova Bastion (Blender 5.x, mode script).

Conventions
- 1 unité Blender = 1 case de la grille du jeu. Un bâtiment de taille s occupe [-s/2, s/2] en X et Y.
- Caméra orthographique en dimétrie 2:1 (une case = 128 x 64 pixels dans les images).
- Chaque rendu produit un PNG transparent + un point d'ancrage (pixel où se projette l'origine au sol).
"""
import bpy, math, json, os
from mathutils import Vector, Matrix

PPU = 128 / math.sqrt(2)          # pixels par unité sur le plan image -> 1 case = 128 px de large
CAM_ROT = (math.radians(60), 0.0, math.radians(45))  # dimétrie 2:1 exacte


_MATS = {}

# ---------------------------------------------------------------- scène
def reset(samples=40):
    _MATS.clear()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.cycles.diffuse_bounces = 2
    sc.cycles.glossy_bounces = 2
    sc.cycles.transmission_bounces = 4
    sc.cycles.transparent_max_bounces = 4
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.render.image_settings.compression = 90
    sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = 'Standard'
    sc.view_settings.look = 'None'
    sc.view_settings.exposure = 0.15
    w = bpy.data.worlds.new('W')
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes['Background']
    bg.inputs[0].default_value = (0.20, 0.24, 0.42, 1)
    bg.inputs[1].default_value = 0.9
    # soleil principal (haut-gauche, derrière la caméra) + contre-jour froid
    sun = bpy.data.lights.new('sun', 'SUN'); sun.energy = 4.2; sun.angle = math.radians(9)
    sun.color = (1.0, 0.95, 0.86)
    so = bpy.data.objects.new('sun', sun); sc.collection.objects.link(so)
    so.rotation_euler = (math.radians(42), 0, math.radians(-12))
    rim = bpy.data.lights.new('rim', 'SUN'); rim.energy = 1.4; rim.angle = math.radians(20)
    rim.color = (0.55, 0.75, 1.0)
    ro = bpy.data.objects.new('rim', rim); sc.collection.objects.link(ro)
    ro.rotation_euler = (math.radians(60), 0, math.radians(200))
    cam = bpy.data.cameras.new('cam'); cam.type = 'ORTHO'; cam.sensor_fit = 'HORIZONTAL'
    co = bpy.data.objects.new('cam', cam); sc.collection.objects.link(co)
    co.rotation_euler = CAM_ROT
    sc.camera = co
    return sc


# ---------------------------------------------------------------- matériaux
_MATS = {}


def mat(name, color, metal=0.0, rough=0.45, emit=None, estr=0.0, alpha=1.0, trans=0.0, coat=0.0):
    key = (name, tuple(color), metal, rough, tuple(emit) if emit else None, estr, alpha, trans, coat)
    if key in _MATS:
        return _MATS[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes['Principled BSDF']
    p.inputs['Base Color'].default_value = (*color, 1)
    p.inputs['Metallic'].default_value = metal
    p.inputs['Roughness'].default_value = rough
    if coat:
        p.inputs['Coat Weight'].default_value = coat
    if emit:
        p.inputs['Emission Color'].default_value = (*emit, 1)
        p.inputs['Emission Strength'].default_value = estr
    if trans:
        p.inputs['Transmission Weight'].default_value = trans
    if alpha < 1:
        p.inputs['Alpha'].default_value = alpha
    _MATS[key] = m
    return m


def hexc(h):
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((x / 12.92) if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


# ---------------------------------------------------------------- primitives
def _finish(o, m, bevel, smooth=True, seg=3):
    if m is not None:
        o.data.materials.append(m)
    if bevel:
        b = o.modifiers.new('bev', 'BEVEL'); b.width = bevel; b.segments = seg
        b.limit_method = 'ANGLE'; b.harden_normals = True
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = True
    return o


def _add(op, **kw):
    op(**kw)
    return bpy.context.active_object


def box(x, y, z0, sx, sy, sz, m, bevel=0.035, rot=0.0):
    o = _add(bpy.ops.mesh.primitive_cube_add, size=1, location=(x, y, z0 + sz / 2))
    o.scale = (sx, sy, sz); o.rotation_euler[2] = rot
    bpy.ops.object.transform_apply(scale=True)
    return _finish(o, m, bevel)


def cyl(x, y, z0, r, h, m, verts=40, bevel=0.025, rx=None):
    o = _add(bpy.ops.mesh.primitive_cylinder_add, vertices=verts, radius=r, depth=h, location=(x, y, z0 + h / 2))
    if rx:
        o.scale = (1, rx, 1); bpy.ops.object.transform_apply(scale=True)
    return _finish(o, m, bevel)


def cone(x, y, z0, r1, r2, h, m, verts=40, bevel=0.0):
    o = _add(bpy.ops.mesh.primitive_cone_add, vertices=verts, radius1=r1, radius2=r2, depth=h, location=(x, y, z0 + h / 2))
    return _finish(o, m, bevel)


def sphere(x, y, z, r, m, sz=1.0, seg=40):
    o = _add(bpy.ops.mesh.primitive_uv_sphere_add, segments=seg, ring_count=seg // 2, radius=r, location=(x, y, z))
    o.scale = (1, 1, sz); bpy.ops.object.transform_apply(scale=True)
    return _finish(o, m, 0)


def torus(x, y, z, R, r, m, rot=(0, 0, 0)):
    o = _add(bpy.ops.mesh.primitive_torus_add, major_radius=R, minor_radius=r, major_segments=56, minor_segments=14,
             location=(x, y, z), rotation=rot)
    return _finish(o, m, 0)


def ico(x, y, z, r, m, sz=1.0, sub=1):
    o = _add(bpy.ops.mesh.primitive_ico_sphere_add, subdivisions=sub, radius=r, location=(x, y, z))
    o.scale = (1, 1, sz); bpy.ops.object.transform_apply(scale=True)
    return _finish(o, m, 0, smooth=False)


def shard(x, y, z0, r, h, m, tilt=(0, 0), rot=0.0):
    """Cristal hexagonal pointu."""
    o = _add(bpy.ops.mesh.primitive_cone_add, vertices=6, radius1=r, radius2=r * 0.85, depth=h * 0.7,
             location=(x, y, z0 + h * 0.35))
    o.rotation_euler = (tilt[0], tilt[1], rot)
    _finish(o, m, 0, smooth=False)
    t = _add(bpy.ops.mesh.primitive_cone_add, vertices=6, radius1=r * 0.85, radius2=0, depth=h * 0.3,
             location=(0, 0, 0))
    t.parent = o
    t.location = (0, 0, h * 0.35 + h * 0.15)
    _finish(t, m, 0, smooth=False)
    return o


def ring_of(n, R, fn, z=0.0, phase=0.0):
    for i in range(n):
        a = phase + i / n * math.tau
        fn(math.cos(a) * R, math.sin(a) * R, z, a)


def shadow_catcher(s):
    o = _add(bpy.ops.mesh.primitive_plane_add, size=s + 0.6, location=(0, 0, 0.0))
    o.is_shadow_catcher = True
    o.name = 'catcher'
    return o


def light_point(x, y, z, color, power=30, radius=0.1):
    l = bpy.data.lights.new('pt', 'POINT'); l.energy = power; l.color = color; l.shadow_soft_size = radius
    o = bpy.data.objects.new('pt', l); bpy.context.scene.collection.objects.link(o); o.location = (x, y, z)
    return o


# ---------------------------------------------------------------- rendu
def _corners(o):
    if o.type != 'MESH':
        return []
    return [o.matrix_world @ Vector(c) for c in o.bound_box]


def render(path, objects=None, margin=0.12, ppu=PPU, anchor_world=(0, 0, 0), extra_points=()):
    """Cadre la caméra sur les objets visibles et rend un PNG. Retourne l'ancrage en pixels."""
    sc = bpy.context.scene
    cam = sc.camera
    bpy.context.view_layer.update()
    objs = objects if objects is not None else [o for o in sc.objects if o.type == 'MESH' and not o.hide_render]
    pts = []
    for o in objs:
        pts += _corners(o)
    pts += [Vector(p) for p in extra_points]
    cam.location = (0, 0, 0)
    bpy.context.view_layer.update()
    R = cam.matrix_world.to_3x3()
    inv = R.transposed()
    cp = [inv @ p for p in pts]
    xmin = min(p.x for p in cp) - margin; xmax = max(p.x for p in cp) + margin
    ymin = min(p.y for p in cp) - margin; ymax = max(p.y for p in cp) + margin
    rx = int(math.ceil((xmax - xmin) * ppu / 2) * 2); ry = int(math.ceil((ymax - ymin) * ppu / 2) * 2)
    w = rx / ppu; h = ry / ppu
    cx = (xmin + xmax) / 2; cy = (ymin + ymax) / 2
    cam.location = R @ Vector((cx, cy, 0)) + R @ Vector((0, 0, 60))
    cam.data.ortho_scale = w
    cam.data.clip_start = 1; cam.data.clip_end = 200
    sc.render.resolution_x = rx; sc.render.resolution_y = ry
    a = inv @ Vector(anchor_world)
    ax = rx / 2 + (a.x - cx) * ppu
    ay = ry / 2 - (a.y - cy) * ppu
    sc.render.filepath = path
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.render.render(write_still=True)
    return [round(ax, 2), round(ay, 2), rx, ry]


def project(p, ppu=PPU):
    """Projette un point monde en pixels relatifs à l'origine (pour les points d'attache)."""
    R = bpy.context.scene.camera.matrix_world.to_3x3().transposed()
    q = R @ Vector(p)
    return [round(q.x * ppu, 2), round(-q.y * ppu, 2)]


def clear_meshes():
    for o in list(bpy.context.scene.objects):
        if o.type in ('MESH', 'LIGHT') and o.name not in ('sun', 'rim'):
            bpy.data.objects.remove(o, do_unlink=True)
