"""Modela en Blender (bpy) los objetos "reales" del pueblo y los exporta a GLB.

    pip install bpy        (Blender como módulo de Python)
    python3 tools/blender_props.py assets/props

Cada objeto sale como UNA malla (transformaciones aplicadas, Y arriba en Godot,
el frente mira a -Z de Godot) con materiales PBR y texturas propias generadas
aquí (nada sacado de juegos ni de bancos de texturas). Godot coge la malla con
`Props.mesh("nombre")` (scripts/props.gd).

Referencias usadas:
  - Bar Chiqui: foto/plano del usuario (mesas con mantel de cuadros rojos,
    sillas de madera curvada negras dentro y de aluminio en la terraza,
    taburetes de la barra, tinajas rojas de la entrada, suelo de baldosa
    de barro rojizo).
  - Farolas: farol "fernandino" de forja negra (en pared y en poste) que ya
    usaba el juego. PENDIENTE: confirmar con una foto del pueblo el modelo exacto.
"""
import math
import os
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Vector, Matrix

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/props"
TEX = os.path.join("/tmp", "props_tex")
os.makedirs(OUT, exist_ok=True)
os.makedirs(TEX, exist_ok=True)
rng = np.random.default_rng(7)


# ------------------------------------------------------------------ texturas

def _noise(h, w, scale, octaves=4):
    """Ruido de valor suave (sin dependencias)."""
    out = np.zeros((h, w), np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        s = max(2, int(scale * 2 ** o))
        g = rng.random((s + 1, s + 1)).astype(np.float32)
        ys = np.linspace(0, s, h, endpoint=False)
        xs = np.linspace(0, s, w, endpoint=False)
        y0 = ys.astype(int); x0 = xs.astype(int)
        fy = (ys - y0)[:, None]; fx = (xs - x0)[None, :]
        fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
        a = g[y0][:, x0]; b = g[y0][:, x0 + 1]
        c = g[y0 + 1][:, x0]; d = g[y0 + 1][:, x0 + 1]
        out += amp * ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy)
        tot += amp
        amp *= 0.5
    return out / tot


def _save(name, rgb):
    from PIL import Image
    p = os.path.join(TEX, name + ".png")
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save(p)
    img = bpy.data.images.load(p)
    img.pack()
    return img


