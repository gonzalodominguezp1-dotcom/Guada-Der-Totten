#!/usr/bin/env python3
"""
Convierte un archivo .osm exportado desde openstreetmap.org en data/town.json,
que es lo que lee el juego para construir el pueblo.

Uso básico:
    python3 tools/osm_to_json.py mi_pueblo.osm [más.osm ...] data/town.json

Se pueden pasar varias exportaciones: se fusionan y el origen de coordenadas
es el centro de la primera (así no se mueve nada al añadir trozos de mapa).
Con --tanatorio archivo.osm se añade el nivel aparte del tanatorio.

Opciones:
    --crop X0,Z0,X1,Z1   recorta la zona jugable (metros desde el centro de la
                         exportación; X hacia el este, Z hacia el sur)
    --start "Nombre"     lugar donde aparece el jugador (una plaza o edificio
                         con nombre en OSM). Por defecto, la primera plaza.
    --no-fill            no rellenar con casas las calles sin edificios en OSM
    --seed N             semilla para las casas de relleno

En muchos pueblos OSM solo tiene dibujados algunos edificios. Por defecto el
script rellena las fachadas vacías de las calles con casas adosadas, dejando
libres las calles, las plazas y los edificios reales.

Coordenadas de salida: x = metros al este, z = metros al sur (en Godot -Z es
el norte), con el origen en el centro de la zona jugable.
Solo usa la librería estándar de Python.
"""
import argparse
import json
import math
import random
import re
import xml.etree.ElementTree as ET

HIGHWAY_WIDTHS = {
    "primary": 9.0, "secondary": 8.0, "tertiary": 7.0, "residential": 6.0,
    "unclassified": 6.0, "living_street": 5.0, "service": 4.0, "pedestrian": 5.0,
    "track": 3.5, "footway": 2.5, "path": 2.0, "steps": 2.0,
}
NO_FILL_TYPES = {"track", "path", "footway", "steps", "service"}
TALL_BUILDINGS = {"church": 13.0, "cathedral": 18.0, "chapel": 8.0}
POI_KEYS = ("amenity", "shop", "tourism", "leisure", "historic")


# ------------------------------------------------------------------ geometría

def poly_area(p):
    return 0.5 * sum(p[i][0] * p[(i + 1) % len(p)][1] - p[(i + 1) % len(p)][0] * p[i][1] for i in range(len(p)))


def centroid(p):
    return (sum(q[0] for q in p) / len(p), sum(q[1] for q in p) / len(p))


def point_in_poly(pt, poly):
    x, y = pt
    inside = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi + 1e-12) + xi:
            inside = not inside
        j = i
    return inside


def _orient(a, b, c):
    return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])


def segs_intersect(a, b, c, d):
    d1, d2 = _orient(c, d, a), _orient(c, d, b)
    d3, d4 = _orient(a, b, c), _orient(a, b, d)
    return (d1 > 0) != (d2 > 0) and (d3 > 0) != (d4 > 0)


def pt_seg_dist(p, a, b):
    ax, ay = b[0] - a[0], b[1] - a[1]
    L = ax * ax + ay * ay
    t = 0.0 if L == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * ax + (p[1] - a[1]) * ay) / L))
    return math.hypot(p[0] - a[0] - ax * t, p[1] - a[1] - ay * t)


def seg_seg_dist(a, b, c, d):
    if segs_intersect(a, b, c, d):
        return 0.0
    return min(pt_seg_dist(a, c, d), pt_seg_dist(b, c, d), pt_seg_dist(c, a, b), pt_seg_dist(d, a, b))


def poly_seg_dist(poly, a, b):
    if point_in_poly(a, poly) or point_in_poly(b, poly):
        return 0.0
    return min(seg_seg_dist(poly[i], poly[(i + 1) % len(poly)], a, b) for i in range(len(poly)))


def polys_overlap(p, q):
    if any(point_in_poly(v, q) for v in p) or any(point_in_poly(v, p) for v in q):
        return True
    for i in range(len(p)):
        for j in range(len(q)):
            if segs_intersect(p[i], p[(i + 1) % len(p)], q[j], q[(j + 1) % len(q)]):
                return True
    return False


def bbox(p, pad=0.0):
    xs = [v[0] for v in p]
    ys = [v[1] for v in p]
    return (min(xs) - pad, min(ys) - pad, max(xs) + pad, max(ys) + pad)


def bbox_hit(a, b):
    return a[0] <= b[2] and b[0] <= a[2] and a[1] <= b[3] and b[1] <= a[3]


def clip_polyline(pts, rect):
    """Recorta una polilínea a un rectángulo (Liang-Barsky por segmento)."""
    x0, z0, x1, z1 = rect
    out, cur = [], []
    for i in range(len(pts) - 1):
        (ax, az), (bx, bz) = pts[i], pts[i + 1]
        dx, dz = bx - ax, bz - az
        t0, t1, ok = 0.0, 1.0, True
        for p, q in ((-dx, ax - x0), (dx, x1 - ax), (-dz, az - z0), (dz, z1 - az)):
            if p == 0:
                if q < 0:
                    ok = False
                    break
            else:
                r = q / p
                if p < 0:
                    t0 = max(t0, r)
                else:
                    t1 = min(t1, r)
        if not ok or t0 > t1:
            if len(cur) >= 2:
                out.append(cur)
            cur = []
            continue
        a = [ax + dx * t0, az + dz * t0]
        b = [ax + dx * t1, az + dz * t1]
        if not cur:
            cur = [a]
        elif math.dist(cur[-1], a) > 1e-6:
            if len(cur) >= 2:
                out.append(cur)
            cur = [a]
        cur.append(b)
        if t1 < 1.0:
            if len(cur) >= 2:
                out.append(cur)
            cur = []
    if len(cur) >= 2:
        out.append(cur)
    return out


# ------------------------------------------------------------------ OSM

def parse_height(tags, way_id):
    h = tags.get("height")
    if h:
        m = re.match(r"[\d.]+", h.replace(",", "."))
        if m:
            return float(m.group(0))
    levels = tags.get("building:levels")
    if levels:
        m = re.match(r"\d+", levels)
        if m:
            return int(m.group(0)) * 3.1 + 0.4
    b = tags.get("building", "")
    if b in TALL_BUILDINGS:
        return TALL_BUILDINGS[b]
    if b in ("garage", "shed", "hut", "kiosk"):
        return 3.0
    return (1, 2, 2, 2, 3, 3)[int(way_id) % 6] * 3.1 + 0.4


def load_many(srcs):
    nodes, node_tags, ways, seen = {}, {}, [], set()
    bb0 = None
    for src in srcs:
        n, nt, bb, w = load_osm(src)
        nodes.update(n)
        node_tags.update(nt)
        bb0 = bb0 or bb
        for way in w:
            if way[0] not in seen:
                seen.add(way[0])
                ways.append(way)
    return nodes, node_tags, bb0, ways


