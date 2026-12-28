"""Edificios singulares de Guadalix modelados en Blender (bpy) a partir de fotos públicas
(Google Imágenes, dic. 2026) y de las medidas que ya usa el juego.

    pip install bpy
    python3 tools/blender_buildings.py assets/props [nombre ...]

Sale un GLB por edificio en assets/props/ ("piel" exterior: muros con huecos y
retranqueos, recercados, cornisas, balcones, tejados...). Godot los coloca con
`Props.instance()`; la colisión y los interiores siguen siendo los del juego.

Ejes: Blender X = Godot X, Blender Y = -Godot Z, Blender Z = arriba. La fachada
principal ("front" de Interiors.shell) va de x=-w/2 a x=+w/2 en y=0 y el edificio
crece hacia +Y (= -Z de Godot). Las coordenadas u de los huecos coinciden con
las "t" de las puertas de shell().

Referencias (lo que se ha copiado de cada foto):
  ayuntamiento  sillería de granito, 2 plantas, 5 calles; balcón corrido de forja
                en la planta noble; rejas abajo; puerta central roja; cornisa con
                canecillos; tejado de teja a cuatro aguas; espadaña de ladrillo
                rojo con reloj y campana.
  iglesia       San Juan Bautista: torre de sillería de 3 cuerpos con dos huecos de
                medio punto por cara, pináculos en las esquinas y puerta de arco con
                arquivoltas en su base; nave encalada en crema con contrafuertes de
                granito y cabecera poligonal.
  polideportivo bloque de hormigón gris, pilastras, franja alta de ventanas amarillas,
                aletas de hormigón en el testero, zócalo de mampostería, cubierta
                de chapa a dos aguas con canto blanco, puertas rojas.
  lantica       esquina de ladrillo ocre con paños de piedra entre huecos, alero de
                madera con canecillos, balcones de forja, balcón de madera en la esquina.
  casa_juventud dos plantas de revoco ocre, faldón inclinado de chapa roja, ventanas
                apaisadas blancas, cuerpo de entrada acristalado con perfiles rojos.
  tanatorio     planta baja de cubierta plana, aplacado beige en bandas, carpintería
                bronce, porche con columnas blancas redondas y techo de lamas.
"""
import json
import math
import os
import sys

import bpy
import numpy as np

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/props"
ONLY = set(sys.argv[2:])
TEX = "/tmp/bld_tex"
os.makedirs(OUT, exist_ok=True)
os.makedirs(TEX, exist_ok=True)
rng = np.random.default_rng(11)
HERE = os.path.dirname(os.path.abspath(__file__))
TOWN = json.load(open(os.path.join(HERE, "..", "data", "town.json")))


# =============================================================== texturas

def noise(h, w, scale, octaves=4, seed=None):
    r = np.random.default_rng(seed) if seed is not None else rng
    out = np.zeros((h, w), np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        s = max(2, int(scale * 2 ** o))
        g = r.random((s, s)).astype(np.float32)
        g = np.pad(g, ((0, 1), (0, 1)), mode="wrap")     # repetible
        ys = np.linspace(0, s, h, endpoint=False)
        xs = np.linspace(0, s, w, endpoint=False)
        y0 = ys.astype(int); x0 = xs.astype(int)
        fy = (ys - y0)[:, None]; fx = (xs - x0)[None, :]
        fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
        a = g[y0][:, x0]; b = g[y0][:, x0 + 1]; c = g[y0 + 1][:, x0]; d = g[y0 + 1][:, x0 + 1]
        out += amp * ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy)
        tot += amp
        amp *= 0.5
    return out / tot


def normal_from_height(hm, strength):
    dx = (np.roll(hm, -1, 1) - np.roll(hm, 1, 1)) * 0.5
    dy = (np.roll(hm, -1, 0) - np.roll(hm, 1, 0)) * 0.5
    nx = -dx * strength
    ny = dy * strength          # filas hacia abajo, v hacia arriba (convención OpenGL/glTF)
    nz = np.ones_like(hm)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / ln, ny / ln, nz / ln], -1) * 127.5 + 127.5


_imgs = {}


def save_img(name, arr, non_color=False):
    from PIL import Image
    p = os.path.join(TEX, name + ".png")
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(p)
    img = bpy.data.images.load(p)
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    img.pack()
    return img


def texture(name):
    """Devuelve (color, normal) para una textura con nombre (en caché)."""
    if name in _imgs:
        return _imgs[name]
    fn = TEXTURES[name]
    col, hgt, strength = fn()
    pair = (save_img(name, col), save_img(name + "_n", normal_from_height(hgt, strength), True))
    _imgs[name] = pair
    return pair


def _speckle(n, dens, seed):
    r = np.random.default_rng(seed)
    return (r.random((n, n)) < dens).astype(np.float32)


def t_sillar(base=(178, 170, 154), rows=5, seed=1):
    """Sillería de granito: 2 m x 2 m."""
    n = 1024
    r = np.random.default_rng(seed)
    ppm = n / 2.0
    h = np.zeros((n, n), np.float32)
    tint = np.zeros((n, n), np.float32)
    row_h = n // rows
    y = np.arange(n)
    for ri in range(rows):
        ys, ye = ri * row_h, (ri + 1) * row_h
        cuts = [0.0]
        x = r.uniform(0, 0.5)
        cuts = []
        while x < 2.0:
            cuts.append(x)
            x += r.uniform(0.55, 1.15)
        cuts = np.array(cuts) * ppm
        xs = np.arange(n)
        # distancia al corte más cercano (con vuelta)
        dc = np.min(np.abs(((xs[:, None] - cuts[None, :]) + n / 2) % n - n / 2), axis=1)
        idx = np.searchsorted(cuts, xs) % len(cuts)
        dy = np.minimum(y[ys:ye] - ys, ye - 1 - y[ys:ye])
        d = np.minimum(dc[None, :], dy[:, None]).astype(np.float32)
        block = np.clip((d - 3) / 14.0, 0, 1)
        h[ys:ye] = np.sqrt(block) * 0.8
        tv = r.uniform(-0.08, 0.08, len(cuts))
        tint[ys:ye] = tv[idx][None, :] * (block > 0)
    nz = noise(n, n, 6, seed=seed) * 0.6 + noise(n, n, 48, 2, seed=seed + 1) * 0.4
    h += (nz - 0.5) * 0.25 * (h > 0)
    sp = _speckle(n, 0.04, seed) - _speckle(n, 0.03, seed + 9)
    col = np.array(base, np.float32)[None, None] * (0.88 + tint[..., None] + 0.12 * nz[..., None] + 0.08 * sp[..., None])
    joint = (h <= 0.001)[..., None]
    col = np.where(joint, np.array([120, 112, 100], np.float32), col)
    return col, h, 5.0


def t_sillar_oscuro():
    c, h, s = t_sillar((140, 134, 124), 4, seed=5)
    return c, h, s


def t_revoco(base=(222, 206, 170), seed=2):
    n = 512
    v = noise(n, n, 4, seed=seed) * 0.5 + noise(n, n, 32, 3, seed=seed + 1) * 0.5
    stain = noise(n, n, 2, 3, seed=seed + 2)
    col = np.array(base, np.float32)[None, None] * (0.93 + 0.08 * v[..., None] - 0.06 * stain[..., None])
    return col, v * 0.6, 3.0


def t_revoco_ocre():
    return t_revoco((214, 172, 92), seed=4)