def tex_checker():
    """Mantel de cuadros rojos y blancos con trama de tela y algo de suciedad."""
    n = 512
    y, x = np.mgrid[0:n, 0:n]
    cell = n // 12
    chk = ((x // cell + y // cell) % 2).astype(np.float32)
    # los cuadros "mezclados" de un vichy: rayas horizontales y verticales al 50 %
    hx = ((x // cell) % 2).astype(np.float32)
    hy = ((y // cell) % 2).astype(np.float32)
    red = np.array([178, 22, 30], np.float32)
    white = np.array([236, 232, 222], np.float32)
    mix = hx * hy * 1.0 + (hx + hy == 1) * 0.5
    col = white[None, None] * (1 - mix[..., None]) + red[None, None] * mix[..., None]
    weave = 0.92 + 0.08 * ((x % 3 == 0) | (y % 3 == 0))
    dirt = 0.9 + 0.1 * _noise(n, n, 3)
    return _save("mantel", col * weave[..., None] * dirt[..., None])


def tex_terracotta(name="barro", base=(150, 62, 38)):
    n = 512
    v = _noise(n, n, 4) * 0.55 + _noise(n, n, 24) * 0.45
    col = np.array(base, np.float32)[None, None] * (0.75 + 0.45 * v[..., None])
    return _save(name, col)


def tex_wood(name="madera", base=(42, 24, 15)):
    n = 512
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    warp = _noise(n, n, 3) * 18
    grain = 0.5 + 0.5 * np.sin((x + warp) * 0.35 + _noise(n, n, 8) * 6)
    col = np.array(base, np.float32)[None, None] * (0.8 + 0.35 * grain[..., None])
    return _save(name, col)


def tex_tiles():
    """Baldosa de barro 30x30 cm del Chiqui (4x4 baldosas = 1,2 m) con junta."""
    n = 1024
    y, x = np.mgrid[0:n, 0:n]
    t = n // 4
    gx = np.minimum(x % t, t - x % t); gy = np.minimum(y % t, t - y % t)
    joint = (np.minimum(gx, gy) < 4).astype(np.float32)
    tid = (x // t) * 7 + (y // t) * 13
    tint = 0.85 + 0.2 * ((tid * 2654435761) % 1000 / 1000.0)
    v = _noise(n, n, 6) * 0.6 + _noise(n, n, 40) * 0.4
    base = np.array([152, 70, 44], np.float32)
    col = base[None, None] * (tint[..., None] * (0.82 + 0.3 * v[..., None]))
    grout = np.array([88, 76, 66], np.float32)
    col = col * (1 - joint[..., None]) + grout[None, None] * joint[..., None]
    return _save("baldosa_chiqui", col)


# ------------------------------------------------------------------ materiales

def mat(name, color=(0.8, 0.8, 0.8), rough=0.5, metal=0.0, img=None, emit=None, alpha=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if img is not None:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img
        nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    if emit is not None:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 1.0
    if alpha is not None:
        bsdf.inputs["Alpha"].default_value = alpha
        m.blend_method = "BLEND"
    return m


# ------------------------------------------------------------------ geometría

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def obj_from_bm(bm, name, material=None):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if material is not None:
        ob.data.materials.append(material)
    return ob


def revolve(profile, segs, name, material, smooth=True, cap=True):
    """Gira un perfil [(radio, z), ...] alrededor de Z."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        ring = []
        for k in range(segs):
            a = 2 * math.pi * k / segs
            ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
        rings.append(ring)
    uv = bm.loops.layers.uv.new()
    for i in range(len(rings) - 1):
        for k in range(segs):
            k2 = (k + 1) % segs
            f = bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
            for l, (u, v) in zip(f.loops, ((k / segs, i), ((k + 1) / segs, i), ((k + 1) / segs, i + 1), (k / segs, i + 1))):
                l[uv].uv = (u, v / max(1, len(rings) - 1))
    if cap:
        for ring, rev in ((rings[0], True), (rings[-1], False)):
            if ring[0].co.xy.length > 1e-4:
                f = bm.faces.new(list(reversed(ring)) if rev else ring)
    bm.normal_update()
    ob = obj_from_bm(bm, name, material)
    if smooth:
        for p in ob.data.polygons:
            p.use_smooth = True
    return ob


def box(name, size, loc, material, bevel=0.004):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + Vector(loc)
    ob = obj_from_bm(bm, name, material)
    if bevel > 0:
        md = ob.modifiers.new("bev", "BEVEL")
        md.width = bevel
        md.segments = 2
        md.limit_method = "ANGLE"
    _box_uv(ob)
    return ob


def _box_uv(ob):
    me = ob.data
    if not me.uv_layers:
        me.uv_layers.new()
    uvl = me.uv_layers.active.data
    for p in me.polygons:
        n = p.normal
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if abs(n.z) > 0.6:
                uvl[li].uv = (co.x, co.y)
            elif abs(n.x) > 0.6:
                uvl[li].uv = (co.y, co.z)
            else:
                uvl[li].uv = (co.x, co.z)


def tube(name, pts, radius, material, closed=False, res=10):
    """Tubo a lo largo de una polilínea suavizada (curva con bisel)."""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = radius
    cu.bevel_resolution = 2
    cu.use_fill_caps = True
    sp = cu.splines.new("NURBS")
    sp.points.add(len(pts) - 1)
    for p, q in zip(sp.points, pts):
        p.co = (*q, 1.0)
    sp.use_endpoint_u = not closed
    sp.use_cyclic_u = closed
    sp.order_u = 3 if len(pts) >= 3 else 2
    sp.resolution_u = res
    ob = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(ob)
    if material is not None:
        cu.materials.append(material)
    return ob


def finish(name, objs, path):
    """Convierte a malla, aplica modificadores/transformaciones, junta y exporta."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, path), export_format="GLB",
                              use_selection=True, export_apply=True, export_yup=True)
    print("exportado", path, len(ob.data.polygons), "caras")


# ------------------------------------------------------------------ objetos

def make_table():
    """Mesa del Chiqui: tablero cuadrado con mantel de cuadros que cuelga y pie de hierro."""
    clear()
    m_cloth = mat("mantel", rough=0.92, img=tex_checker())
    m_iron = mat("hierro", (0.05, 0.05, 0.055), rough=0.45, metal=0.8)
    top, half, size = 0.76, 0.42, 0.66
    n = 48
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new()
    grid = []
    for j in range(n + 1):
        row = []
        for i in range(n + 1):
            u = -size + 2 * size * i / n
            v = -size + 2 * size * j / n
            cx = max(-half, min(half, u)); cy = max(-half, min(half, v))
            dx, dy = u - cx, v - cy
            d = math.hypot(dx, dy)
            if d < 1e-6:
                p = (u, v, top)
            else:
                # cae casi en vertical con algo de vuelo y pliegues en las esquinas
                ang = math.atan2(dy, dx)
                fold = 0.018 * math.sin(ang * 14 + u * 9) * min(1.0, d / 0.1)
                out = 0.015 + 0.05 * d + fold
                rr = math.hypot(dx, dy)
                p = (cx + dx / rr * out, cy + dy / rr * out, top - d * 0.98)
            row.append(bm.verts.new(p))
        grid.append(row)
    for j in range(n):
        for i in range(n):
            f = bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
            for l, (a, b) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                l[uv].uv = (a / n, b / n)
    ob_cloth = obj_from_bm(bm, "mantel", m_cloth)
    for p in ob_cloth.data.polygons:
        p.use_smooth = True
    sol = ob_cloth.modifiers.new("sol", "SOLIDIFY")
    sol.thickness = 0.004
    # tablero debajo del mantel
    board = box("tablero", (0.84, 0.84, 0.03), (0, 0, top - 0.02), m_iron, 0)
    col = revolve([(0.0, 0.0), (0.24, 0.0), (0.25, 0.02), (0.06, 0.05), (0.035, 0.08),
                   (0.03, 0.7), (0.07, 0.72), (0.07, top - 0.03), (0.0, top - 0.03)], 20, "pie", m_iron)
    finish("mesa_cuadros", [ob_cloth, board, col], "mesa_cuadros.glb")


def make_bentwood_chair():
    """Silla de madera curvada (tipo café) negra, como las del comedor del Chiqui."""
    clear()
    m = mat("madera_negra", (0.03, 0.022, 0.02), rough=0.35, img=tex_wood("madera_negra", (16, 11, 9)))
    objs = []
    seat_z = 0.46
    seat = revolve([(0.0, seat_z), (0.2, seat_z), (0.215, seat_z - 0.01), (0.215, seat_z - 0.04),
                    (0.2, seat_z - 0.045), (0.0, seat_z - 0.045)], 28, "asiento", m)
    objs.append(seat)
    # patas delanteras algo abiertas
    for sx in (-1, 1):
        objs.append(tube("pata_d", [(sx * 0.15, 0.15, seat_z - 0.04), (sx * 0.17, 0.17, 0.2),
                                    (sx * 0.19, 0.2, 0.0)], 0.014, m))
    # patas traseras que suben y forman el respaldo curvado (frente a +Y de Blender)
    back = [(-0.19, -0.22, 0.0), (-0.17, -0.18, 0.25), (-0.15, -0.15, seat_z - 0.02),
            (-0.17, -0.2, 0.7), (-0.12, -0.24, 0.9), (0.0, -0.25, 0.93), (0.12, -0.24, 0.9),
            (0.17, -0.2, 0.7), (0.15, -0.15, seat_z - 0.02), (0.17, -0.18, 0.25), (0.19, -0.22, 0.0)]
    objs.append(tube("respaldo", back, 0.015, m, res=14))
    # aro interior del respaldo
    objs.append(tube("aro", [(-0.13, -0.17, seat_z + 0.05), (-0.13, -0.2, 0.68), (0.0, -0.22, 0.78),
                             (0.13, -0.2, 0.68), (0.13, -0.17, seat_z + 0.05)], 0.011, m))
    # aro entre patas
    ring = [(0.17 * math.cos(a), 0.17 * math.sin(a) - 0.005, 0.2) for a in np.linspace(0, 2 * math.pi, 12, endpoint=False)]
    objs.append(tube("aro_patas", ring, 0.009, m, closed=True))
    finish("silla_madera", objs, "silla_madera.glb")


def make_alu_chair():
    """Silla de aluminio de terraza (tubo y lamas), como las de la terraza delantera."""
    clear()
    m = mat("aluminio", (0.72, 0.73, 0.75), rough=0.32, metal=0.9)
    objs = []
    z = 0.45
    for sx in (-1, 1):
        objs.append(tube("lado", [(sx * 0.21, 0.22, 0.0), (sx * 0.21, 0.2, z), (sx * 0.21, -0.17, z),
                                  (sx * 0.21, -0.22, 0.0)], 0.012, m))
        objs.append(tube("brazo", [(sx * 0.22, 0.18, z), (sx * 0.23, 0.15, 0.66), (sx * 0.22, -0.18, 0.68),
                                   (sx * 0.2, -0.2, 0.86)], 0.011, m))
        objs.append(tube("trasera", [(sx * 0.2, -0.17, z), (sx * 0.2, -0.21, 0.6), (sx * 0.2, -0.24, 0.88)], 0.012, m))
    for k in range(8):
        y = 0.18 - k * 0.05
        objs.append(box("lama", (0.42, 0.035, 0.012), (0, y, z + 0.005 - 0.004 * math.sin(k / 7 * math.pi)), m, 0.003))
    for k in range(5):
        zz = 0.58 + k * 0.065
        objs.append(box("lama_r", (0.4, 0.012, 0.035), (0, -0.2 - (zz - 0.58) * 0.13, zz), m, 0.003))
    finish("silla_aluminio", objs, "silla_aluminio.glb")


def make_stool():
    """Taburete alto de la barra: asiento de madera y patas de hierro con aro."""
    clear()
    m_w = mat("madera", (0.45, 0.28, 0.15), rough=0.45, img=tex_wood("madera_clara", (120, 74, 40)))
    m_i = mat("hierro", (0.05, 0.05, 0.05), rough=0.4, metal=0.85)
    objs = [revolve([(0.0, 0.75), (0.17, 0.75), (0.18, 0.74), (0.18, 0.71), (0.15, 0.7), (0.0, 0.7)], 28, "asiento", m_w)]
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        objs.append(tube("pata", [(0.1 * math.cos(a), 0.1 * math.sin(a), 0.7),
                                  (0.19 * math.cos(a), 0.19 * math.sin(a), 0.0)], 0.012, m_i))
    ring = [(0.155 * math.cos(a), 0.155 * math.sin(a), 0.28) for a in np.linspace(0, 2 * math.pi, 12, endpoint=False)]
    objs.append(tube("aro", ring, 0.01, m_i, closed=True))
    finish("taburete", objs, "taburete.glb")


def make_tinaja():
    """Tinaja de barro rojo (las dos de la entrada del Chiqui)."""
    clear()
    m = mat("barro", rough=0.8, img=tex_terracotta("barro_tinaja", (150, 40, 28)))
    prof = [(0.0, 0.0), (0.13, 0.0), (0.15, 0.02), (0.24, 0.15), (0.33, 0.38), (0.36, 0.52),
            (0.33, 0.7), (0.24, 0.85), (0.15, 0.94), (0.13, 0.97), (0.17, 1.0), (0.18, 1.03),
            (0.155, 1.05), (0.13, 1.02), (0.12, 0.98), (0.11, 0.98)]
    ob = revolve(prof, 36, "tinaja", m, cap=False)
    finish("tinaja", [ob], "tinaja.glb")


def make_fernandino():
    """Farol fernandino de forja: superficie 0 = cristal (se enciende), 1 = hierro.
    Origen en el centro del farol (como `_lantern_mesh` del juego)."""
    clear()
    m_glass = mat("cristal", (1.0, 0.85, 0.6), rough=0.1, emit=(1.0, 0.7, 0.4))
    m_iron = mat("hierro", (0.03, 0.03, 0.032), rough=0.5, metal=0.7)
    objs = []
    # cristales: tronco de pirámide invertido (más ancho arriba)
    bm = bmesh.new()
    rb, rt, z0, z1 = 0.12, 0.2, -0.22, 0.2
    vb = [bm.verts.new((rb * x, rb * y, z0)) for x, y in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
    vt = [bm.verts.new((rt * x, rt * y, z1)) for x, y in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
    for k in range(4):
        k2 = (k + 1) % 4
        bm.faces.new((vb[k], vb[k2], vt[k2], vt[k]))
    bm.faces.new(list(reversed(vb)))
    glass = obj_from_bm(bm, "cristal", m_glass)
    objs.append(glass)
    # aristas y travesaños de hierro
    for x, y in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
        objs.append(tube("arista", [(rb * x, rb * y, z0), (rt * x, rt * y, z1)], 0.011, m_iron))
    for zz, rr in ((z0, rb), (z1, rt), (0.0, rb + (rt - rb) * (0 - z0) / (z1 - z0))):
        sq = [(rr * x, rr * y, zz) for x, y in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
        objs.append(tube("aro", sq + [sq[0]], 0.012, m_iron))
    # base con copa y remate de corona
    objs.append(revolve([(0.0, z0 - 0.12), (0.03, z0 - 0.12), (0.05, z0 - 0.07), (0.11, z0 - 0.01),
                         (0.13, z0), (0.0, z0)], 4, "base", m_iron, smooth=False))
    objs[-1].rotation_euler.z = math.pi / 4
    objs.append(revolve([(0.0, z1), (0.25, z1), (0.25, z1 + 0.025), (0.17, z1 + 0.1), (0.08, z1 + 0.16),
                         (0.05, z1 + 0.2), (0.07, z1 + 0.22), (0.04, z1 + 0.3), (0.0, z1 + 0.33)], 4, "tejadillo", m_iron, smooth=False))
    objs[-1].rotation_euler.z = math.pi / 4
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        objs.append(tube("voluta", [(0.25 * math.cos(a), 0.25 * math.sin(a), z1 + 0.02),
                                    (0.3 * math.cos(a), 0.3 * math.sin(a), z1 + 0.08),
                                    (0.27 * math.cos(a), 0.27 * math.sin(a), z1 + 0.14)], 0.008, m_iron))
    finish("farol_fernandino", objs, "farol_fernandino.glb")


def make_post():
    """Columna de fundición para el farol (base moldurada, fuste estriado, capitel)."""
    clear()
    m_iron = mat("hierro", (0.03, 0.03, 0.032), rough=0.5, metal=0.7)
    prof = [(0.0, 0.0), (0.2, 0.0), (0.2, 0.08), (0.17, 0.1), (0.17, 0.35), (0.14, 0.42), (0.15, 0.48),
            (0.1, 0.56), (0.085, 0.62), (0.075, 3.1), (0.1, 3.16), (0.08, 3.22), (0.12, 3.3),
            (0.12, 3.34), (0.0, 3.34)]
    ob = revolve(prof, 16, "columna", m_iron)
    # estrías del fuste
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    for v in bm.verts:
        if 0.7 < v.co.z < 3.0:
            a = math.atan2(v.co.y, v.co.x)
            s = 1.0 + 0.06 * math.cos(a * 8)
            v.co.x *= s; v.co.y *= s
    bm.to_mesh(ob.data)
    bm.free()
    finish("farola_poste", [ob], "farola_poste.glb")


def make_bracket():
    """Brazo de pared de forja con voluta (el farol cuelga en x=0, la pared queda en -Z de Godot)."""
    clear()
    m_iron = mat("hierro", (0.03, 0.03, 0.032), rough=0.5, metal=0.7)
    objs = [box("placa", (0.14, 0.03, 0.34), (0, -0.55, 0.0), m_iron, 0.006)]
    objs.append(tube("brazo", [(0, -0.54, 0.08), (0, -0.25, 0.1), (0, 0.0, 0.08)], 0.018, m_iron))
    spiral = []
    for k in range(18):
        t = k / 17
        a = t * 2.6 * math.pi
        r = 0.16 * (1 - t * 0.7)
        spiral.append((0, -0.45 + t * 0.3 + r * math.cos(a) * 0.4, -0.08 + r * math.sin(a) * 0.5))
    objs.append(tube("voluta", [(0, -0.54, -0.12)] + spiral, 0.011, m_iron))
    objs.append(tube("gancho", [(0, 0.0, 0.08), (0, 0.0, -0.02)], 0.012, m_iron))
    finish("farola_brazo", objs, "farola_brazo.glb")


if __name__ == "__main__":
    make_table()
    make_bentwood_chair()
    make_alu_chair()
    make_stool()
    make_tinaja()
    make_fernandino()
    make_post()
    make_bracket()
    # suelo del Chiqui (textura suelta para Godot)
    from PIL import Image
    tex_tiles()
    Image.open(os.path.join(TEX, "baldosa_chiqui.png")).convert("RGB").save(
        os.path.join(OUT, "baldosa_chiqui.webp"), quality=88)
    print("hecho")
