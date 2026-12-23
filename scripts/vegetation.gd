## Vegetación de la sierra de Madrid: encinas, fresnos, pinos piñoneros y matorral
## (jara y retama). Va en jardines, parques y campo; los descampados se quedan
## pelados (manchas de ruido de baja frecuencia y la explanada junto al poli).
## Todo con MultiMesh por trozos de 200 m para que el PC lo aguante.
extends RefCounted

const CHUNK := 200.0
const STEP := 8.5            # rejilla de muestreo (m)

enum Sp { ENCINA, FRESNO, PINO, JARA, RETAMA }

static var _meshes := {}


static func build(town) -> void:
	var root := Node3D.new()
	root.name = "Vegetacion"
	town.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1979
	var noise := FastNoiseLite.new()
	noise.seed = 28067
	noise.frequency = 0.006         # manchas de ~150 m: campo con árboles / descampado pelado
	var gnoise := FastNoiseLite.new()
	gnoise.seed = 5
	gnoise.frequency = 0.05

	var bh := _BuildingHash.new(town)
	# rectángulo total: el fondo (si existe) o el recorte
	var area: Rect2 = town.bounds.grow(60.0)
	var r: Array = town.backdrop_data.get("rect", [])
	if r.size() == 2:
		area = Rect2(Vector2(r[0][0], r[0][1]), Vector2(r[1][0] - r[0][0], r[1][1] - r[0][1]))
	var no_go: Array = []      # descampados conocidos (explanada de tierra junto al polideportivo)
	var poli: Node3D = town.landmark_nodes.get("polideportivo")
	if poli:
		no_go.append([Vector2(poli.global_position.x, poli.global_position.z), 110.0])

	var chunks := {}
	var trunks_playable: Array = []
	var x := area.position.x
	while x < area.end.x:
		var z := area.position.y
		while z < area.end.y:
			var p := Vector2(x + rng.randf_range(-3.5, 3.5), z + rng.randf_range(-3.5, 3.5))
			z += STEP
			var sp := _pick(town, p, rng, noise, gnoise, bh, no_go)
			if sp < 0:
				continue
			var key := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
			if not chunks.has(key):
				chunks[key] = {}
			var lst: Dictionary = chunks[key]
			if not lst.has(sp):
				lst[sp] = []
			var y: float = town.gy(p)
			var s := rng.randf_range(0.75, 1.3)
			var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.1), s)), Vector3(p.x, y - 0.05, p.y))
			var tint := rng.randf_range(-1.0, 1.0)
			lst[sp].append([xf, tint])
			if sp <= Sp.PINO and (town.bounds.has_point(p) or town.in_detail(p)):
				trunks_playable.append(Vector3(p.x, y, p.y))
		x += STEP

	var count := 0
	for key in chunks:
		for sp in chunks[key]:
			var arr: Array = chunks[key][sp]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = _mesh(sp)
			mm.instance_count = arr.size()
			for i in arr.size():
				mm.set_instance_transform(i, arr[i][0])
				var t: float = arr[i][1]
				mm.set_instance_color(i, Color(0.5 + 0.5 * t, 0, 0, 1))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			var center := Vector2((key.x + 0.5) * CHUNK, (key.y + 0.5) * CHUNK)
			if not town.bounds.grow(40.0).has_point(center):
				mi.visibility_range_end = 380.0 if sp <= Sp.PINO else 160.0
				mi.visibility_range_end_margin = 30.0
			if sp >= Sp.JARA:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			count += arr.size()
	# troncos con colisión solo donde se juega (los zombies los rodean: van a la navmesh)
	var shape := CylinderShape3D.new()
	shape.radius = 0.3
	shape.height = 2.5
	for t in trunks_playable:
		var body := StaticBody3D.new()
		body.position = t + Vector3(0, 1.25, 0)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		town.nav_region.add_child(body)
	print("Vegetación: %d plantas (%d con colisión)" % [count, trunks_playable.size()])