def add_catastro(path, nodes, ways):
    """Mete las huellas del Catastro (INSPIRE BU, EPSG:25830) como vías OSM building=yes
    con building:levels, y quita los edificios de OSM que caen dentro (duplicados)."""
    import zipfile
    from utm30 import utm30_to_ll
    blobs = []
    if path.lower().endswith(".zip"):
        with zipfile.ZipFile(path) as z:
            for name in z.namelist():
                if name.lower().endswith(".gml") and "building" in name.lower() and "part" not in name.lower():
                    blobs.append(z.read(name))
            if not blobs:
                blobs = [z.read(nm) for nm in z.namelist() if nm.lower().endswith(".gml")]
    else:
        blobs.append(open(path, "rb").read())
    # plantas sobre rasante: vienen en las "partes" de cada edificio
    floors = {}
    if path.lower().endswith(".zip"):
        with zipfile.ZipFile(path) as z:
            for name in z.namelist():
                if name.lower().endswith("buildingpart.gml"):
                    for ev, el in ET.iterparse(z.open(name)):
                        if el.tag.split("}")[-1] == "BuildingPart":
                            gid = None
                            for k_, v_ in el.attrib.items():
                                if k_.endswith("id"):
                                    gid = v_
                            nf = None
                            for sub in el.iter():
                                if sub.tag.split("}")[-1] == "numberOfFloorsAboveGround" and sub.text and sub.text.strip().isdigit():
                                    nf = int(sub.text.strip())
                            if gid and nf:
                                ref = gid.split("_part")[0].replace("ES.SDGC.BU.", "")
                                floors[ref] = max(floors.get(ref, 0), nf)
                            el.clear()
    polys = []
    for blob in blobs:
        root = ET.fromstring(blob)
        for el in root.iter():
            tag = el.tag.split("}")[-1]
            if tag != "Building":
                continue
            levels = None
            pos = None
            for sub in el.iter():
                st = sub.tag.split("}")[-1]
                if st == "numberOfFloorsAboveGround" and sub.text and sub.text.strip().isdigit():
                    levels = int(sub.text.strip())
                elif st == "posList" and pos is None and sub.text:
                    pos = sub.text.split()
            if not pos:
                continue
            v = [float(x) for x in pos]
            pts = [utm30_to_ll(v[i], v[i + 1]) for i in range(0, len(v) - 1, 2)]
            if levels is None:
                gid = next((v_ for k_, v_ in el.attrib.items() if k_.endswith("id")), "")
                levels = floors.get(gid.replace("ES.SDGC.BU.", ""))
            if len(pts) >= 4:
                polys.append((pts, levels))
    # edificios OSM duplicados fuera
    def inside(pt, poly):
        c = False
        j = len(poly) - 1
        for i in range(len(poly)):
            if (poly[i][0] > pt[0]) != (poly[j][0] > pt[0]) and pt[1] < (poly[j][1] - poly[i][1]) * (pt[0] - poly[i][0]) / (poly[j][0] - poly[i][0] + 1e-15) + poly[i][1]:
                c = not c
            j = i
        return c
    # los edificios de OSM se quedan (llevan nombres: bar Chiqui, Ayuntamiento...); se quitan
    # las huellas del Catastro que caen encima de uno de ellos
    osm_polys = []
    for w in ways:
        if "building" in w[1] and w[2] and all(r in nodes for r in w[2]):
            osm_polys.append([nodes[r] for r in w[2]])
    def cen(poly):
        return (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))
    kept = []
    for pts, levels in polys:
        c = cen(pts)
        if any(abs(op[0][0] - c[0]) < 0.002 and abs(op[0][1] - c[1]) < 0.002 and inside(c, op) for op in osm_polys):
            continue
        kept.append((pts, levels))
    polys[:] = kept
    for i, (pts, levels) in enumerate(polys):
        refs = []
        for k, (la, lo) in enumerate(pts):
            nid = str(9_000_000_000 + i * 1000 + k)
            nodes[nid] = (la, lo)
            refs.append(nid)
        if refs[0] != refs[-1]:
            refs.append(refs[0])
        tags = {"building": "yes", "source": "catastro"}
        if levels:
            tags["building:levels"] = str(levels)
        ways.append((str(8_000_000_000 + i), tags, refs))
    return len(polys)


