"""Objetos de misión y del easter egg modelados en Blender (bpy).

    python3 tools/blender_items.py assets/props [nombre ...]

Salen como assets/props/item_<id>.glb (botella de vino, cartón de leche, ojo, bandera,
vacas, pepino, tele de tubo, cubata) y assets/props/cabina.glb (cabina telefónica
española de los 80-90: perfiles de aluminio, cristal, chapa baja, rótulo azul
"TELÉFONO" y teléfono público gris con teclado y auricular). Las etiquetas y rótulos
son originales (sin marcas reales).

Convenciones (igual que tools/blender_props.py): una malla por objeto, Y arriba en
Godot, el "frente" mira a -Z de Godot (+Y de Blender).
"""
import math
import os
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_props as bp      # noqa: E402  (mat, revolve, box, tube, finish, clear, _noise, _save)

OUT = bp.OUT
ONLY = set(sys.argv[2:])
TEX = bp.TEX


# ------------------------------------------------------------------ texturas con dibujo (PIL)

def _img(name, w, h, draw_fn, bg=(255, 255, 255)):
    from PIL import Image, ImageDraw, ImageFont
    im = Image.new("RGB", (w, h), bg)
    d = ImageDraw.Draw(im)
    draw_fn(im, d, ImageFont)
    p = os.path.join(TEX, name + ".png")
    im.save(p)
    img = bpy.data.images.load(p)
    img.pack()
    return img


def _font(ImageFont, size, bold=True):
    for f in ("/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf",
              "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf"):
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()


def _sans(ImageFont, size):
    for f in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"):
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()


def _center(d, cx, y, text, font, fill):
    bb = d.textbbox((0, 0), text, font=font)
    d.text((cx - (bb[2] - bb[0]) / 2, y), text, font=font, fill=fill)


# ------------------------------------------------------------------ geometría auxiliar

def uv_sphere(name, r, loc, scale, material, segs=24, rings=14, rot=None):
    bm = bmesh.new()
    bm.loops.layers.uv.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=r, calc_uvs=True)
    ob = bp.obj_from_bm(bm, name, material)
    for p in ob.data.polygons:
        p.use_smooth = True
    ob.scale = scale
    if rot is not None:
        ob.rotation_euler = rot
    ob.location = loc
    return ob


def cone(name, r0, r1, h, loc, material, segs=12, rot=(0, 0, 0)):
    ob = bp.revolve([(0.0, 0.0), (r0, 0.0), (r1, h), (0.0, h)], segs, name, material)
    ob.location = loc
    ob.rotation_euler = rot
    return ob