## Qué planta va en p (o -1 si nada)
static func _pick(town, p: Vector2, rng: RandomNumberGenerator, noise: FastNoiseLite, gnoise: FastNoiseLite, bh, no_go: Array) -> int:
	for ng in no_go:
		if p.distance_to(ng[0]) < ng[1]:
			return -1
	var db: float = bh.dist(p)
	if db < 2.2:
		return -1
	var dstreet: float = bh.street_dist(p)
	if dstreet < 3.0:
		return -1
	var in_play: bool = town.bounds.has_point(p) or town.in_detail(p)
	if in_play and dstreet < 6.0:
		return -1                 # no estorbar las calles jugables
	for pl in town.plazas:
		if Geometry2D.is_point_in_polygon(p, pl["points"]):
			return -1
	var garden := db < 9.0          # parcela con casa: jardín
	if garden:
		if rng.randf() > (0.22 if in_play else 0.3):
			return -1
		var g := rng.randf()
		if g < 0.35:
			return Sp.PINO
		if g < 0.6:
			return Sp.FRESNO
		if g < 0.75:
			return Sp.ENCINA
		return Sp.JARA
	# campo abierto: dehesa de encinas con matorral, y manchas peladas (descampados)
	var n := noise.get_noise_2dv(p)
	if n < -0.12:
		return -1
	var dens := clampf((n + 0.12) * 1.6, 0.0, 1.0) * (0.45 if in_play else 0.75)
	if rng.randf() > dens:
		return -1
	var k := gnoise.get_noise_2dv(p) * 0.5 + 0.5
	var c := rng.randf()
	if c < 0.42:
		return Sp.ENCINA
	if c < 0.5 and k > 0.55:
		return Sp.FRESNO          # fresnos en las vaguadas (zonas húmedas)
	if c < 0.56:
		return Sp.PINO
	if c < 0.8:
		return Sp.RETAMA
	return Sp.JARA


# ---------------------------------------------------------------- mallas

static func _mesh(sp: int) -> Mesh:
	if _meshes.has(sp):
		return _meshes[sp]
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + sp
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := Color(0.0, 0.0, 0.0, 0.0)       # COLOR.a = 0 -> corteza, 1 -> hoja (lo lee el shader)
	match sp:
		Sp.ENCINA:
			_trunk(st, 0.2, 0.14, 1.6, Vector3.ZERO, 0.08, bark)
			for k in 3:
				_trunk(st, 0.09, 0.05, 1.4, Vector3(0, 1.4, 0), 0.6, bark, k * 2.1)
			_crown(st, Vector3(0, 3.0, 0), Vector3(2.4, 1.6, 2.3), 7, rng, Color(0.16, 0.24, 0.12, 1.0))
		Sp.FRESNO:
			_trunk(st, 0.18, 0.11, 3.2, Vector3.ZERO, 0.04, bark)
			_crown(st, Vector3(0, 5.0, 0), Vector3(2.0, 2.6, 2.0), 7, rng, Color(0.27, 0.36, 0.15, 1.0))
		Sp.PINO:
			_trunk(st, 0.22, 0.13, 6.0, Vector3.ZERO, 0.1, bark)
			for k in 4:
				_trunk(st, 0.08, 0.04, 2.0, Vector3(0, 5.6, 0), 0.9, bark, k * 1.6)
			_crown(st, Vector3(0, 7.2, 0), Vector3(3.6, 1.0, 3.4), 9, rng, Color(0.17, 0.27, 0.13, 1.0))
		Sp.JARA:
			_crown(st, Vector3(0, 0.45, 0), Vector3(0.8, 0.55, 0.8), 4, rng, Color(0.15, 0.2, 0.12, 1.0))
		Sp.RETAMA:
			_crown(st, Vector3(0, 0.6, 0), Vector3(0.9, 0.75, 0.9), 4, rng, Color(0.36, 0.4, 0.18, 1.0))
	st.generate_normals()
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/foliage.gdshader")
	mesh.surface_set_material(0, mat)
	_meshes[sp] = mesh
	return mesh


static func _trunk(st: SurfaceTool, r0: float, r1: float, h: float, base: Vector3, tilt: float, col: Color, yaw := 0.0) -> void:
	var seg := 6
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p00 := base + b * Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var p01 := base + b * Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var p10 := base + b * Vector3(cos(a0) * r1, h, sin(a0) * r1)
		var p11 := base + b * Vector3(cos(a1) * r1, h, sin(a1) * r1)
		for v in [p00, p10, p11, p00, p11, p01]:
			st.set_color(col)
			st.add_vertex(v)