def load_osm(src):
    root = ET.parse(src).getroot()
    nodes, node_tags = {}, {}
    for n in root.iter("node"):
        nodes[n.get("id")] = (float(n.get("lat")), float(n.get("lon")))
        tags = {t.get("k"): t.get("v") for t in n.findall("tag")}
        if tags:
            node_tags[n.get("id")] = tags
    b = root.find("bounds")
    if b is not None:
        bb = (float(b.get("minlat")), float(b.get("minlon")), float(b.get("maxlat")), float(b.get("maxlon")))
    else:
        lats = [p[0] for p in nodes.values()]
        lons = [p[1] for p in nodes.values()]
        bb = (min(lats), min(lons), max(lats), max(lons))
    ways = []
    for way in root.iter("way"):
        tags = {t.get("k"): t.get("v") for t in way.findall("tag")}
        refs = [nd.get("ref") for nd in way.findall("nd")]
        ways.append((way.get("id"), tags, refs))
    return nodes, node_tags, bb, ways


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("files", nargs="+", help="uno o más .osm y, al final, el .json de salida")
    ap.add_argument("--tanatorio", help=".osm del tanatorio (nivel aparte, se llega por el portal)")
    ap.add_argument("--backdrop", help="X0,Z0,X1,Z1: resto del pueblo, solo de fondo (bajo detalle, sin colisión)")
    ap.add_argument("--dem", help="MDT del IGN (GeoTIFF ETRS89 UTM30, p. ej. PNOA_MDT05): relieve -> data/terrain.bin")
    ap.add_argument("--crop", help="X0,Z0,X1,Z1 en metros desde el centro de la exportación")
    ap.add_argument("--start", default="", help="nombre del lugar de inicio")
    ap.add_argument("--no-fill", action="store_true")
    ap.add_argument("--catastro", help="edificios del Catastro (INSPIRE Buildings, .zip o .gml): huellas reales; "
                    "con esto ya no se inventan casas de relleno")
    ap.add_argument("--seed", type=int, default=7)
    args = ap.parse_args()
    rng = random.Random(args.seed)

    if len(args.files) < 2:
        ap.error("faltan archivos: entrada(s) .osm y salida .json")
    args.dst = args.files[-1]
    nodes, node_tags, (minlat, minlon, maxlat, maxlon), ways = load_many(args.files[:-1])
    if args.catastro:
        n_cat = add_catastro(args.catastro, nodes, ways)
        print(f"Catastro: {n_cat} edificios reales (se quitan las casas inventadas)")
        args.no_fill = True
    lat0, lon0 = (minlat + maxlat) / 2, (minlon + maxlon) / 2
    kx = 111320.0 * math.cos(math.radians(lat0))
    kz = 110540.0

    def proj(lat, lon):
        return [(lon - lon0) * kx, -(lat - lat0) * kz]

    full = (proj(maxlat, minlon)[0], proj(maxlat, minlon)[1], proj(minlat, maxlon)[0], proj(minlat, maxlon)[1])
    crop = tuple(float(v) for v in args.crop.split(",")) if args.crop else full
    ox, oz = (crop[0] + crop[2]) / 2, (crop[1] + crop[3]) / 2

    def rel(p):
        return [round(p[0] - ox, 2), round(p[1] - oz, 2)]

    bus_islands = [(st["zone"], (st["center"][0] - ISLAND_HALF, st["center"][1] - ISLAND_HALF,
                                 st["center"][0] + ISLAND_HALF, st["center"][1] + ISLAND_HALF)) for st in BUS_STOPS if st.get("island")]
    extra_islands = [(ei["zone"], tuple(ei["rect"])) for ei in EXTRA_ISLANDS]
    islands = bus_islands + extra_islands
    detail_rects = [crop] + [r for _z, r in islands]

    def in_crop(p, margin=0.0):
        return any(r[0] - margin <= p[0] <= r[2] + margin and r[1] - margin <= p[1] <= r[3] + margin for r in detail_rects)

    buildings, streets, pois, plazas, prefabs = [], [], [], [], []
    for wid, tags, refs in ways:
        pts = [proj(*nodes[r]) for r in refs if r in nodes]
        if len(pts) < 2:
            continue
        closed = len(refs) >= 4 and refs[0] == refs[-1]
        if "building" in tags and closed:
            poly = pts[:-1]
            c = centroid(poly)
            if not in_crop(c):
                continue
            name = tags.get("name", "")
            btype = tags.get("building", "yes")
            if "chiqui" in name.lower():
                prefabs.append({"prefab": "bar_chiqui", "osm_points": [rel(p) for p in poly]})
                pois.append({"name": name, "type": "bar", "pos": rel(c)})
                continue
            if tags.get("amenity") == "place_of_worship" and btype == "yes":
                btype = "church"
            buildings.append({"points": [rel(p) for p in poly],
                              "height": round(parse_height(dict(tags, building=btype), wid), 2),
                              "name": name, "type": btype})
            if name or any(k in tags for k in POI_KEYS):
                pois.append({"name": name, "type": next((tags[k] for k in POI_KEYS if k in tags), btype),
                             "pos": rel(c)})
        elif tags.get("highway") in HIGHWAY_WIDTHS and not (closed and tags.get("area") == "yes"):
            for rr in detail_rects:
              for part in clip_polyline(pts, (rr[0] - 30, rr[1] - 30, rr[2] + 30, rr[3] + 30)):
                streets.append({"points": [rel(p) for p in part], "width": HIGHWAY_WIDTHS[tags["highway"]],
                                "name": tags.get("name", ""), "type": tags["highway"]})
        elif tags.get("place") == "square" or (closed and tags.get("highway") == "pedestrian"):
            poly = pts[:-1] if closed else pts
            c = centroid(poly)
            if in_crop(c):
                plazas.append({"name": tags.get("name", ""), "points": [rel(p) for p in poly]})
                pois.append({"name": tags.get("name", ""), "type": "square", "pos": rel(c)})

    for nid, tags in node_tags.items():
        if nid in nodes and (any(k in tags for k in POI_KEYS)):
            p = proj(*nodes[nid])
            if in_crop(p):
                t = next(tags[k] for k in POI_KEYS if k in tags)
                if t == "drinking_water":
                    t = "fountain"
                pois.append({"name": tags.get("name", ""), "type": t, "pos": rel(p)})

    # Torre de la iglesia: en el extremo oeste de la nave (lo habitual en
    # las iglesias españolas), si OSM no la tiene dibujada aparte.
    for b in list(buildings):
        if b["type"] in ("church", "cathedral", "chapel") and b["type"] != "chapel":
            poly = b["points"]
            west = min(poly, key=lambda v: v[0])
            east = max(poly, key=lambda v: v[0])
            c = centroid(poly)
            d = [c[0] - west[0], c[1] - west[1]]
            L = math.hypot(*d) or 1.0
            tc = [west[0] + d[0] / L * 3.5, west[1] + d[1] / L * 3.5]
            s = 3.0
            buildings.append({"points": [[tc[0] - s, tc[1] - s], [tc[0] + s, tc[1] - s],
                                         [tc[0] + s, tc[1] + s], [tc[0] - s, tc[1] + s]],
                              "height": round(b["height"] + 11.0, 2),
                              "name": "Torre de la iglesia", "type": "tower"})

    fixed = []
    for ex in EXTRA_PREFABS:
        if "front" in ex:
            f = rel(ex["front"])
            if in_crop(ex["front"]):
                pf = {"prefab": ex["prefab"]}
                set_fixed(pf, f, ex["fwd"])
                fixed.append(pf)
            continue
        a = rel(ex["anchor"])
        if in_crop(ex["anchor"]):
            prefabs.append({"prefab": ex["prefab"], "street": ex["street"],
                            "osm_points": [[a[0] - 1, a[1] - 1], [a[0] + 1, a[1] - 1], [a[0] + 1, a[1] + 1], [a[0] - 1, a[1] + 1]]})
    for pf in prefabs:
        place_prefab(pf, streets)
    prefabs.extend(fixed)
    for pf in prefabs:
        buildings[:] = [b for b in buildings
                        if not polys_overlap(b["points"], pf["footprint"])]

    plazuelas = make_plazuelas(buildings, streets)

    # zonas jugables
    playable = []
    for pl in PLAYABLE:
        for wid, tags, refs in ways:
            if tags.get("highway") not in HIGHWAY_WIDTHS:
                continue
            if "way" in pl:
                if wid != pl["way"]:
                    continue
            elif tags.get("name") != pl["street"]:
                continue
            pts = [proj(*nodes[r]) for r in refs if r in nodes]
            if len(pts) < 2:
                continue
            r = pl["rect"]
            for part in clip_polyline(pts, (r[0], r[1], r[2], r[3])):
                part = [q for dr in detail_rects for q in clip_polyline(part, (dr[0] - 5, dr[1] - 5, dr[2] + 5, dr[3] + 5))]
                for pp in part:
                    playable.append({"zone": pl["zone"], "name": pl.get("street", tags.get("name", "")),
                                     "points": [rel(p) for p in pp], "width": HIGHWAY_WIDTHS[tags["highway"]]})
    # zonas de las paradas nuevas: todas las calles cerca de la parada y el
    # propio recorrido del autobús (para que la parada quede dentro de la zona)
    route, stops = bus_loop(ways, nodes, proj)
    for zone, rr in bus_islands:
        st_pos = next(st["center"] for st in BUS_STOPS if st["zone"] == zone)
        inner = (st_pos[0] - ISLAND_PLAY, st_pos[1] - ISLAND_PLAY, st_pos[0] + ISLAND_PLAY, st_pos[1] + ISLAND_PLAY)
        for part in clip_polyline(route, inner):
            if len(part) >= 2:
                playable.append({"zone": zone, "name": "Ruta 726", "points": [rel(p) for p in part], "width": 6.0})
    for zone, rr in bus_islands:
        st_pos = next(st["center"] for st in BUS_STOPS if st["zone"] == zone)
        inner = (st_pos[0] - ISLAND_PLAY, st_pos[1] - ISLAND_PLAY, st_pos[0] + ISLAND_PLAY, st_pos[1] + ISLAND_PLAY)
        for wid, tags, refs in ways:
            if tags.get("highway") not in ("residential", "living_street", "unclassified", "tertiary", "secondary", "pedestrian"):
                continue
            pts = [proj(*nodes[r]) for r in refs if r in nodes]
            for part in clip_polyline(pts, inner):
                if len(part) >= 2 and sum(math.dist(part[i], part[i + 1]) for i in range(len(part) - 1)) > 4.0:
                    playable.append({"zone": zone, "name": tags.get("name", ""), "points": [rel(p) for p in part],
                                     "width": HIGHWAY_WIDTHS[tags["highway"]]})
    areas = []
    for pz in plazuelas:
        areas.append({"zone": "avenida", "name": pz["name"], "points": pz["points"]})
    for a in PLAYABLE_AREAS:
        ar = {"zone": a["zone"], "name": a["name"], "points": [rel(p) for p in a["points"]]}
        if a.get("fence"):
            ar["fence"] = True
            ar["gates"] = [rel(g) for g in a.get("gates", [])]
        areas.append(ar)
    for pl in plazas:
        if pl["name"] in SQUARE_ZONES:
            areas.append({"zone": SQUARE_ZONES[pl["name"]], "name": pl["name"], "points": pl["points"]})
    zone_doors = []
    for zd in ZONE_DOORS:
        if "pos" in zd:
            zone_doors.append({"zone": zd["zone"], "cost": zd["cost"], "label": zd["label"], "pos": rel(zd["pos"]),
                               "dir": zd["dir"], "width": zd["width"]})
            continue
        for wid, tags, refs in ways:
            if tags.get("name") != zd["street"]:
                continue
            pts = [proj(*nodes[r]) for r in refs if r in nodes]
            for i in range(len(pts) - 1):
                a_, b_ = pts[i], pts[i + 1]
                k = zd["axis"]
                lo, hi = sorted((a_[k], b_[k]))
                if lo <= zd["value"] <= hi and hi > lo:
                    t = (zd["value"] - a_[k]) / (b_[k] - a_[k])
                    p = [a_[0] + (b_[0] - a_[0]) * t, a_[1] + (b_[1] - a_[1]) * t]
                    L = math.dist(a_, b_)
                    zone_doors.append({"zone": zd["zone"], "cost": zd["cost"], "label": zd["label"],
                                       "pos": rel(p), "dir": [round((b_[0] - a_[0]) / L, 4), round((b_[1] - a_[1]) / L, 4)],
                                       "width": HIGHWAY_WIDTHS.get(tags.get("highway"), 6.0)})
                    break
            if any(d["label"] == zd["label"] for d in zone_doors):
                break

    real_count = len(buildings)
    if not args.no_fill:
        fill_houses(buildings, streets, plazas, pois, [(r[0] - ox, r[1] - oz, r[2] - ox, r[3] - oz) for r in detail_rects], rng,
                    extra_obstacles=[pf["footprint"] for pf in prefabs] + [a["points"] for a in areas]
                    + [[rel(p) for p in poly] for poly in NO_FILL_AREAS],
                    chalets=[(r[0] - ox, r[1] - oz, r[2] - ox, r[3] - oz) for _z, r in bus_islands],
                    near=[pl["points"] for pl in playable] + [a["points"] + a["points"][:1] for a in areas])

    start = None
    want = args.start.lower()
    for p in pois:
        if want and want in p["name"].lower():
            start = p
            break
    if start is None:
        squares = [p for p in pois if p["type"] == "square"]
        start = squares[0] if squares else None
    if start is None and prefabs:
        start = {"name": "Bar Chiqui", "pos": prefabs[0]["pos"]}
    if start:
        pois.append({"name": "Inicio (" + start["name"] + ")", "type": "start", "pos": start["pos"]})

    half_w, half_h = (crop[2] - crop[0]) / 2, (crop[3] - crop[1]) / 2
    out = {
        "origin_latlon": [lat0, lon0],
        "crop_offset": [round(ox, 2), round(oz, 2)],
        "bounds": [-round(half_w, 2), -round(half_h, 2), round(half_w, 2), round(half_h, 2)],
        "buildings": buildings,
        "streets": streets,
        "plazas": plazas,
        "prefabs": prefabs,
        "plazuelas": plazuelas,
        "playable": playable,
        "areas": areas,
        "zone_doors": zone_doors,
        "pois": pois,
    }
    if args.tanatorio:
        out["tanatorio"] = tanatorio_json(args.tanatorio)
    if args.backdrop:
        out["backdrop"] = backdrop_json(ways, nodes, proj, rel, detail_rects,
                                        tuple(float(v) for v in args.backdrop.split(",")), rng, fill=not args.no_fill)
        print(f"Fondo: {len(out['backdrop']['buildings'])} casas, {len(out['backdrop']['streets'])} tramos de calle")
    if args.dem and args.backdrop:
        out["terrain"] = terrain_export(args.dem, args.dst, lat0, lon0, kx, kz, ox, oz,
                                        tuple(float(v) for v in args.backdrop.split(",")), out)
    out["islands"] = [{"zone": z, "rect": [rel([r[0], r[1]]), rel([r[2], r[3]])]} for z, r in islands]
    out["bus_route"] = [rel(p) for p in route]
    out["bus_stops"] = stops
    out["bus_gates"] = [{"pos": rel(g["pos"]), "dir": g["dir"]} for g in BUS_GATES]
    print(f"Línea 726: {len(stops)} paradas, {stops[-1]['s'] if stops else 0:.0f} m hasta la última")
    with open(args.dst, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False)
    print(f"{real_count} edificios de OSM + {len(buildings) - real_count} casas de relleno, "
          f"{len(streets)} tramos de calle, {len(plazas)} plazas, {len(pois)} lugares")
    print(f"Zona jugable: {crop[2] - crop[0]:.0f} x {crop[3] - crop[1]:.0f} m"
          + (f", inicio en {start['name']}" if start else "") + f"  ->  {args.dst}")