def grid_cloth(name, w, h, nx, ny, disp, material, origin=(0, 0, 0)):
    """Tela de w x h en el plano XZ con desplazamiento en Y (disp(u, v) -> y)."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new()
    vs = [[bm.verts.new((origin[0] + w * i / nx, origin[1] + disp(i / nx, j / ny), origin[2] + h * j / ny))
           for i in range(nx + 1)] for j in range(ny + 1)]
    for j in range(ny):
        for i in range(nx):
            f = bm.faces.new((vs[j][i], vs[j][i + 1], vs[j + 1][i + 1], vs[j + 1][i]))
            for l, (a, b) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                l[uv].uv = (a / nx, b / ny)
    ob = bp.obj_from_bm(bm, name, material)
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def textured_box(name, size, loc, faces_mat, uvs=None):
    """Caja con un material por cara: faces_mat = {'+x':m, '-x':m, '+y':m, '-y':m, '+z':m, '-z':m}
    y UV completas (0..1) en cada cara."""
    sx, sy, sz = (s / 2 for s in size)
    me = bpy.data.meshes.new(name)
    P = lambda a, b, c: (loc[0] + a * sx, loc[1] + b * sy, loc[2] + c * sz)
    quads = {
        "+x": [P(1, -1, -1), P(1, 1, -1), P(1, 1, 1), P(1, -1, 1)],
        "-x": [P(-1, 1, -1), P(-1, -1, -1), P(-1, -1, 1), P(-1, 1, 1)],
        "+y": [P(1, 1, -1), P(-1, 1, -1), P(-1, 1, 1), P(1, 1, 1)],
        "-y": [P(-1, -1, -1), P(1, -1, -1), P(1, -1, 1), P(-1, -1, 1)],
        "+z": [P(-1, -1, 1), P(1, -1, 1), P(1, 1, 1), P(-1, 1, 1)],
        "-z": [P(-1, 1, -1), P(1, 1, -1), P(1, -1, -1), P(-1, -1, -1)],
    }
    verts, faces, mats = [], [], []
    order = list(quads.keys())
    used = []
    for k in order:
        i0 = len(verts)
        verts += quads[k]
        faces.append((i0, i0 + 1, i0 + 2, i0 + 3))
        m = faces_mat[k]
        if m not in used:
            used.append(m)
        mats.append(used.index(m))
    me.from_pydata(verts, [], faces)
    uvl = me.uv_layers.new()
    for fi, poly in enumerate(me.polygons):
        for k, li in enumerate(poly.loop_indices):
            uvl.data[li].uv = ((0, 0), (1, 0), (1, 1), (0, 1))[k]
        poly.material_index = mats[fi]
    for m in used:
        me.materials.append(m)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    md = ob.modifiers.new("bev", "BEVEL")
    md.width = 0.003
    md.segments = 2
    return ob


# ------------------------------------------------------------------ objetos

def make_vino():
    bp.clear()
    glass = bp.mat("vidrio_verde", (0.05, 0.16, 0.06), rough=0.08, metal=0.1, alpha=0.88)

    def label(im, d, F):
        w, h = im.size
        d.rectangle((0, 0, w, h), fill=(236, 226, 196))
        d.rectangle((0, 18, w, 26), fill=(120, 20, 30))
        d.rectangle((0, h - 26, w, h - 18), fill=(120, 20, 30))
        cx = w * 0.25          # el frente de la etiqueta en un cuarto de la vuelta
        _center(d, cx, 52, "BODEGA", _font(F, 30, False), (60, 40, 30))
        _center(d, cx, 92, "TINTO", _font(F, 74), (120, 20, 30))
        _center(d, cx, 182, "de la Sierra", _font(F, 34, False), (60, 40, 30))
        d.ellipse((cx - 26, 232, cx + 26, 284), outline=(150, 110, 40), width=4)
        _center(d, cx, 242, "G", _font(F, 30), (150, 110, 40))
        _center(d, w * 0.75, 120, "Cosecha 2026  ·  13,5 % vol  ·  75 cl", _font(F, 22, False), (60, 40, 30))
    lab = bp.mat("etiqueta_vino", rough=0.7, img=_img("etiqueta_vino", 1024, 320, label))
    caps = bp.mat("capsula", (0.42, 0.04, 0.1), rough=0.35, metal=0.6)
    wine = bp.mat("vino", (0.18, 0.0, 0.03), rough=0.1)
    prof = [(0.0, 0.0), (0.036, 0.0), (0.038, 0.004), (0.038, 0.205), (0.034, 0.235), (0.022, 0.262),
            (0.0135, 0.285), (0.0135, 0.33), (0.0155, 0.335), (0.0155, 0.34), (0.0, 0.34)]
    body = bp.revolve(prof, 32, "botella", glass)
    # fondo picado (dentro)
    liquid = bp.revolve([(0.0, 0.01), (0.034, 0.01), (0.034, 0.19), (0.0, 0.19)], 24, "vino", wine)
    band = bp.revolve([(0.0385, 0.06), (0.0385, 0.165)], 48, "etiqueta", lab, cap=False)
    cap = bp.revolve([(0.0142, 0.29), (0.0162, 0.29), (0.0162, 0.342), (0.0, 0.344)], 24, "capsula", caps)
    bp.finish("item_vino", [body, liquid, band, cap], "item_vino.glb")


def make_leche():
    bp.clear()

    def front(im, d, F):
        w, h = im.size
        d.rectangle((0, 0, w, h), fill=(246, 246, 244))
        d.rectangle((0, int(h * 0.42), w, int(h * 0.78)), fill=(30, 80, 190))
        for k in range(5):
            d.ellipse((k * w / 4 - 40, int(h * 0.36), k * w / 4 + 40, int(h * 0.46)), fill=(30, 80, 190))
        _center(d, w / 2, int(h * 0.08), "LECHE", _sans(F, 92), (30, 80, 190))
        _center(d, w / 2, int(h * 0.22), "DE SALVA", _sans(F, 64), (200, 30, 40))
        _center(d, w / 2, int(h * 0.5), "ENTERA", _sans(F, 70), (255, 255, 255))
        _center(d, w / 2, int(h * 0.63), "1 L · de la Sierra", _sans(F, 34), (230, 236, 255))
        _center(d, w / 2, int(h * 0.86), "¡Agítese antes de lanzar!", _sans(F, 26), (30, 80, 190))
    lab = bp.mat("leche_frente", rough=0.6, img=_img("leche_frente", 512, 1024, front))
    side = bp.mat("leche_lado", (0.12, 0.31, 0.75), rough=0.6)
    white = bp.mat("leche_blanco", (0.95, 0.95, 0.94), rough=0.6)
    ob = textured_box("carton", (0.07, 0.1, 0.2), (0, 0, 0.1),
                      {"+x": side, "-x": side, "+y": lab, "-y": lab, "+z": white, "-z": white})
    capm = bp.mat("tapon", (0.1, 0.45, 0.9), rough=0.4)
    cap = bp.revolve([(0.0, 0.2), (0.016, 0.2), (0.016, 0.218), (0.014, 0.222), (0.0, 0.222)], 20, "tapon", capm)
    cap.location = (0.0, -0.02, 0.0)
    bp.finish("item_leche", [ob, cap], "item_leche.glb")


def make_ojo():
    bp.clear()

    def eye(im, d, F):
        w, h = im.size
        arr = np.array(im).astype(np.float32)
        y = np.arange(h)[:, None] / h      # 0 = arriba de la imagen = polo +Z de la esfera
        x = np.arange(w)[None, :] / w
        # blanco amarillento con venas rojas que van hacia el iris
        base = np.array([238, 232, 214], np.float32)
        arr[:] = base
        rng = np.random.default_rng(3)
        vein = np.zeros((h, w), np.float32)
        for k in range(26):
            x0 = rng.random()
            amp = rng.uniform(0.005, 0.02)
            ph = rng.uniform(0, 6.28)
            xs = x0 + amp * np.sin(y * 40 + ph)
            dist = np.abs(((x - xs) + 0.5) % 1.0 - 0.5)
            wdt = 0.0025 + 0.004 * (y > 0.5) * (y - 0.5)
            vein = np.maximum(vein, np.clip(1 - dist / wdt, 0, 1) * (y > 0.16))
        arr = arr * (1 - vein[..., None] * 0.8) + np.array([170, 10, 12], np.float32) * vein[..., None] * 0.8
        # iris verde fosforito con estrías y pupila
        iris = y < 0.2
        stri = 0.75 + 0.25 * np.sin(x * 6.28 * 60)
        col = np.array([40, 200, 60], np.float32)[None, None] * stri[..., None] * (0.5 + 2.5 * y[..., None])
        arr = np.where(iris[..., None], np.broadcast_to(col, arr.shape), arr)
        ring = (y > 0.185) & (y < 0.2)
        arr = np.where(ring[..., None], np.array([10, 40, 10], np.float32), arr)
        arr = np.where((y < 0.08)[..., None], np.array([5, 5, 5], np.float32), arr)
        from PIL import Image as _I
        im.paste(_I.fromarray(np.clip(arr, 0, 255).astype(np.uint8)))
    em = bp.mat("ojo", rough=0.15, img=_img("ojo", 1024, 512, eye))
    ball = uv_sphere("ojo", 0.13, (0, 0, 0), (1, 1, 1), em, 40, 24, rot=(-math.pi / 2, 0, 0))
    nerve_m = bp.mat("nervio", (0.6, 0.08, 0.1), rough=0.5)
    nerve = bp.tube("nervio", [(0, -0.11, 0), (0.01, -0.2, -0.03), (-0.01, -0.27, -0.09), (0.02, -0.3, -0.16)], 0.022, nerve_m)
    bp.finish("item_ojo", [ball, nerve], "item_ojo.glb")


def make_bandera():
    bp.clear()

    def flag(im, d, F):
        w, h = im.size
        cols = [(228, 30, 30), (255, 140, 0), (255, 230, 30), (30, 150, 50), (40, 80, 215), (130, 40, 150)]
        for k, c in enumerate(cols):
            d.rectangle((0, k * h / 6, w, (k + 1) * h / 6), fill=c)
        cx, cy, r = w * 0.5, h * 0.4, h * 0.2
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=(255, 255, 255), width=int(h * 0.05))
        d.rectangle((cx - h * 0.025, cy + r, cx + h * 0.025, cy + r + h * 0.28), fill=(255, 255, 255))
        d.rectangle((cx - h * 0.11, cy + r + h * 0.1, cx + h * 0.11, cy + r + h * 0.15), fill=(255, 255, 255))
    fm = bp.mat("bandera", rough=0.85, img=_img("bandera", 1024, 600, flag))
    pole_m = bp.mat("mastil", (0.75, 0.75, 0.78), rough=0.3, metal=0.8)
    pole = bp.revolve([(0.0, 0.0), (0.013, 0.0), (0.012, 1.1), (0.022, 1.11), (0.0, 1.14)], 12, "mastil", pole_m)
    cloth = grid_cloth("tela", 0.62, 0.38, 24, 10, lambda u, v: 0.03 * math.sin(u * 7.0 + v * 1.5) * u, fm, origin=(0.012, 0.0, 0.72))
    bp.finish("item_bandera", [pole, cloth], "item_bandera.glb")


def make_vaca(kind):
    """Vaca a escala 1 (cuerpo de 1 m); Godot la escala como el modelo procedural."""
    bp.clear()
    sad = kind == "patetica"
    holy = kind == "sagrada"
    if kind == "juguete":
        skin = bp.mat("piel", (0.95, 0.95, 0.93), rough=0.25)            # plástico brillante
        spot = bp.mat("mancha", (0.04, 0.04, 0.04), rough=0.25)
    elif sad:
        skin = bp.mat("piel", (0.55, 0.5, 0.45), rough=0.9)
        spot = bp.mat("mancha", (0.3, 0.26, 0.22), rough=0.9)
    else:
        skin = bp.mat("piel", (1.0, 0.76, 0.28), rough=0.25, metal=1.0)
        spot = bp.mat("mancha", (0.9, 0.62, 0.15), rough=0.3, metal=1.0)
    pink = bp.mat("hocico", (0.93, 0.6, 0.62), rough=0.5)
    dark = bp.mat("pezuna", (0.08, 0.07, 0.06), rough=0.4)
    horn = bp.mat("cuerno", (0.92, 0.88, 0.75) if not holy else (1.0, 0.95, 0.7), rough=0.35, metal=0.9 if holy else 0.0)
    thin = 0.62 if sad else 1.0
    objs = []
    # cuerpo (mira a +Y de Blender = -Z de Godot)
    objs.append(uv_sphere("cuerpo", 0.5, (0, 0, 0.66), (0.5 * thin, 1.0, 0.44 * thin), skin, 32, 18))
    if sad:
        for k in range(6):
            objs.append(uv_sphere("costilla", 0.5, (0, -0.15 + k * 0.08, 0.64), (0.26, 0.03, 0.2), skin, 16, 8))
    # cuello y cabeza (gacha si es la patética)
    hz = 0.68 if sad else 0.92
    hy = 0.55 if sad else 0.58
    objs.append(uv_sphere("cuello", 0.5, (0, 0.38, 0.75 if not sad else 0.68), (0.28 * thin, 0.36, 0.3 * thin), skin, 20, 12))
    objs.append(uv_sphere("cabeza", 0.5, (0, hy, hz), (0.28, 0.4, 0.3), skin, 24, 14, rot=(0.5 if sad else -0.15, 0, 0)))
    sy, sz = hy + 0.2, hz - (0.12 if sad else 0.06)
    objs.append(uv_sphere("hocico", 0.5, (0, sy, sz), (0.26, 0.16, 0.18), pink, 20, 12))
    for x in (-1, 1):
        objs.append(uv_sphere("narina", 0.5, (x * 0.05, sy + 0.075, sz + 0.01), (0.035, 0.02, 0.03), dark, 8, 6))
        objs.append(uv_sphere("ojo", 0.5, (x * 0.12, hy + 0.08, hz + 0.08), (0.05, 0.05, 0.05), dark, 10, 8))
        objs.append(uv_sphere("oreja", 0.5, (x * 0.2, hy - 0.04, hz + 0.05), (0.16, 0.05, 0.08), skin, 12, 8,
                              rot=(0, x * (0.7 if sad else -0.25), 0)))
        objs.append(cone("cuerno", 0.03, 0.008, 0.16, (x * 0.1, hy - 0.04, hz + 0.12), horn, 10, rot=(0, x * -0.6, 0)))
    if sad:
        tear = bp.mat("lagrima", (0.5, 0.8, 1.0), rough=0.05, emit=(0.4, 0.7, 1.0))
        objs.append(uv_sphere("lagrima", 0.5, (0.13, hy + 0.1, hz - 0.01), (0.025, 0.025, 0.04), tear, 10, 8))
    # patas con pezuña
    for px in (-1, 1):
        for py in (-1, 1):
            x, y = px * 0.16 * thin, py * 0.36
            objs.append(bp.revolve([(0.0, 0.0), (0.055 * thin, 0.0), (0.05 * thin, 0.06), (0.045 * thin, 0.3),
                                    (0.07 * thin, 0.5), (0.0, 0.55)], 12, "pata", skin))
            objs[-1].location = (x, y, 0.0)
            objs.append(bp.revolve([(0.0, 0.0), (0.06 * thin, 0.0), (0.056 * thin, 0.06), (0.0, 0.06)], 12, "pezuna", dark))
            objs[-1].location = (x, y, 0.0)
    objs.append(uv_sphere("ubre", 0.5, (0, -0.18, 0.42), (0.2, 0.22, 0.14 * thin), pink, 16, 10))
    for x in (-1, 1):
        for y in (-1, 1):
            objs.append(cone("pezon", 0.015, 0.01, 0.05, (x * 0.05, -0.18 + y * 0.05, 0.31), pink, 8))
    objs.append(bp.tube("rabo", [(0, -0.48, 0.8), (0.02, -0.56, 0.6), (0.0, -0.58, 0.4)], 0.012, skin))
    objs.append(uv_sphere("borla", 0.5, (0.0, -0.58, 0.37), (0.04, 0.04, 0.07), spot if not holy else skin, 8, 6))
    if not holy:
        # manchas (parches abombados pegados al cuerpo)
        for (x, y, z, sx, sy_, sz_) in ((0.22, 0.12, 0.72, 0.1, 0.24, 0.18), (-0.21, -0.2, 0.66, 0.1, 0.2, 0.22),
                                        (0.2, -0.3, 0.6, 0.1, 0.16, 0.14), (-0.12, 0.3, 0.8, 0.12, 0.14, 0.12),
                                        (0.0, -0.05, 0.86, 0.18, 0.2, 0.06)):
            objs.append(uv_sphere("mancha", 0.5, (x * thin, y, z), (sx, sy_, sz_), spot, 12, 8))
    bp.finish("item_vaca_" + kind, objs, "item_vaca_%s.glb" % kind)


def make_pepino():
    bp.clear()
    n = 256
    v = bp._noise(n, n, 6) * 0.5 + bp._noise(n, n, 30) * 0.5
    yy, xx = np.mgrid[0:n, 0:n]
    stripe = 0.5 + 0.5 * np.sin(xx / n * 6.28 * 7 + v * 3)
    col = np.stack([30 + 40 * stripe * v, 70 + 60 * stripe, 22 + 20 * stripe], -1) * (0.8 + 0.4 * v[..., None])
    dots = (np.random.default_rng(5).random((n, n)) < 0.01)
    col[dots] = (150, 180, 90)
    img = bp._save("pepino_piel", col)
    m = bp.mat("pepino", rough=0.45, img=img)
    prof = [(0.0, -0.17), (0.02, -0.168), (0.036, -0.15), (0.044, -0.1), (0.046, 0.0), (0.043, 0.1), (0.034, 0.15),
            (0.018, 0.168), (0.0, 0.172)]
    ob = bp.revolve(prof, 20, "pepino", m)
    # bultitos irregulares
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    rng = np.random.default_rng(9)
    for vtx in bm.verts:
        r = Vector((vtx.co.x, vtx.co.y, 0)).length
        if r > 0.02:
            k = 1.0 + 0.06 * (rng.random() - 0.5) + 0.04 * math.sin(vtx.co.z * 60)
            vtx.co.x *= k
            vtx.co.y *= k
    bm.to_mesh(ob.data)
    bm.free()
    ob.rotation_euler = (0, math.pi / 2, 0)        # a lo largo de X
    stem_m = bp.mat("rabito", (0.35, 0.3, 0.12), rough=0.7)
    stem = cone("rabito", 0.008, 0.004, 0.02, (0.17, 0, 0), stem_m, 8, rot=(0, math.pi / 2, 0))
    bp.finish("item_pepino", [ob, stem], "item_pepino.glb")


def make_tele():
    """Tele de tubo de los 80 (frente a -Z de Godot): carcasa con canto redondeado, pantalla
    abombada con nieve, mandos y antena de cuernos."""
    bp.clear()
    plastic = bp.mat("carcasa", (0.22, 0.2, 0.18), rough=0.45)
    wood = bp.mat("madera", rough=0.5, img=bp.tex_wood("madera_tele", (110, 70, 38)))
    n = 256
    snow = (np.random.default_rng(1).random((n, n)) * 200 + 30)
    snow = np.stack([snow * 0.9, snow, snow * 1.05], -1)
    scr = bp.mat("pantalla", (0.6, 0.7, 0.65), rough=0.05, img=bp._save("nieve", snow), emit=(0.5, 0.65, 0.6))
    silver = bp.mat("plata", (0.8, 0.8, 0.82), rough=0.25, metal=0.9)
    dark = bp.mat("negro", (0.03, 0.03, 0.03), rough=0.5)
    objs = [bp.box("caja", (0.46, 0.34, 0.36), (0, 0.0, 0.0), wood, bevel=0.025)]
    objs.append(bp.box("frente", (0.44, 0.02, 0.34), (0, 0.17, 0.0), plastic, bevel=0.01))
    objs.append(bp.box("culo", (0.3, 0.16, 0.24), (0, -0.24, -0.01), plastic, bevel=0.03))
    # pantalla abombada
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new()
    nx, nz = 12, 10
    W, H = 0.32, 0.25
    vs = []
    for j in range(nz + 1):
        row = []
        for i in range(nx + 1):
            u, v = i / nx, j / nz
            x, z = (u - 0.5) * W - 0.04, (v - 0.5) * H + 0.01
            bulge = 0.025 * (1 - (2 * u - 1) ** 2) * (1 - (2 * v - 1) ** 2)
            row.append(bm.verts.new((x, 0.181 + bulge, z)))
        vs.append(row)
    for j in range(nz):
        for i in range(nx):
            f = bm.faces.new((vs[j][i + 1], vs[j][i], vs[j + 1][i], vs[j + 1][i + 1]))
            for l, (a, b) in zip(f.loops, ((i + 1, j), (i, j), (i, j + 1), (i + 1, j + 1))):
                l[uvl].uv = (a / nx, b / nz)
    screen = bp.obj_from_bm(bm, "pantalla", scr)
    for p in screen.data.polygons:
        p.use_smooth = True
    objs.append(screen)
    for k in range(2):
        objs.append(cone("mando", 0.018, 0.016, 0.02, (0.17, 0.18, 0.06 - k * 0.07), dark, 14, rot=(-math.pi / 2, 0, 0)))
    objs.append(bp.box("rejilla", (0.05, 0.005, 0.06), (0.17, 0.182, -0.1), dark, bevel=0))
    objs.append(bp.box("base_antena", (0.08, 0.06, 0.03), (0.0, -0.05, 0.195), dark, bevel=0.005))
    for s in (-1, 1):
        objs.append(bp.tube("antena", [(0.01 * s, -0.05, 0.2), (0.12 * s, -0.06, 0.38), (0.2 * s, -0.07, 0.5)], 0.004, silver))
        objs.append(uv_sphere("punta", 0.5, (0.2 * s, -0.07, 0.5), (0.012, 0.012, 0.012), silver, 8, 6))
    bp.finish("item_tele", objs, "item_tele.glb")


def make_cubata():
    bp.clear()
    glass = bp.mat("vaso", (0.85, 0.92, 0.95), rough=0.03, alpha=0.28)
    milk = bp.mat("leche", (0.95, 0.93, 0.86), rough=0.3)
    ice = bp.mat("hielo", (0.9, 0.97, 1.0), rough=0.05, alpha=0.55)
    straw = bp.mat("pajita", (0.9, 0.12, 0.18), rough=0.4)
    lemon = bp.mat("limon", (0.85, 0.85, 0.2), rough=0.5)
    objs = [bp.revolve([(0.0, 0.0), (0.038, 0.0), (0.04, 0.012), (0.045, 0.16), (0.043, 0.16), (0.038, 0.014), (0.0, 0.014)],
                       28, "vaso", glass, cap=False)]
    objs.append(bp.revolve([(0.0, 0.014), (0.037, 0.014), (0.041, 0.125), (0.0, 0.125)], 24, "leche", milk))
    rng = np.random.default_rng(2)
    for k in range(3):
        c = bp.box("hielo", (0.026, 0.026, 0.026), (rng.uniform(-0.012, 0.012), rng.uniform(-0.012, 0.012), 0.12 + k * 0.012), ice, bevel=0.004)
        c.rotation_euler = tuple(rng.uniform(0, 1, 3))
        objs.append(c)
    objs.append(bp.tube("pajita", [(0.01, 0.0, 0.03), (0.018, 0.005, 0.15), (0.03, 0.01, 0.2)], 0.0035, straw))
    sl = bp.revolve([(0.0, -0.003), (0.03, -0.003), (0.03, 0.003), (0.0, 0.003)], 16, "rodaja", lemon)
    sl.rotation_euler = (math.pi / 2, 0, 0.3)
    sl.location = (-0.04, 0.0, 0.155)
    objs.append(sl)
    bp.finish("item_cubata", objs, "item_cubata.glb")


def make_cabina():
    """Cabina telefónica española de los 80-90. Planta 1 x 1 m, abierta por +Y de Blender
    (-Z de Godot); el teléfono en la pared del fondo."""
    bp.clear()
    alu = bp.mat("aluminio", (0.7, 0.71, 0.72), rough=0.35, metal=0.85)
    steel = bp.mat("chapa", (0.55, 0.56, 0.57), rough=0.5, metal=0.7)
    glass = bp.mat("cristal", (0.75, 0.85, 0.9), rough=0.05, alpha=0.3)
    base = bp.mat("zocalo", (0.3, 0.3, 0.31), rough=0.8)

    def sign(im, d, F):
        w, h = im.size
        d.rectangle((0, 0, w, h), fill=(0, 92, 160))
        d.rectangle((0, 0, w, 8), fill=(220, 225, 230)); d.rectangle((0, h - 8, w, h), fill=(220, 225, 230))
        _center(d, w / 2, h * 0.2, "TELÉFONO", _sans(F, int(h * 0.55)), (255, 255, 255))
    sm = bp.mat("rotulo", rough=0.4, img=_img("rotulo_cabina", 1024, 160, sign), emit=(0.25, 0.35, 0.5))
    phone_body = bp.mat("telefono", (0.42, 0.44, 0.46), rough=0.4, metal=0.3)
    phone_face = bp.mat("frontal", (0.08, 0.25, 0.5), rough=0.4)
    black = bp.mat("negro", (0.02, 0.02, 0.02), rough=0.4)

    def panel(im, d, F):
        w, h = im.size
        d.rectangle((0, 0, w, h), fill=(26, 66, 130))
        d.rectangle((40, 40, w - 40, 130), fill=(120, 160, 90))          # pantalla LCD
        d.text((60, 62), "INTRODUZCA MONEDAS", font=_sans(F, 26), fill=(20, 40, 20))
        keys = "123456789*0#"
        for k, ch in enumerate(keys):
            x = 70 + (k % 3) * 110
            y = 180 + (k // 3) * 90
            d.rounded_rectangle((x, y, x + 80, y + 66), 10, fill=(210, 212, 214))
            _center(d, x + 40, y + 10, ch, _sans(F, 40), (30, 30, 30))
        d.rectangle((w - 120, 190, w - 70, 380), fill=(15, 15, 18))      # ranura de monedas/tarjeta
        d.text((60, h - 80), "TELÉFONO PÚBLICO", font=_sans(F, 30), fill=(230, 235, 240))
    pf = bp.mat("teclado", rough=0.4, img=_img("teclado", 512, 600, panel))
    objs = []
    H = 2.25
    objs.append(bp.box("zocalo", (1.04, 1.04, 0.1), (0, 0, 0.05), base, bevel=0.01))
    for x in (-0.48, 0.48):
        for y in (-0.48, 0.48):
            objs.append(bp.box("poste", (0.06, 0.06, H), (x, y, 0.1 + H / 2), alu, bevel=0.008))
    # tres lados: chapa abajo, cristal con travesaño, perfil arriba
    for (cx, cy, sx, sy) in ((-0.48, 0, 0.03, 0.9), (0.48, 0, 0.03, 0.9), (0, -0.48, 0.9, 0.03)):
        objs.append(bp.box("chapa", (sx, sy, 0.75), (cx, cy, 0.48), steel, bevel=0.004))
        g = bp.box("cristal", (sx * 0.4 if sx < 0.1 else sx, sy * 0.4 if sy < 0.1 else sy, 1.42), (cx, cy, 1.58), glass, bevel=0)
        objs.append(g)
        for z in (0.86, 1.6, 2.3):
            objs.append(bp.box("perfil", (sx + 0.01 if sx < 0.1 else sx, sy + 0.01 if sy < 0.1 else sy, 0.05), (cx, cy, z), alu, bevel=0.004))
    # techo con rótulo azul en las cuatro caras
    objs.append(bp.box("techo", (1.08, 1.08, 0.06), (0, 0, H + 0.13), alu, bevel=0.01))
    objs.append(bp.box("techo2", (1.0, 1.0, 0.05), (0, 0, H + 0.48), alu, bevel=0.01))
    sign_box = textured_box("rotulo", (1.02, 1.02, 0.28), (0, 0, H + 0.3),
                            {"+x": sm, "-x": sm, "+y": sm, "-y": sm, "+z": alu, "-z": alu})
    objs.append(sign_box)
    # teléfono público en la pared del fondo (mirando a +Y)
    objs.append(bp.box("caja_tel", (0.32, 0.12, 0.52), (0, -0.4, 1.38), phone_body, bevel=0.02))
    face = textured_box("frontal", (0.26, 0.01, 0.42), (0.0, -0.335, 1.38),
                        {"+x": phone_face, "-x": phone_face, "+y": pf, "-y": phone_face, "+z": phone_face, "-z": phone_face})
    objs.append(face)
    objs.append(bp.box("repisa", (0.36, 0.16, 0.03), (0, -0.37, 1.08), steel, bevel=0.005))
    objs.append(bp.box("horquilla", (0.06, 0.05, 0.2), (-0.2, -0.36, 1.45), phone_body, bevel=0.01))
    hs = bp.tube("auricular", [(-0.2, -0.32, 1.32), (-0.215, -0.31, 1.45), (-0.2, -0.32, 1.58)], 0.022, black)
    objs.append(hs)
    for z in (1.32, 1.58):
        objs.append(uv_sphere("capsula", 0.5, (-0.2, -0.305, z), (0.05, 0.035, 0.05), black, 12, 8))
    objs.append(bp.tube("cable", [(-0.2, -0.33, 1.3), (-0.24, -0.33, 1.2), (-0.21, -0.34, 1.15), (-0.17, -0.345, 1.2)], 0.008, steel))
    # guía telefónica sobre la repisa
    gm = bp.mat("guia", (0.9, 0.8, 0.2), rough=0.8)
    objs.append(bp.box("guia", (0.2, 0.12, 0.035), (0.05, -0.37, 1.115), gm, bevel=0.003))
    bp.finish("cabina", objs, "cabina.glb")


BUILD = {"vino": make_vino, "leche": make_leche, "ojo": make_ojo, "bandera": make_bandera,
         "vaca_juguete": lambda: make_vaca("juguete"), "vaca_patetica": lambda: make_vaca("patetica"),
         "vaca_sagrada": lambda: make_vaca("sagrada"), "pepino": make_pepino, "tele": make_tele,
         "cubata": make_cubata, "cabina": make_cabina}

if __name__ == "__main__":
    for k, fn in BUILD.items():
        if not ONLY or k in ONLY:
            fn()
    print("hecho")