def t_ladrillo(base=(196, 150, 84), rows=16, per=4, seed=3, mortar=(176, 166, 146)):
    """Ladrillo visto: 1 m x 1 m (hiladas de 6,25 cm)."""
    n = 1024
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:n, 0:n]
    rh = n / rows
    bw = n / per
    row = (y // rh).astype(int)
    xo = (x + (row % 2) * bw * 0.5) % n
    col_i = (xo // bw).astype(int)
    fy = y - row * rh
    fx = xo - col_i * bw
    d = np.minimum(np.minimum(fy, rh - 1 - fy), np.minimum(fx, bw - 1 - fx))
    brick = np.clip((d - 4) / 5.0, 0, 1)
    bid = row * 97 + col_i * 31
    tv = (r.random(rows * 97 + per * 31 + 200) - 0.5)[bid]
    nz = noise(n, n, 16, 3, seed=seed)
    h = brick * (0.7 + 0.3 * nz)
    c = np.array(base, np.float32)[None, None] * (0.92 + 0.28 * tv[..., None] + 0.12 * nz[..., None])
    c = np.where((brick > 0)[..., None], c, np.array(mortar, np.float32))
    return c, h, 4.0


def t_ladrillo_rojo():
    return t_ladrillo((150, 58, 40), rows=16, per=4, seed=8, mortar=(170, 160, 146))


def t_bloque():
    """Bloque de hormigón gris (40 x 20 cm), 2 m x 2 m."""
    n = 1024
    rows, per = 10, 5
    y, x = np.mgrid[0:n, 0:n]
    rh = n / rows
    bw = n / per
    row = (y // rh).astype(int)
    xo = (x + (row % 2) * bw * 0.5) % n
    ci = (xo // bw).astype(int)
    fy = y - row * rh
    fx = xo - ci * bw
    d = np.minimum(np.minimum(fy, rh - 1 - fy), np.minimum(fx, bw - 1 - fx))
    blk = np.clip((d - 3) / 4.0, 0, 1)
    nz = noise(n, n, 40, 3, seed=6) * 0.6 + noise(n, n, 8, 3, seed=7) * 0.4
    tv = (np.random.default_rng(6).random(rows * 31 + per * 7 + 10) - 0.5)[row * 31 + ci * 7]
    h = blk * (0.6 + 0.4 * nz)
    c = np.array([166, 166, 160], np.float32)[None, None] * (0.9 + 0.1 * tv[..., None] + 0.16 * nz[..., None])
    c = np.where((blk > 0)[..., None], c, np.array([132, 130, 126], np.float32))
    return c, h, 4.0


def _voronoi(n, cells, seed):
    r = np.random.default_rng(seed)
    pts = (np.arange(cells)[:, None, None] * 0 + r.random((cells, cells, 2)))
    y, x = np.mgrid[0:n, 0:n] / n * cells
    gy, gx = y.astype(int), x.astype(int)
    d1 = np.full((n, n), 9.0, np.float32)
    d2 = np.full((n, n), 9.0, np.float32)
    idx = np.zeros((n, n), np.int32)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            cy = (gy + oy) % cells
            cx = (gx + ox) % cells
            p = pts[cy, cx]
            py = gy + oy + p[..., 0]
            px = gx + ox + p[..., 1]
            d = np.sqrt((py - y) ** 2 + (px - x) ** 2)
            closer = d < d1
            d2 = np.where(closer, d1, np.minimum(d2, d))
            idx = np.where(closer, cy * cells + cx, idx)
            d1 = np.where(closer, d, d1)
    return d1, d2, idx


def t_mamposteria():
    """Mampostería de piedra irregular (zócalos), 2 m x 2 m."""
    n = 512
    d1, d2, idx = _voronoi(n, 9, 9)
    edge = np.clip((d2 - d1) * 9.0 - 0.15, 0, 1)
    nz = noise(n, n, 20, 3, seed=10)
    tv = (np.random.default_rng(3).random(81) - 0.5)[idx]
    h = np.sqrt(edge) * (0.7 + 0.3 * nz)
    c = np.array([150, 140, 124], np.float32)[None, None] * (0.85 + 0.35 * tv[..., None] + 0.15 * nz[..., None])
    c = np.where((edge > 0.02)[..., None], c, np.array([96, 92, 86], np.float32))
    return c, h, 6.0


def t_piedra_paños():
    """Paños de piedra rústica de L'Antica (más claros, lajas), 1,5 m."""
    n = 512
    d1, d2, idx = _voronoi(n, 7, 21)
    edge = np.clip((d2 - d1) * 8.0 - 0.1, 0, 1)
    nz = noise(n, n, 24, 3, seed=22)
    tv = (np.random.default_rng(4).random(49) - 0.5)[idx]
    h = np.sqrt(edge) * (0.6 + 0.4 * nz)
    c = np.array([200, 184, 150], np.float32)[None, None] * (0.88 + 0.3 * tv[..., None] + 0.12 * nz[..., None])
    c = np.where((edge > 0.02)[..., None], c, np.array([150, 136, 110], np.float32))
    return c, h, 5.0


def t_teja():
    """Teja árabe: 1 m x 1 m (canales de 20 cm, hiladas de 33 cm)."""
    n = 1024
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    u = (x * 5.0) % 1.0             # 5 tejas por metro (canal+cobija = 0,4 m)
    across = 0.5 + 0.5 * np.cos(2 * np.pi * x * 2.5)    # cobija arriba, canal abajo
    rowf = (1.0 - y) * 3.0
    row = np.floor(rowf)
    along = rowf - row               # 0 abajo de cada hilada -> 1 arriba
    h = across * 0.7 + (1.0 - along) * 0.35
    tid = (np.floor(x * 2.5) * 13 + row * 7).astype(int)
    tv = (np.random.default_rng(12).random(200) - 0.5)[tid % 200]
    nz = noise(n, n, 10, 4, seed=13)
    lich = noise(n, n, 6, 3, seed=14) > 0.66
    c = np.array([168, 84, 52], np.float32)[None, None] * (0.78 + 0.35 * tv[..., None] + 0.15 * nz[..., None])
    c = c * (0.7 + 0.3 * across[..., None])
    c = np.where(lich[..., None], c * 0.6 + np.array([90, 92, 70], np.float32) * 0.4, c)
    return c, h, 7.0


def t_chapa(base=(150, 36, 30), seed=15):
    n = 512
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    rib = np.exp(-(((x * 4.0) % 1.0 - 0.5) ** 2) / 0.002)
    nz = noise(n, n, 6, 3, seed=seed)
    h = rib * 0.8 + nz * 0.05
    c = np.array(base, np.float32)[None, None] * (0.85 + 0.15 * nz[..., None] + 0.12 * rib[..., None])
    return c, h, 4.0


def t_chapa_gris():
    return t_chapa((196, 198, 198), seed=16)


def t_aplacado():
    """Aplacado beige del tanatorio en bandas horizontales: 2,4 m x 2,4 m."""
    n = 1024
    r = np.random.default_rng(17)
    y, x = np.mgrid[0:n, 0:n]
    bands = [0.3, 0.6, 0.3, 0.6, 0.6]        # suman 2,4 m
    ppm = n / 2.4
    edges = np.cumsum([0] + bands) * ppm
    row = np.searchsorted(edges, y, side="right") - 1
    row = np.clip(row, 0, len(bands) - 1)
    fy = y - edges[row]
    bh = np.array(bands)[row] * ppm
    pw = 1.2 * ppm
    xo = (x + (row % 2) * pw * 0.5) % n
    ci = (xo // pw).astype(int)
    fx = xo - ci * pw
    d = np.minimum(np.minimum(fy, bh - 1 - fy), np.minimum(fx, pw - 1 - fx))
    pan = np.clip((d - 2) / 3.0, 0, 1)
    tv = (r.random(400) - 0.5)[(row * 37 + ci * 11) % 400]
    nz = noise(n, n, 30, 3, seed=18)
    h = pan * (0.9 + 0.1 * nz)
    c = np.array([214, 198, 168], np.float32)[None, None] * (0.93 + 0.12 * tv[..., None] + 0.06 * nz[..., None])
    c = np.where((pan > 0)[..., None], c, np.array([150, 140, 122], np.float32))
    return c, h, 3.0


def t_madera():
    n = 512
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    warp = noise(n, n, 3, seed=19) * 30
    g = 0.5 + 0.5 * np.sin((y + warp) * 0.25 + noise(n, n, 8, seed=20) * 5)
    c = np.array([96, 58, 30], np.float32)[None, None] * (0.75 + 0.35 * g[..., None])
    return c, g * 0.3, 2.0


def t_losa():
    """Losas de granito del suelo (plaza, aceras): 2 m x 2 m."""
    n = 1024
    y, x = np.mgrid[0:n, 0:n]
    s = n // 4
    fy = y % s; fx = x % s
    d = np.minimum(np.minimum(fy, s - 1 - fy), np.minimum(fx, s - 1 - fx))
    slab = np.clip((d - 3) / 6.0, 0, 1)
    tv = (np.random.default_rng(23).random(64) - 0.5)[(y // s) * 8 + (x // s)]
    nz = noise(n, n, 12, 4, seed=24)
    sp = _speckle(n, 0.05, 25) - _speckle(n, 0.04, 26)
    c = np.array([168, 162, 152], np.float32)[None, None] * (0.88 + 0.18 * tv[..., None] + 0.1 * nz[..., None] + 0.08 * sp[..., None])
    c = np.where((slab > 0)[..., None], c, np.array([92, 88, 82], np.float32))
    return c, slab * (0.8 + 0.2 * nz), 4.0


TEXTURES = {
    "sillar": t_sillar, "sillar_oscuro": t_sillar_oscuro, "revoco": t_revoco, "revoco_ocre": t_revoco_ocre,
    "ladrillo_ocre": t_ladrillo, "ladrillo_rojo": t_ladrillo_rojo, "bloque": t_bloque, "mamposteria": t_mamposteria,
    "piedra": t_piedra_paños, "teja": t_teja, "chapa_roja": t_chapa, "chapa_gris": t_chapa_gris,
    "aplacado": t_aplacado, "madera": t_madera, "losa": t_losa,
}
# metros que cubre cada textura
TILE = {"sillar": 2.0, "sillar_oscuro": 2.0, "revoco": 2.0, "revoco_ocre": 2.0, "ladrillo_ocre": 1.0,
        "ladrillo_rojo": 1.0, "bloque": 2.0, "mamposteria": 2.0, "piedra": 1.5, "teja": 1.0, "chapa_roja": 2.0,
        "chapa_gris": 2.0, "aplacado": 2.4, "madera": 1.0, "losa": 2.0}


# =============================================================== materiales

class Mat:
    def __init__(self, name, color=(0.8, 0.8, 0.8), rough=0.8, metal=0.0, tex=None, emit=None, emit_k=1.0):
        self.name, self.color, self.rough, self.metal, self.tex = name, color, rough, metal, tex
        self.emit, self.emit_k = emit, emit_k
        self.tile = TILE.get(tex, 1.0)
        self._bm = None

    def blender(self):
        if self._bm:
            return self._bm
        m = bpy.data.materials.new(self.name)
        m.use_nodes = True
        nt = m.node_tree
        b = nt.nodes.get("Principled BSDF")
        b.inputs["Base Color"].default_value = (*self.color, 1)
        b.inputs["Roughness"].default_value = self.rough
        b.inputs["Metallic"].default_value = self.metal
        if self.tex:
            ci, ni = texture(self.tex)
            tc = nt.nodes.new("ShaderNodeTexImage"); tc.image = ci
            nt.links.new(tc.outputs["Color"], b.inputs["Base Color"])
            tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = ni
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
        if self.emit:
            b.inputs["Emission Color"].default_value = (*self.emit, 1)
            b.inputs["Emission Strength"].default_value = self.emit_k
        self._bm = m
        return m


def M():
    """Paleta común (se crea de nuevo para cada edificio, tras vaciar la escena)."""
    return {
        "sillar": Mat("sillar", tex="sillar", rough=0.85),
        "sillar_o": Mat("sillar_oscuro", tex="sillar_oscuro", rough=0.9),
        "revoco": Mat("revoco", tex="revoco", rough=0.92),
        "ocre": Mat("revoco_ocre", tex="revoco_ocre", rough=0.92),
        "lad_ocre": Mat("ladrillo_ocre", tex="ladrillo_ocre", rough=0.85),
        "lad_rojo": Mat("ladrillo_rojo", tex="ladrillo_rojo", rough=0.85),
        "bloque": Mat("bloque", tex="bloque", rough=0.9),
        "mamp": Mat("mamposteria", tex="mamposteria", rough=0.95),
        "piedra": Mat("piedra", tex="piedra", rough=0.9),
        "teja": Mat("teja", tex="teja", rough=0.8),
        "chapa_r": Mat("chapa_roja", tex="chapa_roja", rough=0.5, metal=0.4),
        "chapa_g": Mat("chapa_gris", tex="chapa_gris", rough=0.45, metal=0.5),
        "aplacado": Mat("aplacado", tex="aplacado", rough=0.8),
        "madera": Mat("madera", tex="madera", rough=0.6),
        "hierro": Mat("hierro", (0.03, 0.03, 0.035), rough=0.5, metal=0.7),
        "cristal": Mat("cristal", (0.05, 0.07, 0.09), rough=0.06, metal=0.4),
        "cristal_luz": Mat("cristal_luz", (0.25, 0.2, 0.12), rough=0.1, emit=(1.0, 0.72, 0.42), emit_k=0.9),
        "marco_oscuro": Mat("marco_oscuro", (0.14, 0.09, 0.06), rough=0.55),
        "marco_blanco": Mat("marco_blanco", (0.88, 0.88, 0.86), rough=0.4),
        "marco_bronce": Mat("marco_bronce", (0.22, 0.15, 0.09), rough=0.35, metal=0.6),
        "rojo": Mat("rojo", (0.45, 0.06, 0.05), rough=0.5),
        "amarillo": Mat("amarillo", (0.85, 0.66, 0.08), rough=0.5),
        "blanco": Mat("blanco", (0.9, 0.9, 0.88), rough=0.6),
        "hormigon": Mat("hormigon", (0.7, 0.69, 0.66), rough=0.9, tex=None),
        "esfera": Mat("esfera_reloj", (0.95, 0.94, 0.88), rough=0.4, emit=(1.0, 0.95, 0.8), emit_k=0.25),
        "bronce": Mat("bronce", (0.55, 0.4, 0.18), rough=0.35, metal=0.9),
        "lamas": Mat("lamas", (0.5, 0.32, 0.18), rough=0.6, tex="madera"),
    }


# =============================================================== constructor de mallas

class Builder:
    """Acumula caras de muchas piezas en una sola malla con varios materiales."""

    def __init__(self):
        self.verts, self.faces, self.uvs, self.fmat, self.smooth = [], [], [], [], []
        self.mats = []

    def _mi(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def poly(self, pts, mat, uvs=None, smooth=False):
        """Polígono convexo; UV por proyección en su plano (metros / tamaño de la textura)."""
        pts = [np.asarray(p, np.float64) for p in pts]
        if uvs is None:
            nrm = np.cross(pts[1] - pts[0], pts[2] - pts[0])
            ln = np.linalg.norm(nrm)
            if ln < 1e-12:
                return
            nrm /= ln
            if abs(nrm[2]) > 0.7:
                ax_u = np.array([1.0, 0, 0]); ax_v = np.cross(nrm, ax_u)
            else:
                ax_u = np.cross([0, 0, 1.0], nrm); ax_u /= np.linalg.norm(ax_u); ax_v = np.array([0, 0, 1.0])
            uvs = [(float(np.dot(p, ax_u)) / mat.tile, float(np.dot(p, ax_v)) / mat.tile) for p in pts]
        i0 = len(self.verts)
        self.verts.extend([tuple(p) for p in pts])
        self.faces.append(tuple(range(i0, i0 + len(pts))))
        self.uvs.append(uvs)
        self.fmat.append(self._mi(mat))
        self.smooth.append(smooth)

    def quad_uv(self, p0, p1, p2, p3, mat, u0, v0, u1, v1):
        t = mat.tile
        self.poly([p0, p1, p2, p3], mat, [(u0 / t, v0 / t), (u1 / t, v0 / t), (u1 / t, v1 / t), (u0 / t, v1 / t)])

    def obox(self, c, ax, hs, mat, skip=()):
        """Caja orientada: centro, 3 ejes unitarios (x, y, z), medias medidas."""
        c = np.asarray(c, float)
        X, Y, Z = (np.asarray(a, float) for a in ax)
        hx, hy, hz = hs
        if np.dot(np.cross(X, Y), Z) < 0:      # base zurda: se invierte Y para no dar la vuelta a las caras
            Y = -Y
        P = lambda sx, sy, sz: c + X * sx * hx + Y * sy * hy + Z * sz * hz
        faces = {
            "+x": [P(1, -1, -1), P(1, 1, -1), P(1, 1, 1), P(1, -1, 1)],
            "-x": [P(-1, 1, -1), P(-1, -1, -1), P(-1, -1, 1), P(-1, 1, 1)],
            "+y": [P(1, 1, -1), P(-1, 1, -1), P(-1, 1, 1), P(1, 1, 1)],
            "-y": [P(-1, -1, -1), P(1, -1, -1), P(1, -1, 1), P(-1, -1, 1)],
            "+z": [P(-1, -1, 1), P(1, -1, 1), P(1, 1, 1), P(-1, 1, 1)],
            "-z": [P(-1, 1, -1), P(1, 1, -1), P(1, -1, -1), P(-1, -1, -1)],
        }
        for k, f in faces.items():
            if k not in skip:
                self.poly(f, mat)

    def box(self, mn, mx, mat, skip=()):
        mn = np.asarray(mn, float); mx = np.asarray(mx, float)
        self.obox((mn + mx) / 2, ((1, 0, 0), (0, 1, 0), (0, 0, 1)), (mx - mn) / 2, mat, skip)

    def ibox(self, mn, mx, mat):
        """Caja vista desde dentro (huecos de campanas, etc.)."""
        n0 = len(self.faces)
        self.box(mn, mx, mat)
        for i in range(n0, len(self.faces)):
            self.faces[i] = tuple(reversed(self.faces[i]))
            self.uvs[i] = list(reversed(self.uvs[i]))

    def revolve(self, prof, segs, mat, center=(0, 0, 0), smooth=True, rot=0.0):
        c = np.asarray(center, float)
        rings = []
        for r, z in prof:
            rings.append([c + np.array([r * math.cos(rot + 2 * math.pi * k / segs), r * math.sin(rot + 2 * math.pi * k / segs), z])
                          for k in range(segs)])
        for i in range(len(rings) - 1):
            for k in range(segs):
                k2 = (k + 1) % segs
                p = [rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]]
                L = 2 * math.pi * max(prof[i][0], 0.05)
                self.poly(p, mat, [(k / segs * L / mat.tile, prof[i][1] / mat.tile), ((k + 1) / segs * L / mat.tile, prof[i][1] / mat.tile),
                                   ((k + 1) / segs * L / mat.tile, prof[i + 1][1] / mat.tile), (k / segs * L / mat.tile, prof[i + 1][1] / mat.tile)], smooth)
        if prof[-1][0] > 1e-4:
            self.poly(rings[-1], mat)

    def object(self, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.verts, [], self.faces)
        me.update()
        uvl = me.uv_layers.new()
        li = 0
        for fi, poly in enumerate(me.polygons):
            for k, l in enumerate(poly.loop_indices):
                uvl.data[l].uv = self.uvs[fi][k]
            poly.material_index = self.fmat[fi]
            poly.use_smooth = self.smooth[fi]
        for m in self.mats:
            me.materials.append(m.blender())
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


class Wall:
    """Muro recto de a->b (vistos desde arriba en sentido antihorario: fuera = derecha)."""

    def __init__(self, B, a, b, z0=0.0):
        self.B = B
        self.a = np.array([a[0], a[1], 0.0])
        b = np.array([b[0], b[1], 0.0])
        self.L = float(np.linalg.norm(b - self.a))
        self.d = (b - self.a) / self.L
        self.n = np.array([self.d[1], -self.d[0], 0.0])
        self.up = np.array([0, 0, 1.0])
        self.z0 = z0

    def p(self, u, v, n=0.0):
        return self.a + self.d * u + self.up * (v + self.z0) + self.n * n

    def box(self, u0, u1, v0, v1, n0, n1, mat, skip=()):
        c = self.p((u0 + u1) / 2, (v0 + v1) / 2, (n0 + n1) / 2)
        self.B.obox(c, (self.n, self.d, self.up), (abs(n1 - n0) / 2, abs(u1 - u0) / 2, abs(v1 - v0) / 2), mat, skip)

    def face(self, v0, v1, mat, holes=(), reveal=0.22, reveal_mat=None, u0=0.0, u1=None):
        """Paño del muro con huecos [(u0,u1,v0,v1), ...]; jambas hacia dentro."""
        u1 = self.L if u1 is None else u1
        us = sorted({u0, u1, *[h[0] for h in holes], *[h[1] for h in holes]})
        vs = sorted({v0, v1, *[h[2] for h in holes], *[h[3] for h in holes]})
        us = [u for u in us if u0 <= u <= u1]
        vs = [v for v in vs if v0 <= v <= v1]
        for i in range(len(us) - 1):
            for j in range(len(vs) - 1):
                cu = (us[i] + us[i + 1]) / 2; cv = (vs[j] + vs[j + 1]) / 2
                if any(h[0] < cu < h[1] and h[2] < cv < h[3] for h in holes):
                    continue
                self.B.quad_uv(self.p(us[i], vs[j]), self.p(us[i + 1], vs[j]), self.p(us[i + 1], vs[j + 1]), self.p(us[i], vs[j + 1]),
                               mat, us[i] + self.L * 0 + self._uoff(), vs[j], us[i + 1] + self._uoff(), vs[j + 1])
        rm = reveal_mat or mat
        for h in holes:
            hu0, hu1, hv0, hv1 = h[:4]
            r = -reveal
            # jambas, dintel y alféizar interior
            self.B.poly([self.p(hu0, hv0, 0), self.p(hu0, hv0, r), self.p(hu0, hv1, r), self.p(hu0, hv1, 0)], rm)
            self.B.poly([self.p(hu1, hv0, r), self.p(hu1, hv0, 0), self.p(hu1, hv1, 0), self.p(hu1, hv1, r)], rm)
            self.B.poly([self.p(hu0, hv1, 0), self.p(hu0, hv1, r), self.p(hu1, hv1, r), self.p(hu1, hv1, 0)], rm)
            if hv0 > v0 + 1e-3:
                self.B.poly([self.p(hu0, hv0, r), self.p(hu0, hv0, 0), self.p(hu1, hv0, 0), self.p(hu1, hv0, r)], rm)

    def _uoff(self):
        return float(self.a[0] + self.a[1])     # para que no se repita igual en todas las fachadas

    # -------- elementos de hueco
    def glass(self, u0, u1, v0, v1, depth, mat):
        self.B.poly([self.p(u0, v0, -depth), self.p(u1, v0, -depth), self.p(u1, v1, -depth), self.p(u0, v1, -depth)], mat)

    def window(self, u0, u1, v0, v1, P, frame="marco_oscuro", glass=None, depth=0.14, cols=2, rows=2,
               sill=True, surround=None, sw=0.16, bars=False, lintel=None, lit=False):
        g = P[glass] if glass else (P["cristal_luz"] if lit else P["cristal"])
        self.glass(u0, u1, v0, v1, depth + 0.02, g)
        fm = P[frame]
        t = 0.06
        dz = (-depth - 0.03, -depth + 0.03)
        self.box(u0, u1, v0, v0 + t, *dz, fm); self.box(u0, u1, v1 - t, v1, *dz, fm)
        self.box(u0, u0 + t, v0, v1, *dz, fm); self.box(u1 - t, u1, v0, v1, *dz, fm)
        for k in range(1, cols):
            uu = u0 + (u1 - u0) * k / cols
            self.box(uu - 0.025, uu + 0.025, v0, v1, *dz, fm)
        for k in range(1, rows):
            vv = v0 + (v1 - v0) * k / rows
            self.box(u0, u1, vv - 0.02, vv + 0.02, *dz, fm)
        if surround:
            sm = P[surround]
            self.box(u0 - sw, u0, v0 - (0.0 if sill else 0), v1 + sw, 0, 0.05, sm)
            self.box(u1, u1 + sw, v0, v1 + sw, 0, 0.05, sm)
            self.box(u0, u1, v1, v1 + sw, 0, 0.05, sm)
        if sill:
            self.box(u0 - 0.1, u1 + 0.1, v0 - 0.07, v0, -0.02, 0.09, P[surround or "sillar"])
        if lintel:
            self.box(u0 - sw - 0.08, u1 + sw + 0.08, v1 + sw, v1 + sw + 0.12, 0, 0.14, P[lintel])
        if bars:
            k = 0
            uu = u0 + 0.1
            while uu < u1 - 0.05:
                self.box(uu - 0.012, uu + 0.012, v0, v1, 0.04, 0.065, P["hierro"])
                uu += 0.12
            for vv in (v0 + 0.12, v1 - 0.12):
                self.box(u0, u1, vv - 0.015, vv + 0.015, 0.04, 0.07, P["hierro"])

    def railing(self, u0, u1, v0, hgt, n, P, step=0.12):
        hi = P["hierro"]
        self.box(u0, u1, v0 + hgt - 0.04, v0 + hgt, n - 0.03, n + 0.03, hi)
        self.box(u0, u1, v0 + 0.08, v0 + 0.11, n - 0.015, n + 0.015, hi)
        uu = u0
        while uu <= u1 + 1e-6:
            self.box(uu - 0.011, uu + 0.011, v0, v0 + hgt, n - 0.011, n + 0.011, hi)
            uu += step

    def quoins(self, u, side, v0, v1, mat, prot=0.035):
        """Esquinazos de sillar alternos (side=+1 hacia u creciente)."""
        v = v0
        k = 0
        while v < v1 - 0.05:
            vh = min(0.42, v1 - v)
            ln = 0.62 if k % 2 == 0 else 0.36
            ua, ub = (u, u + ln) if side > 0 else (u - ln, u)
            self.box(ua, ub, v + 0.01, v + vh - 0.01, 0, prot, mat)
            v += vh
            k += 1


# =============================================================== tejados

def hip_roof(B, x0, y0, x1, y1, z, pitch, mat, ridge_mat=None, eave=None):
    """Tejado a cuatro aguas sobre el rectángulo (con alero ya incluido en las medidas)."""
    w, d = x1 - x0, y1 - y0
    t = math.tan(pitch)
    if w >= d:
        r = d / 2
        zr = z + r * t
        a = (x0 + r, (y0 + y1) / 2, zr); b = (x1 - r, (y0 + y1) / 2, zr)
        _slope(B, (x0, y0, z), (x1, y0, z), b, a, mat)
        _slope(B, (x1, y1, z), (x0, y1, z), a, b, mat)
        _slope(B, (x1, y0, z), (x1, y1, z), b, None, mat)
        _slope(B, (x0, y1, z), (x0, y0, z), a, None, mat)
        ridges = [(a, b), ((x0, y0, z), a), ((x1, y0, z), b), ((x1, y1, z), b), ((x0, y1, z), a)]
    else:
        r = w / 2
        zr = z + r * t
        a = ((x0 + x1) / 2, y0 + r, zr); b = ((x0 + x1) / 2, y1 - r, zr)
        _slope(B, (x1, y0, z), (x1, y1, z), b, a, mat)
        _slope(B, (x0, y1, z), (x0, y0, z), a, b, mat)
        _slope(B, (x0, y0, z), (x1, y0, z), a, None, mat)
        _slope(B, (x1, y1, z), (x0, y1, z), b, None, mat)
        ridges = [(a, b), ((x0, y0, z), a), ((x1, y0, z), a), ((x1, y1, z), b), ((x0, y1, z), b)]
    rm = ridge_mat or mat
    for p, q in ridges:
        _ridge_tile(B, p, q, rm)
    if eave:
        # canto del alero
        B.box((x0, y0, z - 0.12), (x1, y0 + 0.08, z), eave)
        B.box((x0, y1 - 0.08, z - 0.12), (x1, y1, z), eave)
        B.box((x0, y0, z - 0.12), (x0 + 0.08, y1, z), eave)
        B.box((x1 - 0.08, y0, z - 0.12), (x1, y1, z), eave)
    return zr


def _slope(B, p0, p1, p2, p3, mat):
    """Faldón con la teja corriendo hacia la cumbrera (u a lo largo del alero, v cuesta arriba)."""
    p0, p1, p2 = (np.asarray(p, float) for p in (p0, p1, p2))
    e = p1 - p0
    L = np.linalg.norm(e)
    eu = e / L
    up = np.cross(np.cross(eu, p2 - p0), eu)
    up /= np.linalg.norm(up)
    pts = [p0, p1, p2] + ([np.asarray(p3, float)] if p3 is not None else [])
    uvs = [(float(np.dot(p - p0, eu)) / mat.tile, float(np.dot(p - p0, up)) / mat.tile) for p in pts]
    B.poly(pts, mat, uvs)
    # cara inferior del faldón (se ve desde abajo en el alero)
    B.poly(list(reversed(pts)), mat, list(reversed(uvs)))


def _ridge_tile(B, p, q, mat, r=0.13, segs=6):
    p = np.asarray(p, float); q = np.asarray(q, float)
    ax = q - p
    L = np.linalg.norm(ax)
    if L < 0.05:
        return
    ax /= L
    side = np.cross(ax, [0, 0, 1.0])
    if np.linalg.norm(side) < 1e-6:
        side = np.array([1.0, 0, 0])
    side /= np.linalg.norm(side)
    upv = np.cross(side, ax)
    for k in range(segs):
        a0 = math.pi * k / segs; a1 = math.pi * (k + 1) / segs
        o0 = side * math.cos(a0) * r + upv * math.sin(a0) * r
        o1 = side * math.cos(a1) * r + upv * math.sin(a1) * r
        B.poly([p + o0, q + o0, q + o1, p + o1], mat, [(0, a0), (L, a0), (L, a1), (0, a1)], True)


def gable_roof(B, x0, x1, y0, y1, z, rise, mat, axis="x"):
    """Dos aguas con la cumbrera a lo largo de X (axis='x') o de Y."""
    if axis == "x":
        ym = (y0 + y1) / 2
        _slope(B, (x0, y0, z), (x1, y0, z), (x1, ym, z + rise), (x0, ym, z + rise), mat)
        _slope(B, (x1, y1, z), (x0, y1, z), (x0, ym, z + rise), (x1, ym, z + rise), mat)
        _ridge_tile(B, (x0, ym, z + rise), (x1, ym, z + rise), mat)
    else:
        xm = (x0 + x1) / 2
        _slope(B, (x1, y0, z), (x1, y1, z), (xm, y1, z + rise), (xm, y0, z + rise), mat)
        _slope(B, (x0, y1, z), (x0, y0, z), (xm, y0, z + rise), (xm, y1, z + rise), mat)
        _ridge_tile(B, (xm, y0, z + rise), (xm, y1, z + rise), mat)


def cornice(W, v, P, mat, depth=0.45, modillions=True, u0=0.0, u1=None):
    u1 = W.L if u1 is None else u1
    W.box(u0, u1, v, v + 0.15, 0, depth * 0.3, mat)
    W.box(u0 - 0.15, u1 + 0.15, v + 0.15, v + 0.32, 0, depth * 0.65, mat)
    W.box(u0 - 0.3, u1 + 0.3, v + 0.32, v + 0.45, 0, depth, mat)
    if modillions:
        uu = u0 + 0.3
        while uu < u1 - 0.2:
            W.box(uu - 0.07, uu + 0.07, v - 0.14, v + 0.15, 0, depth * 0.55, mat)
            uu += 0.55


def rect_walls(B, w, d):
    """Los cuatro muros de una planta rectangular centrada en x, de y=0 a y=d."""
    x0, x1 = -w / 2, w / 2
    return {"front": Wall(B, (x0, 0), (x1, 0)), "right": Wall(B, (x1, 0), (x1, d)),
            "back": Wall(B, (x1, d), (x0, d)), "left": Wall(B, (x0, d), (x0, 0))}


def export(name, B):
    ob = B.object(name)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    path = os.path.join(OUT, name + ".glb")
    try:
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                                  export_image_format="JPEG", export_image_quality=88)
    except TypeError:
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                                  export_image_format="JPEG")
    print("exportado", name, len(B.faces), "caras", round(os.path.getsize(path) / 1e6, 2), "MB")


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _imgs.clear()


# =============================================================== edificios

def ayuntamiento():
    clear()
    P = M()
    B = Builder()
    w, d, h = 16.0, 12.4, 8.6
    W = rect_walls(B, w, d)
    S = P["sillar"]
    bays = [2.0, 5.0, 8.0, 11.0, 14.0]
    # --- fachada principal
    f = W["front"]
    holes = []
    for u in bays:
        if u == 8.0:
            holes.append((u - 0.85, u + 0.85, 0.0, 3.0))
        else:
            holes.append((u - 0.55, u + 0.55, 0.9, 2.8))
        holes.append((u - 0.58, u + 0.58, 3.62, 6.25))
    f.face(0.0, 8.1, S, holes, reveal=0.25)
    for u in bays:
        if u == 8.0:
            # puerta roja de dos hojas con cuarterones y montante acristalado
            f.glass(u - 0.85, u + 0.85, 2.35, 3.0, 0.2, P["cristal_luz"])
            for s in (-1, 1):
                ua, ub = (u - 0.83, u - 0.01) if s < 0 else (u + 0.01, u + 0.83)
                f.box(ua, ub, 0.0, 2.3, -0.22, -0.16, P["rojo"])
                for vv in (0.25, 1.25):
                    f.box(ua + 0.12, ub - 0.12, vv, vv + 0.8, -0.16, -0.13, P["rojo"])
            f.box(u - 0.85, u + 0.85, 2.3, 2.38, -0.22, -0.14, P["rojo"])
            f.box(u - 1.05, u - 0.85, 0.0, 3.2, 0, 0.07, S); f.box(u + 0.85, u + 1.05, 0.0, 3.2, 0, 0.07, S)
            f.box(u - 1.15, u + 1.15, 3.0, 3.22, 0, 0.16, S)
        else:
            f.window(u - 0.55, u + 0.55, 0.9, 2.8, P, surround="sillar", bars=True, cols=2, rows=3)
        f.window(u - 0.58, u + 0.58, 3.62, 6.25, P, surround="sillar", sill=False, cols=2, rows=4,
                 lintel="sillar", lit=(u in (5.0, 11.0)))
    # zócalo, imposta, balcón corrido sobre ménsulas y barandilla
    f.box(0, w, 0.0, 0.55, 0, 0.07, P["sillar_o"])
    f.box(-0.05, w + 0.05, 3.22, 3.42, 0, 0.12, S)
    f.box(0.8, w - 0.8, 3.42, 3.58, 0, 0.95, S)
    uu = 1.1
    while uu < w - 0.9:
        f.box(uu - 0.09, uu + 0.09, 3.05, 3.42, 0, 0.55, S)
        f.box(uu - 0.09, uu + 0.09, 2.9, 3.05, 0, 0.25, S)
        uu += 1.5
    f.railing(0.85, w - 0.85, 3.58, 1.0, 0.9, P)
    for ue in (0.85, w - 0.85):
        for k in range(8):
            f.box(ue - 0.011, ue + 0.011, 3.58, 4.58, 0.1 * k, 0.1 * k + 0.022, P["hierro"])
        f.box(ue - 0.02, ue + 0.02, 4.54, 4.58, 0.0, 0.9, P["hierro"])
    # placa "AYUNTAMIENTO" (la letra la pone Godot) y cornisa
    cornice(f, 8.1, P, S)
    # --- laterales y trasera
    for key, us in (("right", [3.0, 6.2, 9.4]), ("left", [3.0, 6.2, 9.4]), ("back", [2.5, 6.0, 10.0, 13.5])):
        Wk = W[key]
        hl = [(u - 0.5, u + 0.5, 0.9, 2.7) for u in us] + [(u - 0.52, u + 0.52, 4.1, 6.2) for u in us]
        Wk.face(0.0, 8.1, S, hl, reveal=0.25)
        for u in us:
            Wk.window(u - 0.5, u + 0.5, 0.9, 2.7, P, surround="sillar", bars=True, rows=3)
            Wk.window(u - 0.52, u + 0.52, 4.1, 6.2, P, surround="sillar", rows=3, lit=(key == "right" and u == 6.2))
        Wk.box(0, Wk.L, 0.0, 0.55, 0, 0.07, P["sillar_o"])
        Wk.box(-0.05, Wk.L + 0.05, 3.22, 3.42, 0, 0.12, S)
        cornice(Wk, 8.1, P, S)
    # esquinazos
    for key in W:
        W[key].quoins(0.0, 1, 0.55, 8.1, S)
        W[key].quoins(W[key].L, -1, 0.55, 8.1, S)
    # tejado a cuatro aguas sobre la cornisa
    o = 0.45
    hip_roof(B, -w / 2 - o, -o, w / 2 + o, d + o, 8.55, 0.33, P["teja"], eave=P["marco_oscuro"])
    # tapa bajo el alero (sofito)
    B.poly([(-w / 2 - o, -o, 8.55), (-w / 2 - o, d + o, 8.55), (w / 2 + o, d + o, 8.55), (w / 2 + o, -o, 8.55)], S)
    # espadaña de ladrillo rojo con reloj y campana (en el faldón delantero)
    E = Wall(B, (-1.3, 1.0), (1.3, 1.0), 8.4)
    R = P["lad_rojo"]
    E.box(0.0, 2.6, 0.0, 1.5, -1.2, 0.0, R)                     # cuerpo bajo
    E.box(-0.08, 2.68, 1.5, 1.68, -1.28, 0.08, P["sillar"])     # imposta
    E.box(0.0, 0.42, 1.68, 4.0, -1.0, 0.0, R); E.box(2.18, 2.6, 1.68, 4.0, -1.0, 0.0, R)
    E.box(0.0, 2.6, 3.55, 4.0, -1.0, 0.0, R)
    E.box(0.42, 2.18, 1.68, 1.9, -1.0, 0.0, R)
    E.box(-0.08, 2.68, 4.0, 4.16, -1.08, 0.08, P["sillar"])
    # frontón triangular
    for s in (0, 1):
        n0 = 0.0 if s == 0 else -1.0
        B.poly([E.p(0, 4.16, n0), E.p(2.6, 4.16, n0), E.p(1.3, 4.85, n0)], R)
    B.poly([E.p(0, 4.16, 0), E.p(1.3, 4.85, 0), E.p(1.3, 4.85, -1), E.p(0, 4.16, -1)], R)
    B.poly([E.p(1.3, 4.85, 0), E.p(2.6, 4.16, 0), E.p(2.6, 4.16, -1), E.p(1.3, 4.85, -1)], R)
    # esfera del reloj (mira a la plaza, -Y)
    cen = E.p(1.3, 2.75, 0.04)
    ring = []
    for k in range(24):
        a = 2 * math.pi * k / 24
        ring.append(cen + E.d * math.cos(a) * 0.62 + E.up * math.sin(a) * 0.62)
    B.poly(list(reversed(ring)) if False else ring[::-1], P["esfera"])
    E.box(1.27, 1.33, 2.75, 3.2, 0.04, 0.07, P["hierro"])
    hand = cen + E.n * 0.07
    B.obox(hand + E.d * 0.15 + E.up * -0.1, (E.d * 0.8 + E.up * -0.6, E.n, E.d * 0.6 + E.up * 0.8), (0.24, 0.015, 0.025), P["hierro"])
    E.box(0.36, 2.24, 1.68, 1.68 + 0.01, 0.0, 0.01, R)
    # campana en una espadañita de forja encima
    top = E.p(1.3, 4.85, -0.5)
    for s in (-1, 1):
        B.obox(top + E.d * s * 0.35 + E.up * 0.45, (E.d, E.n, E.up), (0.02, 0.02, 0.45), P["hierro"])
    B.obox(top + E.up * 0.9, (E.d, E.n, E.up), (0.4, 0.02, 0.02), P["hierro"])
    B.revolve([(0.0, 0.0), (0.24, 0.0), (0.2, 0.08), (0.12, 0.32), (0.08, 0.42), (0.0, 0.44)], 14, P["bronce"],
              center=tuple(top + E.up * 0.3))
    export("skin_ayuntamiento", B)


def iglesia():
    """Iglesia de San Juan Bautista. Medidas del prefab: 16 x 40 m, torre 7x7 a los pies
    a la izquierda (x=-4,5), cabecera al fondo (+Y)."""
    clear()
    P = M()
    B = Builder()
    S = P["sillar"]
    Rv = P["revoco"]
    # ---------------- torre (planta 7x7 de x -8..-1, y 0..7)
    tx0, tx1, ty0, ty1 = -8.0, -1.0, 0.0, 7.0
    TW = {"front": Wall(B, (tx0, ty0), (tx1, ty0)), "right": Wall(B, (tx1, ty0), (tx1, ty1)),
          "back": Wall(B, (tx1, ty1), (tx0, ty1)), "left": Wall(B, (tx0, ty1), (tx0, ty0))}
    belfry = (20.6, 24.4)
    for key, Wt in TW.items():
        holes = [(1.3, 2.6, belfry[0], belfry[1] + 0.65), (4.4, 5.7, belfry[0], belfry[1] + 0.65)]
        if key == "front":
            holes += [(2.4, 4.6, 0.0, 3.6), (3.25, 3.75, 9.0, 10.4)]
        elif key in ("left",):
            holes += [(3.3, 3.7, 12.0, 13.2)]
        Wt.face(0.0, 26.0, S, holes, reveal=0.6)
        # arcos de medio punto de los huecos de campanas (dovelas)
        for u0 in (1.3, 4.4):
            _arch(B, Wt, u0, u0 + 1.3, belfry[1], S, depth=0.6)
            Wt.box(u0 - 0.12, u0 + 1.42, belfry[0] - 0.12, belfry[0], 0, 0.1, S)      # alféizar
        # impostas (cuerpos de la torre) y cornisa
        for v in (8.0, 14.0, 20.0):
            Wt.box(-0.1, Wt.L + 0.1, v, v + 0.25, 0, 0.14, S)
        cornice(Wt, 26.0, P, S, depth=0.5, modillions=True)
        Wt.box(0, Wt.L, 0, 0.7, 0, 0.08, P["sillar_o"])
    # puerta de arco con arquivoltas y alfiz en la base de la torre
    F = TW["front"]
    F.box(2.4, 4.6, 0.0, 2.5, -0.5, -0.44, P["rojo"])
    _arch(B, F, 2.4, 4.6, 2.5, P["rojo"], depth=0.5, thick=None, fill_n=-0.47)
    for k, (gr, n) in enumerate(((0.18, 0.06), (0.36, 0.12), (0.54, 0.18))):
        F.box(2.4 - gr, 2.4 - gr + 0.16, 0.0, 2.5, 0, n, S)
        F.box(4.6 + gr - 0.16, 4.6 + gr, 0.0, 2.5, 0, n, S)
        _arch_ring(B, F, 3.5, 2.5, 1.1 + gr - 0.08, 0.16, n, S)
    F.box(1.6, 5.4, 4.4, 4.6, 0, 0.2, S)       # alfiz
    F.box(1.6, 1.8, 0.0, 4.4, 0, 0.2, S); F.box(5.2, 5.4, 0.0, 4.4, 0, 0.2, S)
    F.window(3.25, 3.75, 9.0, 10.4, P, cols=1, rows=1, sill=True, surround="sillar", sw=0.12)
    _arch(B, F, 2.4, 4.6, 2.5, S, depth=0.6)
    B.ibox((tx0 + 0.6, ty0 + 0.6, 20.3), (tx1 - 0.6, ty1 - 0.6, 25.6), P["sillar_o"])
    pw_win = True
    # campanas
    for cx, cy in (((tx0 + tx1) / 2, ty0 + 1.8), ((tx0 + tx1) / 2, ty1 - 1.8)):
        B.revolve([(0.0, 0.0), (0.55, 0.0), (0.5, 0.15), (0.32, 0.7), (0.25, 0.95), (0.0, 1.0)], 16, P["bronce"],
                  center=(cx, cy, 21.4))
        B.box((cx - 0.9, cy - 0.06, 22.5), (cx + 0.9, cy + 0.06, 22.65), P["madera"])
    # remate: pretil con pináculos y chapitel bajo
    for x, y in ((tx0, ty0), (tx1, ty0), (tx1, ty1), (tx0, ty1)):
        cx = x + (0.35 if x == tx0 else -0.35); cy = y + (0.35 if y == ty0 else -0.35)
        B.box((cx - 0.35, cy - 0.35, 26.45), (cx + 0.35, cy + 0.35, 27.3), S)
        B.revolve([(0.32, 27.3), (0.32, 27.45), (0.22, 27.55), (0.18, 28.6), (0.05, 29.6), (0.0, 29.8)], 4, S,
                  rot=math.pi / 4, center=(cx, cy, 0), smooth=False)
        B.revolve([(0.0, 29.75), (0.12, 29.85), (0.0, 30.05)], 8, S, center=(cx, cy, 0))
    tcx, tcy = (tx0 + tx1) / 2, (ty0 + ty1) / 2
    B.revolve([(3.4, 26.45), (3.4, 26.8), (0.4, 29.4), (0.0, 29.6)], 4, P["teja"], rot=math.pi / 4,
              center=(tcx, tcy, 0), smooth=False)
    B.revolve([(0.0, 29.5), (0.04, 29.5), (0.04, 31.0), (0.0, 31.0)], 6, P["hierro"], center=(tcx, tcy, 0))
    B.box((tcx - 0.35, tcy - 0.03, 30.5), (tcx + 0.35, tcy + 0.03, 30.56), P["hierro"])
    # ---------------- cuerpo de los pies a la derecha de la torre (x -1..8, y 0..7)
    pw = {"front": Wall(B, (-1.0, 0.0), (8.0, 0.0)), "right": Wall(B, (8.0, 0.0), (8.0, 7.0))}
    pw["front"].face(0.0, 12.0, Rv, [(3.9, 5.1, 7.2, 8.4)], reveal=0.4)
    _oculus(B, pw["front"], 4.5, 7.8, 0.6, S)
    pw["front"].window(3.9, 5.1, 7.2, 8.4, P, cols=2, rows=2, sill=True, surround="sillar", lit=True)
    pw["front"].box(0, 9.0, 0, 0.8, 0, 0.08, P["sillar_o"])
    pw["front"].quoins(9.0, -1, 0.8, 12.0, S)
    cornice(pw["front"], 12.0, P, S, depth=0.35, modillions=False)
    pw["right"].face(0.0, 12.0, Rv, [], reveal=0.3)
    pw["right"].box(0, 7.0, 0, 0.8, 0, 0.08, P["sillar_o"])
    # piñón del hastial de los pies (tapa el tejado de la nave)
    B.poly([(-1.0, -0.001, 12.45), (8.0, -0.001, 12.45), (8.0, -0.001, 12.45 + 2.2), (-1.0, -0.001, 12.45 + 4.6)][:3] +
           [(-1.0, -0.001, 12.45)], Rv) if False else None
    # ---------------- nave (x -8..8, y 7..36)
    nave = {"right": Wall(B, (8.0, 7.0), (8.0, 36.0)), "left": Wall(B, (-8.0, 36.0), (-8.0, 7.0))}
    for key, Wn in nave.items():
        holes = [(u - 0.45, u + 0.45, 7.8, 10.25) for u in (5.0, 12.5, 20.0, 26.0)]
        if key == "right":
            holes.append((15.2, 16.6, 0.0, 2.8))
        Wn.face(0.0, 12.0, Rv, holes, reveal=0.45)
        for u in (5.0, 12.5, 20.0, 26.0):
            Wn.window(u - 0.45, u + 0.45, 7.8, 9.8, P, cols=1, rows=2, surround="sillar", sw=0.14, lit=True)
            _arch(B, Wn, u - 0.45, u + 0.45, 9.8, S, depth=0.45)
            _arch(B, Wn, u - 0.45, u + 0.45, 9.8, P["cristal_luz"], fill_n=-0.16)
        Wn.box(0, Wn.L, 0, 0.8, 0, 0.08, P["sillar_o"])
        cornice(Wn, 12.0, P, S, depth=0.4, modillions=True)
        # contrafuertes de granito
        for u in (1.2, 8.7, 16.2 if key == "left" else 17.4, 23.0, 28.8):
            Wn.box(u - 0.55, u + 0.55, 0.0, 9.0, 0, 1.2, S)
            Wn.box(u - 0.55, u + 0.55, 9.0, 10.2, 0, 0.6, S)
            B.poly([Wn.p(u - 0.55, 9.0, 1.2), Wn.p(u + 0.55, 9.0, 1.2), Wn.p(u + 0.55, 10.2, 0.6), Wn.p(u - 0.55, 10.2, 0.6)], S)
    # puerta lateral (la del Sol) con su tejaroz
    Wr = nave["right"]
    Wr.box(15.2, 16.6, 0.0, 2.8, -0.42, -0.38, P["rojo"])
    Wr.box(14.9, 16.9, 2.8, 3.1, 0, 0.18, S)
    Wr.box(14.9, 15.2, 0.0, 2.8, 0, 0.12, S); Wr.box(16.6, 16.9, 0.0, 2.8, 0, 0.12, S)
    # balconcillo de forja (foto: sobre la nave, cerca de la torre)
    Wr.box(2.6, 4.0, 5.2, 5.32, 0, 0.6, S)
    Wr.railing(2.65, 3.95, 5.32, 0.9, 0.55, P)
    Wr.window(2.75, 3.85, 5.32, 7.3, P, cols=2, rows=3, sill=False, surround="sillar", lit=True)
    # ---------------- cabecera poligonal (medio octógono de y=36 a 41)
    R = 8.0
    pts = [(R * math.cos(math.radians(a)), 36.0 + R * math.sin(math.radians(a)) * 0.62) for a in (0, 45, 90, 135, 180)]
    for i in range(4):
        Wa = Wall(B, pts[i], pts[i + 1])
        Wa.face(0.0, 11.0, Rv, [], reveal=0.3)
        Wa.box(0, Wa.L, 0, 0.8, 0, 0.08, P["sillar_o"])
        Wa.quoins(0.0, 1, 0.8, 11.0, S)
        cornice(Wa, 11.0, P, S, depth=0.35, modillions=False)
    # ---------------- tejados
    gable_roof(B, -8.6, 8.6, 7.0, 36.0, 12.45, 3.2, P["teja"], axis="y")
    # hastial que cierra la nave contra el cuerpo de los pies
    B.poly([(-8.0, 7.0, 12.45), (8.0, 7.0, 12.45), (0.0, 7.0, 15.65)], Rv)
    B.poly([(8.0, 7.0, 12.45), (-8.0, 7.0, 12.45), (0.0, 7.0, 15.65)], Rv)
    # techo del cuerpo de los pies (faldón hacia la plaza)
    _slope(B, (-1.0, -0.4, 12.45), (8.4, -0.4, 12.45), (8.4, 7.0, 14.2), (-1.0, 7.0, 14.2), P["teja"])
    # tejado de la cabecera: abanico de faldones hasta un punto
    apex = (0.0, 36.0, 14.2)
    ptso = [(R * 1.07 * math.cos(math.radians(a)), 36.0 + R * 1.07 * math.sin(math.radians(a)) * 0.62) for a in (0, 45, 90, 135, 180)]
    for i in range(4):
        _slope(B, (*ptso[i], 11.4), (*ptso[i + 1], 11.4), apex, None, P["teja"])
        _ridge_tile(B, (*ptso[i], 11.4), apex, P["teja"])
    export("iglesia", B)


def _arch(B, Wt, u0, u1, v, mat, depth=0.3, thick=0.3, fill_n=None):
    """Arco de medio punto encima del hueco [u0,u1] que empieza a la altura v. Rellena el tímpano
    entre el arco y un hueco rectangular más alto si lo hay (aquí el muro ya está hasta v)."""
    r = (u1 - u0) / 2
    cu = u0 + r
    segs = 10
    # boca del arco: el muro tapa de v a v+r con una lámina con el arco recortado
    for k in range(segs):
        a0 = math.pi * k / segs; a1 = math.pi * (k + 1) / segs
        p0 = (cu + r * math.cos(a0), v + r * math.sin(a0))
        p1 = (cu + r * math.cos(a1), v + r * math.sin(a1))
        q0 = (cu + (r + 0.6) * math.cos(a0), v + max(r * math.sin(a0), 0) + (r + 0.6 - r) * 0) if False else None
        # tímpano: entre el arco y la horizontal v+r (rellena hasta arriba del rectángulo)
        top = v + r
        if fill_n is None:
            B.poly([Wt.p(p0[0], p0[1]), Wt.p(p0[0], top), Wt.p(p1[0], top), Wt.p(p1[0], p1[1])], mat)
            # intradós
            B.poly([Wt.p(p0[0], p0[1], 0), Wt.p(p1[0], p1[1], 0), Wt.p(p1[0], p1[1], -depth), Wt.p(p0[0], p0[1], -depth)], mat)
        else:
            B.poly([Wt.p(cu, v, fill_n), Wt.p(p0[0], p0[1], fill_n), Wt.p(p1[0], p1[1], fill_n)], mat)


def _arch_ring(B, Wt, cu, v, r, wdt, n, mat, segs=12):
    for k in range(segs):
        a0 = math.pi * k / segs; a1 = math.pi * (k + 1) / segs
        pi0 = Wt.p(cu + r * math.cos(a0), v + r * math.sin(a0), n)
        pi1 = Wt.p(cu + r * math.cos(a1), v + r * math.sin(a1), n)
        po0 = Wt.p(cu + (r + wdt) * math.cos(a0), v + (r + wdt) * math.sin(a0), n)
        po1 = Wt.p(cu + (r + wdt) * math.cos(a1), v + (r + wdt) * math.sin(a1), n)
        B.poly([pi0, po0, po1, pi1], mat)
        B.poly([po0, Wt.p(cu + (r + wdt) * math.cos(a0), v + (r + wdt) * math.sin(a0), 0),
                Wt.p(cu + (r + wdt) * math.cos(a1), v + (r + wdt) * math.sin(a1), 0), po1], mat)


def _oculus(B, Wt, cu, cv, r, mat):
    ring = [Wt.p(cu + r * math.cos(2 * math.pi * k / 16), cv + r * math.sin(2 * math.pi * k / 16), 0.08) for k in range(16)]
    inner = [Wt.p(cu + (r - 0.18) * math.cos(2 * math.pi * k / 16), cv + (r - 0.18) * math.sin(2 * math.pi * k / 16), 0.08) for k in range(16)]
    for k in range(16):
        k2 = (k + 1) % 16
        B.poly([inner[k], ring[k], ring[k2], inner[k2]], mat)


def polideportivo():
    clear()
    P = M()
    B = Builder()
    w, d, h = 46.0, 30.0, 8.0
    hw = w / 2
    W = rect_walls(B, w, d)
    Bq = P["bloque"]
    for key in ("front", "back"):
        Wk = W[key]
        holes = []
        if key == "front":
            holes = [(hw - 9 - 1.1, hw - 9 + 1.1, 0.0, 2.6), (hw + 9 - 1.1, hw + 9 + 1.1, 0.0, 2.6)]
        # franja alta de ventanas entre pilastras
        bands = []
        u = 2.5
        while u + 5.0 <= w - 2.4:
            bands.append((u + 0.45, u + 4.55, 6.15, 7.25))
            u += 5.0
        Wk.face(0.0, h, Bq, holes + bands, reveal=0.25)
        for (u0, u1, v0, v1) in bands:
            Wk.window(u0, u1, v0, v1, P, frame="amarillo", cols=4, rows=1, sill=False, depth=0.12, lit=(int(u0) % 3 == 0))
            Wk.box(u0, u1, v0 - 0.22, v0, 0, 0.05, P["amarillo"])
        u = 2.5
        while u < w - 2.0:
            Wk.box(u - 0.2, u + 0.2, 0.6, h + 0.05, 0, 0.32, P["hormigon"])
            u += 5.0
        Wk.box(-0.3, w + 0.3, h - 0.05, h + 0.45, 0, 0.42, P["blanco"])            # canto blanco
        Wk.box(0, w, 0.0, 0.6, 0, 0.12, P["mamp"])                                 # zócalo
        if key == "front":
            for uc in (hw - 9, hw + 9):
                Wk.box(uc - 1.25, uc - 1.1, 0.0, 2.75, 0, 0.1, P["rojo"])
                Wk.box(uc + 1.1, uc + 1.25, 0.0, 2.75, 0, 0.1, P["rojo"])
                Wk.box(uc - 1.25, uc + 1.25, 2.6, 2.8, 0, 0.1, P["rojo"])
                Wk.box(uc - 1.6, uc + 1.6, 2.95, 3.1, 0, 0.9, P["hormigon"])          # marquesina
    # testeros (hastiales) con aletas de hormigón
    ridge = 2.6
    for key in ("right", "left"):
        Wk = W[key]
        Wk.face(0.0, h, Bq, [], reveal=0.2)
        B.poly([Wk.p(0, h), Wk.p(d, h), Wk.p(d / 2, h + ridge)], Bq)
        Wk.box(0, d, 0.0, 0.6, 0, 0.12, P["mamp"])
        for k in range(5):
            u = 6.0 + k * 4.5
            Wk.box(u - 0.15, u + 0.15, 0.0, h + ridge * (1 - abs(u - d / 2) / (d / 2)) - 0.1, 0, 1.2, P["hormigon"])
        # canto blanco inclinado
        for s in (0, 1):
            ua, ub = (0.0, d / 2) if s == 0 else (d / 2, d)
            va, vb = (h, h + ridge) if s == 0 else (h + ridge, h)
            B.obox((Wk.p((ua + ub) / 2, (va + vb) / 2 + 0.2, 0.2)),
                   (Wk.d * (ub - ua) + Wk.up * (vb - va), Wk.n, np.cross(Wk.n, Wk.d * (ub - ua) + Wk.up * (vb - va))),
                   (0.5, 0.21, 0.0), P["blanco"]) if False else None
            seg = (Wk.p(ub, vb) - Wk.p(ua, va))
            L = np.linalg.norm(seg)
            ax = seg / L
            upn = np.cross(ax, Wk.n)
            if upn[2] < 0:
                upn = -upn
            B.obox((Wk.p(ua, va) + Wk.p(ub, vb)) / 2 + upn * 0.2 + Wk.n * 0.2, (ax, Wk.n, upn), (L / 2 + 0.3, 0.21, 0.2), P["blanco"])
    # cubierta de chapa a dos aguas (cumbrera a lo largo de X)
    o = 0.5
    _slope(B, (-hw - o, -o, h + 0.4), (hw + o, -o, h + 0.4), (hw + o, d / 2, h + ridge + 0.4), (-hw - o, d / 2, h + ridge + 0.4), P["chapa_g"])
    _slope(B, (hw + o, d + o, h + 0.4), (-hw - o, d + o, h + 0.4), (-hw - o, d / 2, h + ridge + 0.4), (hw + o, d / 2, h + ridge + 0.4), P["chapa_g"])
    B.box((-hw - o, d / 2 - 0.25, h + ridge + 0.35), (hw + o, d / 2 + 0.25, h + ridge + 0.5), P["chapa_g"])
    export("skin_polideportivo", B)


def lantica():
    clear()
    P = M()
    B = Builder()
    w, d, h = 16.0, 10.0, 6.6
    W = rect_walls(B, w, d)
    door_u = w * 0.5 + 6.3
    Lq = P["lad_ocre"]
    # fachada principal (a la avenida) y lateral derecho (esquina)
    for key in ("front", "right"):
        Wk = W[key]
        L = Wk.L
        if key == "front":
            low = [(1.0, 3.2, 0.5, 2.7), (4.6, 6.8, 0.5, 2.7), (8.2, 10.4, 0.5, 2.7), (11.8, 13.2, 0.5, 2.7),
                   (door_u - 0.8, door_u + 0.8, 0.0, 2.6)]
            up = [(1.5, 2.7), (5.1, 6.3), (8.7, 9.9), (12.0, 13.2)]
        else:
            low = [(1.5, 3.5, 0.5, 2.7), (5.5, 7.5, 0.5, 2.7)]
            up = [(2.0, 3.0), (6.0, 7.0)]
        holes = low + [(a, b, 3.75, 5.8) for a, b in up]
        Wk.face(0.0, h, Lq, holes, reveal=0.25)
        # paños de piedra rústica entre huecos de la planta alta y en los machones de abajo
        cuts = sorted([0.0, L] + [x for a, b in up for x in (a - 0.25, b + 0.25)])
        for i in range(0, len(cuts) - 1, 2):
            if cuts[i + 1] - cuts[i] > 0.6:
                Wk.box(cuts[i] + 0.2, cuts[i + 1] - 0.2, 3.65, 6.0, 0, 0.06, P["piedra"])
        for (a, b, v0, v1) in low:
            if v0 > 0:
                Wk.window(a, b, v0, v1, P, frame="madera", cols=3, rows=1, sill=True, surround=None, lit=True)
                Wk.box(a - 0.06, b + 0.06, v1, v1 + 0.22, 0, 0.08, P["madera"])
        for (a, b) in up:
            Wk.window(a, b, 3.75, 5.8, P, frame="madera", cols=2, rows=3, sill=False)
            Wk.box(a - 0.35, b + 0.35, 3.62, 3.75, 0, 0.55, P["piedra"])     # losa del balcón
            Wk.railing(a - 0.3, b + 0.3, 3.75, 0.95, 0.5, P)
            for ue in (a - 0.3, b + 0.3):
                Wk.box(ue - 0.012, ue + 0.012, 3.75, 4.7, 0.02, 0.5, P["hierro"])
        # imposta, zócalo y alero de madera con canecillos
        Wk.box(-0.02, L + 0.02, 3.22, 3.4, 0, 0.1, P["piedra"])
        Wk.box(0, L, 0.0, 0.5, 0, 0.06, P["piedra"])
        Wk.box(-0.5, L + 0.5, h - 0.08, h + 0.06, 0, 0.75, P["madera"])
        uu = 0.3
        while uu < L:
            Wk.box(uu - 0.06, uu + 0.06, h - 0.3, h - 0.08, 0, 0.7, P["madera"])
            uu += 0.6
    # puerta de la esquina: hueco grande con celosía de forja oscura (abierta en el juego)
    F = W["front"]
    F.box(door_u - 0.95, door_u + 0.95, 2.6, 2.85, 0, 0.1, P["madera"])
    # balcón de madera volado en la esquina (sobre canes)
    Rr = W["right"]
    F.box(w - 2.4, w + 0.0, 3.55, 3.75, 0, 1.0, P["madera"])
    Rr.box(0.0, 2.0, 3.55, 3.75, 0, 1.0, P["madera"])
    for k in range(4):
        F.box(w - 2.2 + k * 0.6, w - 2.1 + k * 0.6, 3.1, 3.55, 0, 0.9, P["madera"])
    for uu in np.arange(w - 2.35, w + 0.95, 0.15):
        F.box(uu - 0.025, uu + 0.025, 3.75, 4.7, 0.92, 0.97, P["madera"])
    F.box(w - 2.4, w + 1.0, 4.65, 4.75, 0.9, 1.0, P["madera"])
    for uu in np.arange(0.1, 2.0, 0.15):
        Rr.box(uu - 0.025, uu + 0.025, 3.75, 4.7, 0.92, 0.97, P["madera"])
    Rr.box(-1.0, 2.0, 4.65, 4.75, 0.9, 1.0, P["madera"])
    # trasera y lateral izquierdo: revoco sencillo con algún hueco
    for key, us in (("back", [3.0, 8.0, 13.0]), ("left", [3.0, 7.0])):
        Wk = W[key]
        hl = [(u - 0.5, u + 0.5, 4.0, 5.4) for u in us]
        Wk.face(0.0, h, P["ocre"], hl, reveal=0.2)
        for u in us:
            Wk.window(u - 0.5, u + 0.5, 4.0, 5.4, P, frame="madera", rows=2)
        Wk.box(-0.5, Wk.L + 0.5, h - 0.08, h + 0.06, 0, 0.6, P["madera"])
    # esquinazos de ladrillo
    for key in ("front", "right"):
        W[key].quoins(0.0, 1, 0.5, h - 0.1, P["lad_ocre"], prot=0.04)
        W[key].quoins(W[key].L, -1, 0.5, h - 0.1, P["lad_ocre"], prot=0.04)
    o = 0.55
    hip_roof(B, -w / 2 - o, -o, w / 2 + o, d + o, h + 0.06, 0.38, P["teja"], eave=P["madera"])
    export("skin_lantica", B)


def casa_juventud():
    """Planta real (OSM). La malla va en coordenadas del mundo (X, -Z de Godot); Godot la pone
    en el cuerpo del edificio (que solo sube a la cota del suelo)."""
    clear()
    P = M()
    B = Builder()
    bld = next(b for b in TOWN["buildings"] if "juventud" in b["name"].lower())
    pts = [(p[0], -p[1]) for p in bld["points"]]
    # sentido antihorario visto desde arriba (Blender Z arriba)
    area = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
    if area < 0:
        pts = pts[::-1]
    pz = next(p for p in TOWN["plazuelas"] if "juventud" in p["name"].lower())
    pc = np.mean([(p[0], -p[1]) for p in pz["points"]], axis=0)
    h1, h = 3.4, 7.4
    walls = []
    for i in range(len(pts)):
        Wk = Wall(B, pts[i], pts[(i + 1) % len(pts)])
        mid = Wk.p(Wk.L / 2, 0)[:2]
        walls.append((np.linalg.norm(mid - pc), Wk))
    front = min(walls, key=lambda t: t[0])[1]
    for _, Wk in walls:
        L = Wk.L
        holes = []
        wins = []
        n = max(1, int((L - 1.0) // 3.2))
        step = L / n
        entry = None
        if Wk is front:
            entry = (L / 2 - 2.2, L / 2 + 2.2)
        for k in range(n):
            c = step * (k + 0.5)
            if entry and entry[0] - 1.4 < c < entry[1] + 1.4:
                continue
            wins.append((c - 1.15, c + 1.15))
        for a, b in wins:
            holes.append((a, b, 1.0, 2.4))
            holes.append((a, b, 4.3, 5.7))
        if entry:
            holes.append((entry[0], entry[1], 0.0, 6.0))
        Wk.face(0.0, h, P["ocre"], holes, reveal=0.2)
        for a, b in wins:
            for v0, v1 in ((1.0, 2.4), (4.3, 5.7)):
                Wk.window(a, b, v0, v1, P, frame="marco_blanco", cols=3, rows=1, sill=True, surround=None,
                          lit=(v0 > 3 and int(a) % 2 == 0))
        Wk.box(0, L, 0.0, 0.45, 0, 0.05, P["sillar_o"])
        # faldón inclinado de chapa roja (mansarda) que vuela sobre la fachada
        p0, p1 = Wk.p(-0.6, h, 1.1), Wk.p(L + 0.6, h, 1.1)
        p2, p3 = Wk.p(L + 0.6, h + 1.6, -0.6), Wk.p(-0.6, h + 1.6, -0.6)
        B.poly([p0, p1, p2, p3], P["chapa_r"], [(0, 0), (L / 2, 0), (L / 2, 0.9), (0, 0.9)])
        B.poly([p3, p2, p1, p0], P["chapa_r"], [(0, 0.9), (L / 2, 0.9), (L / 2, 0), (0, 0)])
        Wk.box(-0.6, L + 0.6, h - 0.25, h, 0, 1.15, P["chapa_r"])
        if entry:
            a, b = entry
            # cuerpo de entrada acristalado que sobresale 1,2 m con perfiles rojos
            for (u0, u1) in ((a, b),):
                Wk.box(u0 - 0.3, u0, 0.0, 6.4, 0, 1.3, P["ocre"])
                Wk.box(u1, u1 + 0.3, 0.0, 6.4, 0, 1.3, P["ocre"])
                Wk.box(u0 - 0.3, u1 + 0.3, 6.0, 6.4, 0, 1.3, P["ocre"])
                Wk.glass(u0, u1, 0.0, 6.0, -1.1, P["cristal_luz"])
                for uu in np.arange(u0, u1 + 0.01, (u1 - u0) / 4):
                    Wk.box(uu - 0.05, uu + 0.05, 0.0, 6.0, 1.05, 1.2, P["rojo"])
                for vv in (0.0, 2.4, 3.2, 6.0):
                    Wk.box(u0, u1, vv - 0.05, vv + 0.05, 1.05, 1.2, P["rojo"])
                # cartel rojo "CASA DE LA JUVENTUD" (el texto lo pone Godot)
                Wk.box((u0 + u1) / 2 - 1.3, (u0 + u1) / 2 + 1.3, 2.55, 3.05, 1.2, 1.26, P["rojo"])
                # techo y suelo interior del cuerpo saliente
                B.poly([Wk.p(u0, 6.0, 0), Wk.p(u1, 6.0, 0), Wk.p(u1, 6.0, 1.3), Wk.p(u0, 6.0, 1.3)], P["blanco"])
    # cubierta: tapa plana por dentro del faldón
    inner = [np.array(p) for p in pts]
    cen = np.mean(inner, axis=0)
    ring = [(c + (p - c) * 0.94) for p, c in zip(inner, [cen] * len(inner))]
    B.poly([(p[0], p[1], h + 1.6) for p in ring], P["chapa_g"])
    export("skin_casa_juventud", B)


def tanatorio():
    """Casco del shell del tanatorio (w 11,3 x d 17,4, puerta centrada en el frente) y porche."""
    clear()
    P = M()
    B = Builder()
    w, d, h = 11.3, 17.4, 4.6
    W = rect_walls(B, w, d)
    Ap = P["aplacado"]
    for key, Wk in W.items():
        L = Wk.L
        holes = []
        if key == "front":
            holes = [(w / 2 - 1.2, w / 2 + 1.2, 0.0, 2.7), (0.8, 3.6, 0.5, 2.7), (w - 3.6, w - 0.8, 0.5, 2.7)]
        elif key == "left":
            holes = [(u, u + 2.6, 0.5, 2.7) for u in (1.5, 6.5, 11.5)]
        Wk.face(0.0, h, Ap, holes, reveal=0.22, reveal_mat=P["marco_bronce"])
        for (a, b, v0, v1) in holes:
            if v0 > 0:
                Wk.window(a, b, v0, v1, P, frame="marco_bronce", cols=3, rows=1, sill=False, lit=(key == "front"))
        Wk.box(-0.15, L + 0.15, h, h + 0.35, -0.05, 0.12, P["blanco"])      # albardilla del peto
        Wk.box(0, L, 0, 0.35, 0, 0.05, P["piedra"])
    # puerta acristalada bronce
    F = W["front"]
    F.window(w / 2 - 1.2, w / 2 + 1.2, 0.0, 2.7, P, frame="marco_bronce", cols=2, rows=1, sill=False, lit=True)
    # cubierta plana (grava) dentro del peto
    B.poly([(-w / 2, 0, h + 0.05), (w / 2, 0, h + 0.05), (w / 2, d, h + 0.05), (-w / 2, d, h + 0.05)][::-1] and
           [(-w / 2, 0, h + 0.05), (w / 2, 0, h + 0.05), (w / 2, d, h + 0.05), (-w / 2, d, h + 0.05)], P["hormigon"])
    # porche: losa plana con canto blanco, techo de lamas de madera y columnas redondas blancas
    pz0, pz1 = -4.6, 0.0
    B.box((-w / 2 - 0.2, pz0 - 0.2, 3.1), (w / 2 + 0.2, pz1, 3.45), P["blanco"])
    for k in range(int(w / 0.18)):
        x = -w / 2 + 0.1 + k * 0.18
        B.box((x - 0.05, pz0, 3.02), (x + 0.05, pz1, 3.1), P["lamas"])
    for x in (-w / 2 + 0.4, -1.8, 1.8, w / 2 - 0.4):
        B.revolve([(0.0, 0.0), (0.2, 0.0), (0.2, 3.02), (0.0, 3.02)], 16, P["blanco"], center=(x, -4.0, 0.0))
    # letras del cartel: placa beige (el texto lo pone Godot)
    export("skin_tanatorio", B)


BUILD = {"ayuntamiento": ayuntamiento, "iglesia": iglesia, "polideportivo": polideportivo, "lantica": lantica,
         "casa_juventud": casa_juventud, "tanatorio": tanatorio}

if __name__ == "__main__":
    for k, fn in BUILD.items():
        if not ONLY or k in ONLY:
            fn()