PREFAB_SIZE = {"bar_chiqui": (15.0, 22.0), "bazar": (14.0, 11.0), "sala_groove": (13.0, 9.0),
               "lantica": (16.0, 10.0), "polideportivo": (46.0, 30.0), "ayuntamiento": (16.0, 12.4),
               "instituto": (17.7, 67.9), "colegio": (30.2, 17.9), "artes22": (11.0, 10.0),
               "casa_wawa": (10.0, 9.0), "iglesia": (18.0, 44.0)}  # ancho, fondo (m)

# Edificios hechos a mano que no están en OSM: posición aproximada (x, z en
# metros desde el centro de la exportación) y calle a la que dan.
# Av. Alejandro Rubio 2 (bazar, esquina con Calle Caño) y 6 (Sala Groove).
EXTRA_PREFABS = [
    {"prefab": "bazar", "anchor": [49.5, 118.0], "street": "Alejandro Rubio"},
    {"prefab": "sala_groove", "anchor": [28.0, 121.0], "street": "Alejandro Rubio"},
    # L'Antica: al oeste del aparcamiento, en la acera sur de la avenida
    {"prefab": "lantica", "anchor": [-136.0, 158.0], "street": "Alejandro Rubio"},
    # Segundo Guada: el chalet de la Calle Artes 22 (la ventana del pepino)
    {"prefab": "artes22", "anchor": [-772.0, 853.0], "street": "Calle Artes"},
    # Segundo Guada: la casa de Wawa (dos chalets más abajo), donde está la vaca de juguete
    {"prefab": "casa_wawa", "anchor": [-788.0, 857.5], "street": "Calle Artes"},
    # Iglesia de San Juan Bautista (Plaza Pío XII): fachada y torre al oeste
    {"prefab": "iglesia", "front": [346.5, 91.0], "fwd": [-0.985, 0.17]},
    # Polideportivo: fachada norte (puertas amarillas) mirando a la plaza trasera
    {"prefab": "polideportivo", "front": [-40.3, 191.2], "fwd": [-0.168, -0.986]},
    # Ayuntamiento: sustituye al edificio de OSM, fachada a la Plaza Consistorial
    {"prefab": "ayuntamiento", "front": [231.4, 129.7], "fwd": [-0.248, 0.969]},
    # IES Luis García Berlanga: bloque de piedra en la punta noroeste (da a Camino Chozas)
    # y ala de ladrillo hacia el sureste. Sustituye al edificio 225816396 de OSM.
    {"prefab": "instituto", "front": [-94.75, 470.85], "fwd": [-0.5295, -0.8483]},
    # CEIP Alejandro Rubio: el edificio que da a la Calle Prado Panetes (225816394)
    {"prefab": "colegio", "front": [-31.65, 458.25], "fwd": [0.753, -0.658]},
]