## Copa: varias bolas deformadas unidas (no una esfera perfecta)
static func _crown(st: SurfaceTool, c: Vector3, size: Vector3, blobs: int, rng: RandomNumberGenerator, col: Color) -> void:
	for k in blobs:
		var off := Vector3(rng.randf_range(-0.5, 0.5) * size.x, rng.randf_range(-0.35, 0.35) * size.y, rng.randf_range(-0.5, 0.5) * size.z)
		if k == 0:
			off = Vector3.ZERO
		var rad := Vector3(size.x * rng.randf_range(0.45, 0.65), size.y * rng.randf_range(0.5, 0.75), size.z * rng.randf_range(0.45, 0.65))
		var rings := 5
		var segs := 8
		for i in rings:
			var t0 := PI * i / rings
			var t1 := PI * (i + 1) / rings
			for j in segs:
				var f0 := TAU * j / segs
				var f1 := TAU * (j + 1) / segs
				var q := [_sph(t0, f0), _sph(t1, f0), _sph(t1, f1), _sph(t0, f1)]
				var vs := []
				for d in q:
					var jit := 1.0 + rng.randf_range(-0.12, 0.12)
					vs.append(c + off + Vector3(d.x * rad.x, d.y * rad.y, d.z * rad.z) * jit)
				for v in [vs[0], vs[1], vs[2], vs[0], vs[2], vs[3]]:
					st.set_color(col)
					st.add_vertex(v)


static func _sph(t: float, f: float) -> Vector3:
	return Vector3(sin(t) * cos(f), cos(t), sin(t) * sin(f))


# ---------------------------------------------------------------- distancias rápidas

class _BuildingHash:
	var cells := {}
	var scells := {}
	const C := 20.0

	func _init(town) -> void:
		var lists: Array = [town.buildings]
		if town.backdrop_data.get("buildings") is Array:
			lists.append(town.backdrop_data["buildings"])
		for lst in lists:
			for b in lst:
				var pts = b["points"]
				var poly := PackedVector2Array()
				for q in pts:
					poly.append(q if q is Vector2 else Vector2(q[0], q[1]))
				var rc := Rect2(poly[0], Vector2.ZERO)
				for q in poly:
					rc = rc.expand(q)
				_add(cells, rc.grow(10.0), poly)
		var slists: Array = [town.streets]
		if town.backdrop_data.get("streets") is Array:
			slists.append(town.backdrop_data["streets"])
		for lst in slists:
			for s in lst:
				var pts = s["points"]
				var w: float = s.get("width", 6.0)
				for i in pts.size() - 1:
					var a: Vector2 = pts[i] if pts[i] is Vector2 else Vector2(pts[i][0], pts[i][1])
					var b2: Vector2 = pts[i + 1] if pts[i + 1] is Vector2 else Vector2(pts[i + 1][0], pts[i + 1][1])
					var rc := Rect2(a, Vector2.ZERO).expand(b2).grow(w + 8.0)
					_add(scells, rc, [a, b2, w])

	func _add(dict: Dictionary, rc: Rect2, item) -> void:
		for cx in range(floori(rc.position.x / C), floori(rc.end.x / C) + 1):
			for cz in range(floori(rc.position.y / C), floori(rc.end.y / C) + 1):
				var k := Vector2i(cx, cz)
				if not dict.has(k):
					dict[k] = []
				dict[k].append(item)

	func dist(p: Vector2) -> float:
		var k := Vector2i(floori(p.x / C), floori(p.y / C))
		var best := 99.0
		for poly in cells.get(k, []):
			if Geometry2D.is_point_in_polygon(p, poly):
				return 0.0
			for i in poly.size():
				var q := Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()])
				best = minf(best, p.distance_to(q))
		return best

	func street_dist(p: Vector2) -> float:
		var k := Vector2i(floori(p.x / C), floori(p.y / C))
		var best := 99.0
		for seg in scells.get(k, []):
			var q := Geometry2D.get_closest_point_to_segment(p, seg[0], seg[1])
			best = minf(best, p.distance_to(q) - seg[2] * 0.5)
		return best
