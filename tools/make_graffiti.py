"""Grafitis estilo "pieza" para la Sala Groove: letras gordas con contorno,
relleno degradado, brillos, sombra 3D y goterones. Uso:
    python3 tools/make_graffiti.py assets/graffiti
(todo original: letras de fuente libre deformadas y pintadas por código)"""
import math, os, random, sys
import cairocffi as cairo
from PIL import Image

FONT = "Poppins"


def piece(text, fill_a, fill_b, outline, shadow, w=1024, h=512, seed=1, tag=False):
    rnd = random.Random(seed)
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
    cr = cairo.Context(surf)
    cr.select_font_face(FONT, cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    size = h * (0.62 if not tag else 0.45)
    cr.set_font_size(size)
    ext = cr.text_extents(text)
    ext_w = ext[2]
    sx = (w * 0.86) / max(ext_w, 1)
    x0 = (w - ext_w * min(sx, 1.25)) * 0.5
    y0 = h * 0.68

    # letras una a una, inclinadas y botando (estilo pieza)
    def letters_path(dx=0.0, dy=0.0):
        cr.new_path()
        x = x0 + dx
        for i, ch in enumerate(text):
            cr.save()
            ang = rnd.uniform(-0.12, 0.12) if not tag else -0.18
            off = math.sin(i * 1.3 + seed) * size * 0.06
            cr.translate(x, y0 + dy + off)
            cr.rotate(ang)
            cr.scale(min(sx, 1.25), 1.0)
            cr.move_to(0, 0)
            cr.text_path(ch)
            cr.restore()
            x += cr.text_extents(ch)[4] * min(sx, 1.25) * (0.92 if not tag else 0.85)
    st = random.getstate()
    random.seed(seed)
    rnd.seed(seed)
    # sombra 3D (extrusión hacia abajo-derecha)
    cr.set_line_join(cairo.LINE_JOIN_ROUND)
    if not tag:
        for k in range(14, 0, -1):
            rnd.seed(seed)
            letters_path(k * 1.6, k * 1.6)
            cr.set_source_rgb(*shadow)
            cr.set_line_width(size * 0.16)
            cr.stroke_preserve()
            cr.fill()
    # contorno exterior grueso (hace las letras "burbuja")
    rnd.seed(seed)
    letters_path()
    cr.set_source_rgb(*outline)
    cr.set_line_width(size * (0.16 if not tag else 0.06))
    cr.stroke_preserve()
    cr.fill()
    # relleno con degradado
    rnd.seed(seed)
    letters_path()
    g = cairo.LinearGradient(0, y0 - size * 0.8, 0, y0 + size * 0.1)
    g.add_color_stop_rgb(0, *fill_a)
    g.add_color_stop_rgb(1, *fill_b)
    cr.set_source(g)
    cr.set_line_width(size * (0.07 if not tag else 0.0))
    if not tag:
        cr.stroke_preserve()
    cr.fill()
    if not tag:
        # brillos: rayitas blancas en la parte de arriba de cada letra
        cr.save()
        rnd.seed(seed)
        letters_path()
        cr.clip()
        cr.set_source_rgba(1, 1, 1, 0.75)
        cr.set_line_width(size * 0.025)
        cr.set_line_cap(cairo.LINE_CAP_ROUND)
        for i in range(len(text) * 2):
            bx = x0 + rnd.uniform(0, ext_w * min(sx, 1.25))
            by = y0 - size * rnd.uniform(0.45, 0.65)
            cr.move_to(bx, by)
            cr.line_to(bx + size * 0.08, by - size * 0.03)
            cr.stroke()
        # burbujas/estrellitas de pintura dentro
        for i in range(10):
            cr.arc(x0 + rnd.uniform(0, ext_w), y0 - rnd.uniform(0, size * 0.6), rnd.uniform(3, 9), 0, 2 * math.pi)
            cr.set_source_rgba(1, 1, 1, 0.35)
            cr.fill()
        cr.restore()
    # goterones de pintura
    for i in range(7 if not tag else 4):
        dx = x0 + rnd.uniform(0.05, 0.95) * ext_w * min(sx, 1.25)
        top = y0 + size * 0.05
        L = rnd.uniform(0.05, 0.28) * h
        cr.set_source_rgb(*(fill_b if rnd.random() < 0.6 else outline))
        wdt = rnd.uniform(3, 7)
        cr.rectangle(dx - wdt * 0.5, top, wdt, L)
        cr.fill()
        cr.arc(dx, top + L, wdt * 0.8, 0, 2 * math.pi)
        cr.fill()
    # niebla de spray alrededor
    img = Image.frombuffer("RGBA", (w, h), bytes(surf.get_data()), "raw", "BGRA", 0, 1)
    random.setstate(st)
    return img


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "assets/graffiti"
    os.makedirs(out, exist_ok=True)
    pieces = {
        "groove": ("GROOVE", (0.35, 0.7, 1.0), (0.1, 0.25, 0.75), (0.02, 0.02, 0.05), (0.05, 0.1, 0.3), False),
        "skone": ("SKONE", (0.6, 1.0, 0.4), (0.1, 0.55, 0.2), (0.02, 0.05, 0.02), (0.05, 0.2, 0.08), False),
        "sbor": ("SBOR", (0.55, 1.0, 0.6), (0.05, 0.5, 0.25), (0.0, 0.0, 0.0), (0.02, 0.15, 0.1), False),
        "prc": ("PRC", (0.95, 0.95, 0.95), (0.7, 0.7, 0.72), (0.05, 0.05, 0.05), (0.2, 0.2, 0.22), False),
        "esoof": ("esoof", (0.7, 0.9, 1.0), (0.3, 0.6, 0.9), (0.05, 0.05, 0.1), (0, 0, 0), True),
        "row": ("ROW", (0.95, 0.95, 0.95), (0.85, 0.85, 0.85), (0.1, 0.1, 0.1), (0, 0, 0), True),
        "sk8": ("sk8", (0.35, 0.65, 0.95), (0.25, 0.5, 0.85), (0.05, 0.05, 0.1), (0, 0, 0), True),
    }
    for i, (k, v) in enumerate(pieces.items()):
        img = piece(*v[:5], seed=i + 3, tag=v[5])
        img.save(os.path.join(out, k + ".webp"), lossless=False, quality=88)
    print(len(pieces), "grafitis")


main()