# Zonas jugables (coordenadas de la exportación). Todo lo demás queda fuera,
# cerrado con tapias y escombros.
PLAYABLE = [
    # la avenida entera (L'Antica incluida: su puerta se compra en el propio bar)
    {"zone": "avenida", "street": "Avenida Alejandro Rubio", "rect": [-1e9, -1e9, 61.5, 1e9]},
    {"zone": "poli", "street": "Calle Nogal", "rect": [-1e9, 132, 1e9, 172]},
    {"zone": "plaza", "street": "Calle Pozo", "rect": [-1e9, -1e9, 1e9, 1e9]},
    {"zone": "plaza", "street": "Plaza Libertad", "rect": [-1e9, -1e9, 1e9, 1e9]},
    {"zone": "plaza", "street": "Calle Egido", "rect": [-1e9, -1e9, 305, 1e9]},
    # la iglesia de San Juan Bautista (isla "iglesia"): del final de la Calle Egido
    # a la Plaza del Egido y la Plaza Pío XII
    {"zone": "iglesia", "way": "72678127", "rect": [-1e9, -1e9, 1e9, 1e9]},
    {"zone": "iglesia", "street": "Plaza del Egido", "rect": [-1e9, -1e9, 1e9, 1e9]},
    {"zone": "iglesia", "street": "Plaza Pío XII", "rect": [-1e9, -1e9, 1e9, 1e9]},
    {"zone": "iglesia", "street": "Travesía de la Iglesia", "rect": [-1e9, -1e9, 1e9, 1e9]},
    {"zone": "iglesia", "street": "Calle Iglesia", "rect": [-1e9, -1e9, 1e9, 1e9]},
    # hacia el instituto: Eras de Abajo (desde el callejón de la biblioteca), Eras del
    # Medio, la glorieta, el vial del instituto y un trozo de Prado Panetes (colegio)
    {"zone": "instituto", "street": "Calle Eras de Abajo", "rect": [-1e9, 141, 1e9, 382]},
    {"zone": "instituto", "street": "Calle Eras del Medio", "rect": [-90, 370, -40, 420]},
    {"zone": "instituto", "way": "835855327", "rect": [-1e9, -1e9, 1e9, 1e9]},
    {"zone": "instituto", "way": "938579581", "rect": [-1e9, -1e9, 1e9, 1e9]},
    {"zone": "instituto", "way": "835855322", "rect": [-1e9, -1e9, 1e9, 1e9]},
    {"zone": "instituto", "street": "Calle Prado Panetes", "rect": [-40, 410, -5, 440]},
]
PLAYABLE_AREAS = [
    {"zone": "poli", "name": "Plaza trasera",
     "points": [[-60, 166], [-3, 162], [-3, 186.5], [-17, 187.5], [-61, 194.5]]},
    # callejón entre la biblioteca y el polideportivo (de la plaza trasera a Eras de Abajo)
    {"zone": "instituto", "name": "Callejón de la biblioteca",
     "points": [[-60.5, 189.3], [-74.5, 189.8], [-74.5, 195.6], [-63.4, 195.5], [-60.8, 194.8]]},
    # recinto del instituto: valla verde con dos puertas
    {"zone": "instituto", "name": "Patio del instituto", "fence": True,
     "gates": [[-97.0, 463.8], [-40.0, 437.2]],
     "points": [[-42, 437], [-46, 436], [-80, 454.3], [-105.1, 468.1], [-106.7, 472.9], [-104.9, 476.4],
                [-63.2, 543.6], [-49, 523], [-33.4, 511.8], [-62.7, 463.3], [-30.2, 437.4]]},
]
SQUARE_ZONES = {"Plaza Consistorial": "plaza", "Plaza Libertad": "plaza"}
# Puertas de zona (escombros que se compran): calle, eje y valor donde cortan
ZONE_DOORS = [
    {"zone": "poli", "street": "Calle Nogal", "axis": 1, "value": 141.0, "cost": 1000,
     "label": "despejar la Calle Nogal (polideportivo)"},
    {"zone": "plaza", "street": "Calle Pozo", "axis": 0, "value": 73.0, "cost": 1250,
     "label": "despejar la Calle Pozo (plaza del Ayuntamiento)"},
    {"zone": "instituto", "pos": [-61.6, 192.2], "dir": [-1.0, 0.0], "width": 2.0, "cost": 1500,
     "label": "despejar el callejón (hacia el instituto)"},
    {"zone": "iglesia", "pos": [300.4, 137.0], "dir": [-0.24, -0.97], "width": 7.0, "cost": 1250,
     "label": "despejar el paso (hacia la iglesia)"},
]


# Recintos donde no se ponen casas de relleno (patio del CEIP Alejandro Rubio)
NO_FILL_AREAS = [
    [[-30.2, 437.4], [10.9, 482.7], [67.7, 513.9], [60.5, 528.0], [50.0, 548.7], [46.3, 556.3], [37.0, 573.9],
     [25.7, 596.3], [-15.0, 570.2], [-47.7, 558.3], [-63.2, 543.6], [-49.0, 523.0], [-33.4, 511.8], [-62.7, 463.3]],
]


# ------------------------------------------------------------------ relieve

TERRAIN_STEP = 5.0
TERRAIN_REF = [-38.0, 132.0]   # Bar Chiqui: altura 0 del juego


def terrain_export(dem_path, dst, lat0, lon0, kx, kz, ox, oz, rect, out):
    """Muestrea el MDT en una rejilla (coordenadas del juego) y la guarda en
    terrain.bin (float32, alturas relativas al Bar Chiqui). Necesita numpy y PIL."""
    import os
    import numpy as np
    from PIL import Image
    import importlib.util
    spec = importlib.util.spec_from_file_location("utm30", os.path.join(os.path.dirname(__file__), "utm30.py"))
    utm = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(utm)
    im = Image.open(dem_path)
    dem = np.array(im, dtype=np.float32)
    tie = im.tag_v2.get(33922)
    scale = im.tag_v2.get(33550)
    e0, n0, px = tie[3], tie[4], scale[0]

    def h_orig(x, z):
        E, N = utm.ll_to_utm30(lat0 - z / kz, lon0 + x / kx)
        c = (E - e0) / px - 0.5
        r = (n0 - N) / px - 0.5
        c0, r0 = int(c), int(r)
        fc, fr = c - c0, r - r0
        v = dem[r0:r0 + 2, c0:c0 + 2]
        return float(v[0, 0] * (1 - fc) * (1 - fr) + v[0, 1] * fc * (1 - fr) + v[1, 0] * (1 - fc) * fr + v[1, 1] * fc * fr)

    ref = h_orig(*TERRAIN_REF)
    nx = int((rect[2] - rect[0]) / TERRAIN_STEP) + 1
    nz = int((rect[3] - rect[1]) / TERRAIN_STEP) + 1
    grid = np.zeros((nz, nx), dtype=np.float32)
    for j in range(nz):
        for i in range(nx):
            grid[j, i] = h_orig(rect[0] + i * TERRAIN_STEP, rect[1] + j * TERRAIN_STEP) - ref
    path = os.path.join(os.path.dirname(dst), "terrain.bin")
    grid.astype("<f4").tofile(path)
    # tanatorio: dónde está de verdad y luces del pueblo vistas desde allí
    tan = out.get("tanatorio")
    if tan and tan.get("latlon"):
        la, lo = tan["latlon"]
        tx, tz = (lo - lon0) * kx, -(la - lat0) * kz
        th = h_orig(tx, tz) - ref
        lights = []
        bl = out.get("backdrop", {}).get("buildings", []) + out.get("buildings", [])
        for k, b in enumerate(bl):
            if k % 6:
                continue
            c = centroid(b["points"])
            gx, gz = c[0] + ox, c[1] + oz
            d = math.hypot(gx - tx, gz - tz)
            if 250 < d < 1800:
                lights.append([round(gx - tx, 1), round(h_orig(gx, gz) - ref - th + 4.0, 1), round(gz - tz, 1)])
        tan["town_lights"] = lights
        print(f"Tanatorio a {th:+.1f} m sobre el bar; {len(lights)} luces del pueblo a la vista")
    print(f"Relieve: {nx} x {nz} puntos cada {TERRAIN_STEP:.0f} m (de {grid.min():+.1f} a {grid.max():+.1f} m) -> {path}")
    return {"origin": [round(rect[0] - ox, 2), round(rect[1] - oz, 2)], "step": TERRAIN_STEP, "nx": nx, "nz": nz,
            "file": "terrain.bin"}


# ------------------------------------------------------------------ fondo

def backdrop_json(ways, nodes, proj, rel, rects_in, rect, rng, fill=True):
    """El resto del pueblo, fuera del recorte jugable: calles y casas (de OSM y
    de relleno) para verlas de lejos entre la niebla. Sin colisión ni interiores."""
    def outside(p):
        return not any(c[0] - 2 <= p[0] <= c[2] + 2 and c[1] - 2 <= p[1] <= c[3] + 2 for c in rects_in)

    def inside_rect(p):
        return rect[0] <= p[0] <= rect[2] and rect[1] <= p[1] <= rect[3]

    streets, buildings = [], []
    for wid, tags, refs in ways:
        pts = [proj(*nodes[r]) for r in refs if r in nodes]
        if len(pts) < 2:
            continue
        if tags.get("highway") in HIGHWAY_WIDTHS and tags["highway"] not in ("path", "footway", "steps", "track"):
            # trocear en tramos de ~5 m y quedarse con los de fuera del recorte
            run = []
            for i in range(len(pts) - 1):
                a, b = pts[i], pts[i + 1]
                n = max(1, int(math.dist(a, b) / 5.0))
                for k in range(n):
                    p0 = [a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n]
                    p1 = [a[0] + (b[0] - a[0]) * (k + 1) / n, a[1] + (b[1] - a[1]) * (k + 1) / n]
                    mid = [(p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2]
                    if outside(mid) and inside_rect(mid):
                        if not run:
                            run = [p0]
                        run.append(p1)
                    elif run:
                        streets.append({"points": run, "width": HIGHWAY_WIDTHS[tags["highway"]], "type": tags["highway"], "name": ""})
                        run = []
            if run:
                streets.append({"points": run, "width": HIGHWAY_WIDTHS[tags["highway"]], "type": tags["highway"], "name": ""})
        elif "building" in tags and refs[0] == refs[-1] and len(refs) >= 4:
            poly = pts[:-1]
            c = centroid(poly)
            if outside(c) and inside_rect(c):
                buildings.append({"points": poly, "height": parse_height(tags, wid), "name": "", "type": "yes"})
    crop_polys = [[[c[0], c[1]], [c[2], c[1]], [c[2], c[3]], [c[0], c[3]]] for c in rects_in]
    # casas solo en calles del casco (no en carreteras ni caminos de las afueras)
    urban = [s_ for s_ in streets if s_["type"] in ("residential", "living_street", "pedestrian")]
    if fill:
        fill_houses(buildings, urban, [], [], rect, rng, extra_obstacles=crop_polys
                + [s_["points"] for s_ in streets if s_["type"] not in ("residential", "living_street", "pedestrian")])
    out_b = [{"points": [rel(p) for p in b["points"]], "height": round(b["height"], 1)} for b in buildings]
    out_s = [{"points": [rel(p) for p in s_["points"]], "width": s_["width"]} for s_ in streets]
    return {"buildings": out_b, "streets": out_s, "rect": [rel([rect[0], rect[1]]), rel([rect[2], rect[3]])]}


# Paradas de la línea 726 (coordenadas de la exportación). Las que llevan
# "island" son zonas jugables nuevas alrededor de la parada.
# Recorrido (foto del usuario): Chiqui → Eras de Abajo → instituto → Segundo Guada
# → vuelta a la avenida por el oeste → Chiqui. "via": puntos por los que pasar.
BUS_STOPS = [
    {"name": "Bar Chiqui", "zone": "avenida", "pos": [-20, 135.8]},
    {"name": "Instituto", "zone": "instituto", "pos": [-92, 453.5]},
    {"name": "Segundo Guada", "zone": "segundo", "pos": [-800, 790], "island": True, "center": [-785, 850]},
]
BUS_RETURN_VIA = [[-209, 153]]   # entra en la avenida por el oeste (pasa por L'Antica)
ISLAND_HALF = 105.0    # mitad del lado del recuadro con detalle de la parada nueva
# Más recuadros con detalle pegados al recorte principal (coordenadas de la exportación):
# la avenida al oeste de L'Antica (coche de Triger) y la iglesia de San Juan Bautista.
EXTRA_ISLANDS = [
    {"zone": "oeste", "rect": [-282.0, 112.0, -172.0, 222.0]},
    {"zone": "iglesia", "rect": [259.0, 15.0, 432.0, 185.0]},
]
ISLAND_PLAY = 80.0     # calles jugables alrededor
# Barrera "SOLO BUS" en Eras de Abajo, junto a la avenida
BUS_GATES = [{"pos": [-73.6, 154.9], "dir": [0.0704, 0.9975]}]
DRIVABLE = {"primary": 1.0, "secondary": 1.0, "tertiary": 1.0, "residential": 1.0, "unclassified": 1.0,
            "living_street": 1.3, "service": 3.0, "pedestrian": 4.0}


def bus_loop(ways, nodes, proj):
    """Ruta circular: el tramo avenida-instituto a mano (BUS_ROUTE) y el resto por
    el camino más corto entre paradas por las calles de OSM."""
    import heapq
    adj = {}
    for wid, tags, refs in ways:
        k = DRIVABLE.get(tags.get("highway"))
        if k is None:
            continue
        ok = [r for r in refs if r in nodes]
        for a, b in zip(ok, ok[1:]):
            d = math.dist(proj(*nodes[a]), proj(*nodes[b])) * k
            adj.setdefault(a, []).append((b, d))
            adj.setdefault(b, []).append((a, d))
    pos = {n: proj(*nodes[n]) for n in adj}

    def nearest(p):
        return min(pos, key=lambda n: math.dist(pos[n], p))

    def path(a, b):
        dist, prev, q = {a: 0.0}, {}, [(0.0, a)]
        while q:
            d, u = heapq.heappop(q)
            if u == b:
                break
            if d > dist.get(u, 1e18):
                continue
            for v, w in adj[u]:
                nd = d + w
                if nd < dist.get(v, 1e18):
                    dist[v], prev[v] = nd, u
                    heapq.heappush(q, (nd, v))
        out = [b]
        while out[-1] != a:
            out.append(prev[out[-1]])
        return [pos[n] for n in reversed(out)]

    route = [list(p) for p in BUS_ROUTE]
    targets = [st["pos"] for st in BUS_STOPS[1:]] + BUS_RETURN_VIA + [BUS_STOPS[0]["pos"]]
    for i in range(1, len(targets)):
        a = nearest(targets[i - 1])
        b = nearest(targets[i])
        seg = path(a, b)
        route += [list(p) for p in seg]
    # quitar puntos repetidos y suavizar las esquinas (Chaikin)
    clean = [route[0]]
    for p in route[1:]:
        if math.dist(p, clean[-1]) > 0.5:
            clean.append(p)
    for _ in range(2):
        sm = [clean[0]]
        for a, b in zip(clean, clean[1:]):
            if math.dist(a, b) < 3.0:
                sm.append(b)
                continue
            L = math.dist(a, b)
            k = min(0.25, 4.0 / L)   # redondear solo los últimos metros de cada esquina
            sm.append([a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k])
            sm.append([b[0] - (b[0] - a[0]) * k, b[1] - (b[1] - a[1]) * k])
        sm.append(clean[-1])
        clean = sm
    acc = [0.0]
    for a, b in zip(clean, clean[1:]):
        acc.append(acc[-1] + math.dist(a, b))
    stops = []
    start = 0
    for st in BUS_STOPS:
        # la parada: el punto de la ruta más cercano (en orden, sin volver atrás)
        best = min(range(start, len(clean)), key=lambda i: math.dist(clean[i], st["pos"]) + (0 if i >= start else 1e9))
        stops.append({"name": st["name"], "zone": st["zone"], "s": round(acc[best], 1)})
        start = best + 1
    return clean, stops


# Línea 726 (autobús interurbano verde): parada en la Av. Alejandro Rubio y en el
# instituto, por Eras de Abajo, Eras del Medio, la glorieta y el vial del IES.
BUS_ROUTE = [[-20, 135.8], [-33, 137], [-76, 141], [-71, 212], [-75, 249], [-70, 277], [-66, 308], [-64, 360],
             [-65, 365], [-68, 369], [-84, 381], [-65, 403], [-55, 412], [-46, 413], [-47, 415], [-48, 418],
             [-47, 420], [-43, 424], [-41, 426], [-52, 431], [-92, 453.5]]


# ------------------------------------------------------------------ tanatorio
# Nivel aparte al que se llega por el portal del instituto. Del .osm solo se usa
# el tanatorio, los caminos y el aparcamiento; el cementerio NO se modela (solo
# se usa su contorno para cerrarlo con un muro y cipreses, por respeto).
TANATORIO_BUILDING = "1227455387"
TANATORIO_RADIUS = 75.0


def tanatorio_json(src):
    nodes, _nt, _bb, ways = load_osm(src)
    by_id = {w[0]: w for w in ways}
    if TANATORIO_BUILDING not in by_id:
        return None
    refs = by_id[TANATORIO_BUILDING][2]
    lat0 = sum(nodes[r][0] for r in refs[:-1]) / (len(refs) - 1)
    lon0 = sum(nodes[r][1] for r in refs[:-1]) / (len(refs) - 1)
    kx = 111320.0 * math.cos(math.radians(lat0))
    kz = 110540.0

    def proj(r):
        la, lo = nodes[r]
        return [round((lo - lon0) * kx, 2), round(-(la - lat0) * kz, 2)]

    out = {"building": [], "roads": [], "parking": [], "cemetery": [], "latlon": [lat0, lon0]}
    for wid, tags, refs in ways:
        pts = [proj(r) for r in refs if r in nodes]
        if not pts or min(math.hypot(*p) for p in pts) > TANATORIO_RADIUS:
            continue
        closed = refs[0] == refs[-1]
        if wid == TANATORIO_BUILDING:
            out["building"] = pts[:-1]
        elif tags.get("landuse") == "cemetery":
            out["cemetery"].append(pts[:-1] if closed else pts)
        elif tags.get("amenity") == "parking" and closed:
            out["parking"].append(pts[:-1])
        elif tags.get("highway") in HIGHWAY_WIDTHS:
            out["roads"].append({"points": pts, "width": HIGHWAY_WIDTHS[tags["highway"]] + 1.0,
                                 "name": tags.get("name", "")})
    return out


def set_fixed(pf, front, fwd):
    """Prefab con posición y orientación fijas (frente y dirección hacia fuera)."""
    w, d = PREFAB_SIZE[pf["prefab"]]
    L = math.hypot(*fwd)
    fwd = (fwd[0] / L, fwd[1] / L)
    right = (-fwd[1], fwd[0])
    pf["pos"] = [round(front[0], 2), round(front[1], 2)]
    pf["yaw"] = round(math.atan2(fwd[0], fwd[1]), 4)
    hw = w / 2 + 0.3
    back = [front[0] - fwd[0] * (d + 0.3), front[1] - fwd[1] * (d + 0.3)]
    pf["footprint"] = [
        [round(front[0] + right[0] * hw, 2), round(front[1] + right[1] * hw, 2)],
        [round(front[0] - right[0] * hw, 2), round(front[1] - right[1] * hw, 2)],
        [round(back[0] - right[0] * hw, 2), round(back[1] - right[1] * hw, 2)],
        [round(back[0] + right[0] * hw, 2), round(back[1] + right[1] * hw, 2)],
    ]


def place_prefab(pf, streets):
    """Coloca el prefab con el frente mirando a la calle más cercana."""
    poly = pf["osm_points"]
    c = centroid(poly)
    best = None
    for s in streets:
        if s["type"] in NO_FILL_TYPES:
            continue
        if pf.get("street") and pf["street"] not in s["name"]:
            continue
        for i in range(len(s["points"]) - 1):
            a, b = s["points"][i], s["points"][i + 1]
            d = pt_seg_dist(c, a, b)
            if best is None or d < best[0]:
                best = (d, a, b)
    _, a, b = best
    L = math.dist(a, b)
    dx, dz = (b[0] - a[0]) / L, (b[1] - a[1]) / L
    # punto de la calle más cercano al edificio
    t = max(0.0, min(L, (c[0] - a[0]) * dx + (c[1] - a[1]) * dz))
    q = [a[0] + dx * t, a[1] + dz * t]
    nx, nz = c[0] - q[0], c[1] - q[1]
    nl = math.hypot(nx, nz)
    nx, nz = nx / nl, nz / nl            # de la calle hacia el edificio
    fwd = (-nx, -nz)                     # el frente mira a la calle
    w, d = PREFAB_SIZE[pf["prefab"]]
    # frente del edificio: al borde de la acera (ancho calle/2 + 1.8 m)
    street_w = 6.0
    for s in streets:
        if a in s["points"]:
            street_w = s["width"]
    front = [q[0] + nx * (street_w / 2 + 1.8), q[1] + nz * (street_w / 2 + 1.8)]
    right = (-fwd[1], fwd[0])
    # en Godot: yaw tal que el eje +Z local apunte a "fwd"
    pf["pos"] = [round(front[0], 2), round(front[1], 2)]
    pf["yaw"] = round(math.atan2(fwd[0], fwd[1]), 4)
    hw = w / 2 + 0.3
    back = [front[0] - fwd[0] * (d + 0.3), front[1] - fwd[1] * (d + 0.3)]
    pf["footprint"] = [
        [round(front[0] + right[0] * hw, 2), round(front[1] + right[1] * hw, 2)],
        [round(front[0] - right[0] * hw, 2), round(front[1] - right[1] * hw, 2)],
        [round(back[0] - right[0] * hw, 2), round(back[1] - right[1] * hw, 2)],
        [round(back[0] + right[0] * hw, 2), round(back[1] + right[1] * hw, 2)],
    ]
    del pf["osm_points"]
    pf.pop("street", None)


PLAZUELA_NAMES = ("juventud", "hogar del mayor")


def make_plazuelas(buildings, streets):
    """Zona entre la fachada y la acera (Casa de la Juventud, Hogar del Mayor):
    la acera se mete hacia dentro y hay bancos. Aquí no se ponen casas."""
    out = []
    for b in buildings:
        if not any(n in b["name"].lower() for n in PLAZUELA_NAMES):
            continue
        c = centroid(b["points"])
        best = None
        for st in streets:
            if st["type"] in NO_FILL_TYPES:
                continue
            for i in range(len(st["points"]) - 1):
                a, q = st["points"][i], st["points"][i + 1]
                d = pt_seg_dist(c, a, q)
                if best is None or d < best[0]:
                    best = (d, a, q, st["width"])
        if best is None:
            continue
        _, a, q, w = best
        L = math.dist(a, q)
        dx, dz = (q[0] - a[0]) / L, (q[1] - a[1]) / L
        nx, nz = -dz, dx
        if (c[0] - a[0]) * nx + (c[1] - a[1]) * nz < 0:
            nx, nz = -nx, -nz
        along = [(p[0] - a[0]) * dx + (p[1] - a[1]) * dz for p in b["points"]]
        across = [(p[0] - a[0]) * nx + (p[1] - a[1]) * nz for p in b["points"]]
        t0, t1 = min(along) - 1.0, max(along) + 1.0
        s0, s1 = w / 2 + 0.3, min(across) - 0.2
        if s1 - s0 < 2.0:
            continue
        P = lambda t, s_: [round(a[0] + dx * t + nx * s_, 2), round(a[1] + dz * t + nz * s_, 2)]
        out.append({"name": b["name"], "points": [P(t0, s0), P(t1, s0), P(t1, s1), P(t0, s1)],
                    "dir": [round(dx, 4), round(dz, 4)], "normal": [round(nx, 4), round(nz, 4)]})
    return out


FILL_NEAR = 70.0   # solo se rellenan casas a esta distancia de lo jugable (rendimiento)


def fill_houses(buildings, streets, plazas, pois, rect, rng, extra_obstacles=(), near=(), chalets=()):
    """Coloca casas adosadas a lo largo de las calles donde OSM no tiene edificios."""
    near_segs = []
    for line in near:
        for i in range(len(line) - 1):
            near_segs.append((line[i], line[i + 1], bbox([line[i], line[i + 1]], FILL_NEAR)))
    rects = rect if isinstance(rect, list) else [rect]
    inners = [(r[0] + 2, r[1] + 2, r[2] - 2, r[3] - 2) for r in rects]
    seg_list = []  # (a, b, radio libre, bbox)
    for s in streets:
        r = s["width"] / 2 + 0.6
        for i in range(len(s["points"]) - 1):
            a, b = s["points"][i], s["points"][i + 1]
            seg_list.append((a, b, r, bbox([a, b], r)))
    obstacles = [(b["points"], bbox(b["points"], 0.4)) for b in buildings]
    obstacles += [(p["points"], bbox(p["points"], 1.0)) for p in plazas]
    obstacles += [(p, bbox(p, 1.0)) for p in extra_obstacles]
    keep_clear = [p["pos"] for p in pois if p["type"] in ("fountain", "square")]

    def ok(poly):
        c0 = centroid(poly)
        poly = [[v[0] + (c0[0] - v[0]) * 0.03, v[1] + (c0[1] - v[1]) * 0.03] for v in poly]
        if not any(all(inner[0] <= v[0] <= inner[2] and inner[1] <= v[1] <= inner[3] for v in poly) for inner in inners):
            return False
        bb = bbox(poly)
        for a, b, r, sb in seg_list:
            if bbox_hit(bb, sb) and poly_seg_dist(poly, a, b) < r:
                return False
        for q, qb in obstacles:
            if bbox_hit(bb, qb) and polys_overlap(poly, q):
                return False
        c = centroid(poly)
        if near_segs and not any(sb[0] <= c[0] <= sb[2] and sb[1] <= c[1] <= sb[3] and pt_seg_dist(c, a, b) < FILL_NEAR
                                 for a, b, sb in near_segs):
            return False
        return all(math.dist(c, k) > 9.0 for k in keep_clear)

    for s in streets:
        if s["type"] in NO_FILL_TYPES:
            continue
        pts = s["points"]
        off = s["width"] / 2 + 0.7
        for side in (1, -1):
            for i in range(len(pts) - 1):
                a, b = pts[i], pts[i + 1]
                L = math.dist(a, b)
                if L < 5:
                    continue
                dx, dz = (b[0] - a[0]) / L, (b[1] - a[1]) / L
                nx, nz = -dz * side, dx * side
                # urbanización de chalets: casas separadas y retranqueadas (jardín delante)
                mid = [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2]
                chalet = any(r[0] <= mid[0] <= r[2] and r[1] <= mid[1] <= r[3] for r in chalets)
                t = 1.0
                while t < L - 3.0:
                    w = rng.uniform(6.0, 10.5)
                    depth = rng.uniform(8.0, 12.0)
                    w = min(w, L - t)
                    if w < 4.0:
                        break
                    o = off + rng.uniform(0.0, 0.3) + (4.5 if chalet else 0.0)
                    p0 = [a[0] + dx * t + nx * o, a[1] + dz * t + nz * o]
                    p1 = [p0[0] + dx * w, p0[1] + dz * w]
                    p2 = [p1[0] + nx * depth, p1[1] + nz * depth]
                    p3 = [p0[0] + nx * depth, p0[1] + nz * depth]
                    poly = [p0, p1, p2, p3]
                    if not ok(poly):
                        # prueba más estrecha y menos profunda (esquinas, huecos)
                        w2, d2 = w * 0.6, depth * 0.6
                        p1 = [p0[0] + dx * w2, p0[1] + dz * w2]
                        p2 = [p1[0] + nx * d2, p1[1] + nz * d2]
                        p3 = [p0[0] + nx * d2, p0[1] + nz * d2]
                        poly = [p0, p1, p2, p3]
                        w = w2
                    if ok(poly):
                        poly = [[round(v[0], 2), round(v[1], 2)] for v in poly]
                        floors = rng.choices([1, 2, 3], weights=[2, 6, 2])[0]
                        buildings.append({"points": poly, "height": round(floors * 3.1 + rng.uniform(0.2, 0.6), 2),
                                          "name": "", "type": "fill"})
                        obstacles.append((poly, bbox(poly, 0.4)))
                    t += w + (rng.uniform(3.0, 5.0) if chalet else (rng.uniform(1.5, 3.0) if rng.random() < 0.12 else 0.0))


if __name__ == "__main__":
    main()
