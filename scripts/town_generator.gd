extends Node3D
## Genera el pueblo: suelo, calles con bordillo, edificios con tejado,
## postes y cables, árboles, farolas, el Bar Chiqui y la malla de navegación.
## Si existe res://data/town.json (creado con tools/osm_to_json.py desde
## OpenStreetMap) usa el pueblo real; si no, genera un pueblo de prueba.

signal navigation_ready

const Loadout = preload("res://scripts/loadout.gd")
const StreetProps = preload("res://scripts/street_props.gd")
const FACADE_SHADER = preload("res://shaders/facade.gdshader")
const COBBLE_SHADER = preload("res://shaders/cobble.gdshader")
const ASPHALT_SHADER = preload("res://shaders/asphalt.gdshader")
const PAVER_SHADER = preload("res://shaders/pavers.gdshader")
const ROOF_SHADER = preload("res://shaders/roof_tiles.gdshader")
const BarChiqui = preload("res://scripts/bar_chiqui.gd")

const Landmarks = preload("res://scripts/landmarks.gd")
const Zones = preload("res://scripts/zones.gd")
const Interiors = preload("res://scripts/interiors.gd")
const Tanatorio = preload("res://scripts/tanatorio.gd")
const Backdrop = preload("res://scripts/backdrop.gd")
const Bus = preload("res://scripts/bus.gd")
const Skatepark = preload("res://scripts/skatepark.gd")
const STUCCO_COLORS := [
	Color(0.88, 0.84, 0.74), Color(0.92, 0.90, 0.85), Color(0.86, 0.76, 0.56),
	Color(0.90, 0.80, 0.60), Color(0.82, 0.78, 0.70), Color(0.94, 0.92, 0.88),
	Color(0.88, 0.77, 0.50), Color(0.85, 0.72, 0.47),
]
const NO_FURNITURE := ["track", "path", "footway", "steps"]
const MAX_LAMPS := 64
const GROUND_TILE := 16.0

enum Kind { STUCCO, GRANITE, BRICK, PLAIN_STONE }

var buildings: Array = []   # {points, height, name, type, rect}
var streets: Array = []     # {points, width, name, type}
var plazas: Array = []      # {points, name}
var plazuelas: Array = []   # acera ensanchada delante de edificios públicos
var prefabs: Array = []
var pois: Array = []
var bounds := Rect2()
var is_test_town := false
var player_start := Vector3.ZERO
var player_start_yaw := 0.0
var spawn_points: Array = []
var lamps: Array = []
var nav_region: NavigationRegion3D
var bar = null               # Bar Chiqui (si está en el mapa)
var exterior_open := true    # sin bar, toda la calle está abierta
var playable: Array = []     # calles jugables {zone, name, points, width}
var areas: Array = []        # plazas jugables {zone, name, points}
var zone_doors_data: Array = []
var zone_doors: Array = []
var open_zones := {}
var spawn_zones: Array = []  # zona de cada punto de aparición
var landmark_nodes := {}     # nombre del prefab -> nodo
var portal_instituto = null
var tanatorio = null         # nivel aparte (tanatorio.gd)
var loadout_items: Array = []
var school_court_center := Vector3.ZERO   # pista del Tuto (altar de la vaca)
var skatepark = null         # nivel aparte (skatepark.gd), se llega por el portal de Segundo Guada
var portal_segundo = null
var tanatorio_data := {}
var backdrop_data := {}
var bus_route := PackedVector2Array()
var bus = null
const USE_BUS := false
var portal_poli = null
var portal_segundo_bus = null
var bus_stops: Array = []
var bus_gates_data: Array = []
var bus_gates: Array = []        # barreras construidas {arm, pos}
var terrain := PackedFloat32Array()   # relieve (MDT del IGN), alturas relativas al Bar Chiqui
var terrain_origin := Vector2.ZERO
var terrain_step := 5.0
var terrain_nx := 0
var terrain_nz := 0
var pads: Array = []             # explanadas: {poly, h} (prefabs fuera del recorte principal)
const FLAT_MARGIN := 30.0        # el recorte principal se queda llano (con su borde)
const FLAT_BLEND := 90.0         # y se va fundiendo con el relieve real
var islands: Array = []          # zonas con detalle fuera del recorte principal {zone, rect}

var noise_tex: NoiseTexture2D
var soft_noise: NoiseTexture2D   # ruido de poco contraste para materiales estándar
var facade_mat: ShaderMaterial
var roof_mat: ShaderMaterial
var dark_roof_mat: ShaderMaterial
var flat_roof_mat: StandardMaterial3D
var cobble_mat: ShaderMaterial
var asphalt_mat: ShaderMaterial
var paver_mat: ShaderMaterial
var curb_mat: StandardMaterial3D
var wood_mat: StandardMaterial3D
var bark_mat: StandardMaterial3D
var iron_mat: StandardMaterial3D
var wire_mat: StandardMaterial3D
var glass_mat: StandardMaterial3D
var rng := RandomNumberGenerator.new()
var _baking := false
var _rebake_pending := false
var _stone_spot := Vector2(INF, INF)


func build(json_path: String) -> void:
	rng.seed = 1234
	_make_materials()
	if FileAccess.file_exists(json_path):
		_load_json(json_path)
	if buildings.is_empty():
		is_test_town = true
		_generate_test_town()
	if bounds.size == Vector2.ZERO:
		_compute_bounds()

	# explanadas bajo los edificios hechos a mano que quedan fuera del recorte llano
	for pf in prefabs:
		if not bounds.grow(FLAT_MARGIN).has_point(pf["pos"]):
			var grown := Geometry2D.offset_polygon(pf["footprint"], 1.5)
			pads.append({"poly": grown[0] if not grown.is_empty() else pf["footprint"], "h": gy(pf["pos"])})

	nav_region = NavigationRegion3D.new()
	nav_region.name = "Navegacion"
	add_child(nav_region)
	nav_region.bake_finished.connect(_on_bake_finished)

	_find_stone_spot()
	_build_ground()
	if not backdrop_data.is_empty():
		Backdrop.build(self, backdrop_data)
	_build_plazas()
	_build_streets()
	_build_curbs()
	_build_buildings()
	_build_prefabs()
	_build_props()
	_build_poles_and_wires()
	_build_trees()
	if not is_test_town:
		load("res://scripts/vegetation.gd").build(self)   # encinas, fresnos, pinos y matorral
	_build_boundary()
	Zones.build(self)
	# el autobús 726 está aparcado de momento (viajes muy largos): a Segundo Guada se va
	# por un portal desde el polideportivo
	if USE_BUS and bus_route.size() > 1 and not playable.is_empty():
		bus = Bus.create(self)
	elif not playable.is_empty():
		_segundo_portals()
	if playable.is_empty():
		_compute_spawns()
	else:
		Zones.compute_spawns(self)
	if not is_test_town:
		StreetProps.build(self)   # coches aparcados y contenedores
	if not tanatorio_data.is_empty():
		# nivel aparte, lejos del pueblo (se llega por el portal del instituto)
		tanatorio = Tanatorio.create(self, tanatorio_data, Vector3(bounds.end.x + 2500.0, 0.0, bounds.get_center().y))
	skatepark = Skatepark.create(self, Vector3(bounds.end.x + 2500.0, 0.0, bounds.get_center().y + 1500.0))
	if not is_test_town:
		Loadout.build(self)   # armas de pared, caja mágica y perks
	_choose_player_start()
	_build_lamps()
	_bake_navigation()


## Portal del polideportivo (se enciende pagando) <-> Segundo Guada, donde estaba la
## parada del bus. Encenderlo abre la zona "segundo".
func _segundo_portals() -> void:
	var poli: Dictionary = {}
	for pf in prefabs:
		if pf["prefab"] == "polideportivo":
			poli = pf
	if poli.is_empty() or bus_route.size() < 2:
		return
	var Portal: GDScript = load("res://scripts/portal.gd")
	# lado del poli: en la calle jugable más cercana a su fachada
	var pc: Vector2 = poli["pos"]
	var best := Vector2.INF
	var best_dir := Vector2.RIGHT
	for s in playable:
		if s["zone"] != "poli":
			continue
		var pts: PackedVector2Array = s["points"]
		for i in pts.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(pc, pts[i], pts[i + 1])
			if q.distance_to(pc) < best.distance_to(pc):
				best = q
				best_dir = (pts[i + 1] - pts[i]).normalized()
	if best == Vector2.INF:
		return
	var a: Node3D = Portal.new()
	a.master = true
	a.cost = 1000
	a.zone_name = "segundo"
	a.label_text = "SEGUNDO GUADA"
	a.town = self
	a.name = "PortalPoli"
	add_child(a)
	var side := Vector2(-best_dir.y, best_dir.x)
	if side.dot(pc - best) < 0.0:
		side = -side
	var pa := best + side * 2.5          # pegado a la acera del lado del poli
	a.position = Vector3(pa.x, gy(pa), pa.y)
	a.rotation.y = atan2(-side.x, -side.y)   # +Z (salida) mira a la calle
	# lado de Segundo Guada: donde estaba la parada (a lo largo de la ruta del bus)
	var target_s: float = 0.0
	for st in bus_stops:
		if st["zone"] == "segundo":
			target_s = st["s"]
	var acc := 0.0
	var sp := bus_route[bus_route.size() - 1]
	var sdir := Vector2.RIGHT
	for i in bus_route.size() - 1:
		var seg := bus_route[i + 1] - bus_route[i]
		if acc + seg.length() >= target_s:
			sp = bus_route[i] + seg.normalized() * (target_s - acc)
			sdir = seg.normalized()
			break
		acc += seg.length()
	var sside := Vector2(-sdir.y, sdir.x)
	if not _spot_free(sp + sside * 4.0, 1.5):
		sside = -sside
	var pb := sp + sside * 4.0
	var b: Node3D = Portal.new()
	b.label_text = "POLIDEPORTIVO"
	b.town = self
	b.name = "PortalSegundoGuada"
	add_child(b)
	b.position = Vector3(pb.x, gy(pb) + 0.02, pb.y)
	b.rotation.y = atan2(-sside.x, -sside.y)
	a.other = b
	b.other = a
	portal_poli = a
	portal_segundo_bus = b


# ---------------------------------------------------------------- materiales

func _make_materials() -> void:
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.02
	fn.fractal_octaves = 5
	noise_tex = NoiseTexture2D.new()
	noise_tex.width = 512
	noise_tex.height = 512
	noise_tex.seamless = true
	noise_tex.generate_mipmaps = true
	noise_tex.noise = fn

	soft_noise = NoiseTexture2D.new()
	soft_noise.width = 512
	soft_noise.height = 512
	soft_noise.seamless = true
	soft_noise.generate_mipmaps = true
	soft_noise.noise = fn
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.78, 0.78, 0.78))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	soft_noise.color_ramp = ramp

	facade_mat = _shader_mat(FACADE_SHADER)
	roof_mat = _shader_mat(ROOF_SHADER)
	dark_roof_mat = _shader_mat(ROOF_SHADER)
	dark_roof_mat.set_shader_parameter("tint", Color(0.55, 0.38, 0.33))
	cobble_mat = _shader_mat(COBBLE_SHADER)
	asphalt_mat = _shader_mat(ASPHALT_SHADER)
	paver_mat = _shader_mat(PAVER_SHADER)

	flat_roof_mat = _std(Color(0.32, 0.31, 0.30), 0.95, soft_noise, 0.2)
	curb_mat = _std(Color(0.42, 0.41, 0.39), 0.9, soft_noise, 0.8)
	wood_mat = _std(Color(0.28, 0.20, 0.14), 0.9, soft_noise, 0.6)
	bark_mat = _std(Color(0.52, 0.49, 0.42), 0.95, soft_noise, 1.2)
	iron_mat = _std(Color(0.035, 0.035, 0.04), 0.45)
	iron_mat.metallic = 0.6
	wire_mat = StandardMaterial3D.new()
	wire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wire_mat.albedo_color = Color(0.02, 0.02, 0.02)
	glass_mat = StandardMaterial3D.new()
	glass_mat.albedo_color = Color(1.0, 0.85, 0.6)
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(1.0, 0.66, 0.32)
	glass_mat.emission_energy_multiplier = 4.0


func _shader_mat(sh: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise_tex", noise_tex)
	return m


func _std(c: Color, rough: float, tex: Texture2D = null, tri_scale: float = 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if tex:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * tri_scale
	return m


# ---------------------------------------------------------------- datos

func _load_json(path: String) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("town.json no válido, uso el pueblo de prueba")
		return
	for b in data.get("buildings", []):
		_add_building(_pts(b["points"]), float(b.get("height", 7.0)), str(b.get("name", "")), str(b.get("type", "yes")))
	for s in data.get("streets", []):
		_add_street(_pts(s["points"]), float(s.get("width", 6.0)), str(s.get("name", "")), str(s.get("type", "residential")))
	for p in data.get("playable", []):
		playable.append({"zone": str(p["zone"]), "name": str(p["name"]), "points": _pts(p["points"]), "width": float(p["width"])})
	for p in data.get("areas", []):
		var ar := {"zone": str(p["zone"]), "name": str(p["name"]), "points": _pts(p["points"])}
		if p.get("fence", false):
			ar["fence"] = true
			ar["gates"] = Array(_pts(p.get("gates", [])))
		areas.append(ar)
	for p in data.get("zone_doors", []):
		zone_doors_data.append({"zone": str(p["zone"]), "cost": int(p["cost"]), "label": str(p["label"]),
			"pos": Vector2(p["pos"][0], p["pos"][1]), "dir": Vector2(p["dir"][0], p["dir"][1]), "width": float(p["width"])})
	for p in data.get("plazuelas", []):
		plazuelas.append({"points": _pts(p["points"]), "name": str(p["name"]),
			"dir": Vector2(p["dir"][0], p["dir"][1]), "normal": Vector2(p["normal"][0], p["normal"][1])})
	if data.get("terrain") is Dictionary:
		var tr: Dictionary = data["terrain"]
		var f := FileAccess.open(path.get_base_dir().path_join(str(tr["file"])), FileAccess.READ)
		if f:
			terrain = f.get_buffer(f.get_length()).to_float32_array()
			terrain_origin = Vector2(tr["origin"][0], tr["origin"][1])
			terrain_step = float(tr["step"])
			terrain_nx = int(tr["nx"])
			terrain_nz = int(tr["nz"])
	if data.get("backdrop") is Dictionary:
		backdrop_data = data["backdrop"]
	bus_route = _pts(data.get("bus_route", []))
	bus_stops = data.get("bus_stops", [])
	for g in data.get("bus_gates", []):
		bus_gates_data.append({"pos": Vector2(g["pos"][0], g["pos"][1]), "dir": Vector2(g["dir"][0], g["dir"][1])})
	for il in data.get("islands", []):
		var a := Vector2(il["rect"][0][0], il["rect"][0][1])
		var b := Vector2(il["rect"][1][0], il["rect"][1][1])
		islands.append({"zone": str(il["zone"]), "rect": Rect2(a, b - a)})
	if data.get("tanatorio") is Dictionary:
		tanatorio_data = data["tanatorio"]
	for p in data.get("plazas", []):
		plazas.append({"points": _pts(p["points"]), "name": str(p.get("name", ""))})
	for p in data.get("prefabs", []):
		prefabs.append({"prefab": str(p["prefab"]), "pos": Vector2(p["pos"][0], p["pos"][1]),
			"yaw": float(p["yaw"]), "footprint": _pts(p["footprint"])})
	for p in data.get("pois", []):
		pois.append({"name": str(p.get("name", "")), "type": str(p.get("type", "")),
			"pos": Vector2(p["pos"][0], p["pos"][1])})
	if data.has("bounds"):
		var bb: Array = data["bounds"]
		bounds = Rect2(Vector2(bb[0], bb[1]), Vector2(bb[2] - bb[0], bb[3] - bb[1]))


func _pts(arr: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in arr:
		out.append(Vector2(p[0], p[1]))
	return out


func _add_building(pts: PackedVector2Array, height: float, bname: String, btype: String = "yes") -> void:
	var clean := PackedVector2Array()
	for p in pts:
		if clean.is_empty() or clean[clean.size() - 1].distance_to(p) > 0.05:
			clean.append(p)
	if clean.size() > 2 and clean[0].distance_to(clean[clean.size() - 1]) < 0.05:
		clean.remove_at(clean.size() - 1)
	if clean.size() < 3:
		return
	if absf(_area(clean)) < 6.0:
		return
	var r := Rect2(clean[0], Vector2.ZERO)
	for p in clean:
		r = r.expand(p)
	buildings.append({"points": clean, "height": height, "name": bname, "type": btype, "rect": r})


func _area(pts: PackedVector2Array) -> float:
	var area := 0.0
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		area += a.x * b.y - b.x * a.y
	return area * 0.5


func _add_street(pts: PackedVector2Array, width: float, sname: String, stype: String = "residential") -> void:
	var clean := PackedVector2Array()
	for p in pts:
		if clean.is_empty() or clean[clean.size() - 1].distance_to(p) > 0.1:
			clean.append(p)
	if clean.size() < 2:
		return
	# Densificar para trocear la malla (límite de luces por objeto)
	var dense := PackedVector2Array([clean[0]])
	for i in range(1, clean.size()):
		var a := clean[i - 1]
		var b := clean[i]
		var n := int(ceil(a.distance_to(b) / 18.0))
		for k in range(1, n + 1):
			dense.append(a.lerp(b, float(k) / n))
	streets.append({"points": dense, "width": width, "name": sname, "type": stype})


func _compute_bounds() -> void:
	var first := true
	for b in buildings:
		bounds = b["rect"] if first else bounds.merge(b["rect"])
		first = false
	bounds = bounds.grow(6.0)


func _find_stone_spot() -> void:
	# Cruce Calle Caño / Avenida Alejandro Rubio: casas de granito y ladrillo
	var best := INF
	for s1 in streets:
		if not s1["name"].contains("Caño"):
			continue
		for s2 in streets:
			if not s2["name"].contains("Alejandro Rubio"):
				continue
			for p in s1["points"]:
				for q in s2["points"]:
					var d: float = p.distance_to(q)
					if d < best:
						best = d
						_stone_spot = p


# ---------------------------------------------------------------- pueblo de prueba

func _generate_test_town() -> void:
	var lines := [-60.0, -20.0, 20.0, 60.0]
	for c in lines:
		_add_street(PackedVector2Array([Vector2(c, -82), Vector2(c, 82)]), 8.0, "", "residential")
		_add_street(PackedVector2Array([Vector2(-82, c), Vector2(82, c)]), 8.0, "", "residential")
	var ranges := [[-82.0, -64.0], [-56.0, -24.0], [-16.0, 16.0], [24.0, 56.0], [64.0, 82.0]]
	for ix in ranges.size():
		for iz in ranges.size():
			if ix == 2 and iz == 2:
				continue
			if ix == 2 and iz == 1:
				_add_building(_rect_pts(-9, -50, 18, 22), 13.0, "Iglesia", "church")
				_add_building(_rect_pts(-3.5, -31, 7, 7), 25.0, "Torre", "tower")
				continue
			_fill_block(ranges[ix][0], ranges[iz][0], ranges[ix][1], ranges[iz][1])
	pois.append({"name": "Fuente", "type": "fountain", "pos": Vector2(0, 0)})
	pois.append({"name": "Iglesia", "type": "place_of_worship", "pos": Vector2(0, -28)})
	bounds = Rect2(Vector2(-86, -86), Vector2(172, 172))


func _rect_pts(x: float, z: float, w: float, d: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x, z), Vector2(x + w, z), Vector2(x + w, z + d), Vector2(x, z + d)])


func _fill_block(x0: float, z0: float, x1: float, z1: float) -> void:
	var depth := minf(10.0, (minf(x1 - x0, z1 - z0)) * 0.5)
	for side in [0, 1]:
		var x := x0
		while x < x1 - 2.0:
			var w := minf(rng.randf_range(6.0, 10.5), x1 - x)
			var d := depth - rng.randf_range(0.0, 1.5)
			var h := _random_height()
			if side == 0:
				_add_building(_rect_pts(x, z0, w, d), h, "", "fill")
			else:
				_add_building(_rect_pts(x, z1 - d, w, d), h, "", "fill")
			x += w
	if z1 - z0 > depth * 2.0 + 4.0:
		for side in [0, 1]:
			var z := z0 + depth
			while z < z1 - depth - 2.0:
				var w := minf(rng.randf_range(6.0, 10.0), z1 - depth - z)
				var d := depth - rng.randf_range(0.0, 1.5)
				var h := _random_height()
				if side == 0:
					_add_building(_rect_pts(x0, z, d, w), h, "", "fill")
				else:
					_add_building(_rect_pts(x1 - d, z, d, w), h, "", "fill")
				z += w


func _random_height() -> float:
	var floors := 2 if rng.randf() < 0.55 else (3 if rng.randf() < 0.8 else 1)
	return floors * 3.0 + rng.randf_range(0.2, 0.6)


# ---------------------------------------------------------------- geometría

func _tri(st: SurfaceTool, v: Array, uvs: Array, n: Vector3, uv2: Vector2, col: Color) -> void:
	# Godot usa orden horario para las caras frontales
	var order := [0, 1, 2]
	if (v[1] - v[0]).cross(v[2] - v[0]).dot(n) > 0.0:
		order = [0, 2, 1]
	for i in order:
		st.set_normal(n)
		st.set_uv(uvs[i])
		st.set_uv2(uv2)
		st.set_color(col)
		st.add_vertex(v[i])


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uva: Vector2, uvb: Vector2,
		uvc: Vector2, uvd: Vector2, n: Vector3, uv2 := Vector2.ZERO, col := Color.WHITE) -> void:
	_tri(st, [a, b, c], [uva, uvb, uvc], n, uv2, col)
	_tri(st, [a, c, d], [uva, uvc, uvd], n, uv2, col)


func _box_into(st: SurfaceTool, xf: Transform3D, size: Vector3) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	st.append_from(bm, 0, xf)


func _cyl_into(st: SurfaceTool, xf: Transform3D, r_top: float, r_bot: float, h: float, seg: int = 8) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	st.append_from(cm, 0, xf)


func _mesh_node(parent: Node, mesh: Mesh, mat: Material, pos := Vector3.ZERO, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Suelo"
	nav_region.add_child(body)
	# zonas de las paradas nuevas: su propio suelo
	# (urbanización de chalets: césped y tierra entre casas, no adoquín)
	var lawn := StandardMaterial3D.new()
	lawn.albedo_color = Color(0.36, 0.4, 0.24)
	lawn.albedo_texture = soft_noise
	lawn.uv1_triplanar = true
	lawn.uv1_world_triplanar = true
	lawn.uv1_scale = Vector3(0.08, 0.08, 0.08)
	lawn.roughness = 1.0
	for il in islands:
		_ground_tiles(il["rect"].grow(10.0), body, lawn if il["zone"] == "segundo" else null)
	var area := bounds.grow(30.0)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(area.size.x, 1.0, area.size.y)
	cs.shape = box
	cs.position = Vector3(area.get_center().x, -0.5, area.get_center().y)
	body.add_child(cs)
	_ground_tiles(area)
	_school_yards()


## Patio del instituto (áreas valladas): asfalto y una pista pintada, no adoquín
func _school_yards() -> void:
	for ar in areas:
		if not ar.get("fence", false):
			continue
		var poly: PackedVector2Array = ar["points"]
		var tris := Geometry2D.triangulate_polygon(poly)
		if tris.is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in range(0, tris.size(), 3):
			var vs := []
			for k in 3:
				var p := poly[tris[t + k]]
				vs.append(Vector3(p.x, 0.012 + gy(p), p.y))
			_tri(st, [vs[0], vs[2], vs[1]], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3.UP, Vector2.ZERO, Color.WHITE)
		_mesh_node(self, st.commit(), asphalt_mat, Vector3.ZERO, false)
		# pista: a lo largo del lado más largo, centrada, si cabe entera
		var best := 0
		for i in poly.size():
			if poly[i].distance_to(poly[(i + 1) % poly.size()]) > poly[best].distance_to(poly[(best + 1) % poly.size()]):
				best = i
		var ax := (poly[(best + 1) % poly.size()] - poly[best]).normalized()
		var c := Vector2.ZERO
		for p in poly:
			c += p
		c /= poly.size()
		var sz := Vector2(28.0, 15.0)
		var fits := false
		while sz.x > 14.0 and not fits:
			fits = true
			for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var q: Vector2 = c + ax * corner.x * (sz.x * 0.5 + 1.0) + ax.orthogonal() * corner.y * (sz.y * 0.5 + 1.0)
				if not Geometry2D.is_point_in_polygon(q, poly):
					fits = false
			if not fits:
				sz *= 0.85
		if not fits:
			continue
		var cm := ShaderMaterial.new()
		cm.shader = preload("res://shaders/court.gdshader")
		cm.set_shader_parameter("court", sz)
		cm.set_shader_parameter("noise_tex", soft_noise)
		var pm := PlaneMesh.new()
		pm.size = sz
		var mi := _mesh_node(self, pm, cm, Vector3(c.x, 0.03 + gy(c), c.y), false)
		mi.rotation.y = -ax.angle()
		school_court_center = Vector3(c.x, gy(c), c.y)


## Suelo troceado: el renderizador de Compatibilidad limita las luces por objeto.
## Con `body`, el suelo sigue el relieve y lleva su propia colisión.
func _ground_tiles(area: Rect2, body: StaticBody3D = null, gmat: Material = null) -> void:
	if gmat == null:
		gmat = paver_mat
	var pm := PlaneMesh.new()
	pm.size = Vector2(GROUND_TILE, GROUND_TILE)
	var holder := Node3D.new()
	holder.name = "Acera"
	add_child(holder)
	var sub := 4
	var cell := GROUND_TILE / sub
	var x := area.position.x
	while x < area.end.x:
		var z := area.position.y
		while z < area.end.y:
			# las islas pegadas al recorte principal no repiten el suelo que ya hay
			if body != null and bounds.encloses(Rect2(x, z, GROUND_TILE, GROUND_TILE)):
				z += GROUND_TILE
				continue
			if body == null:
				var mi := _mesh_node(holder, pm, paver_mat, Vector3(x + GROUND_TILE * 0.5, 0.0, z + GROUND_TILE * 0.5), false)
				mi.name = "t"
			else:
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				for i in sub:
					for j in sub:
						var x0 := x + i * cell
						var z0 := z + j * cell
						var a := Vector3(x0, gy3(x0, z0), z0)
						var b := Vector3(x0 + cell, gy3(x0 + cell, z0), z0)
						var c := Vector3(x0 + cell, gy3(x0 + cell, z0 + cell), z0 + cell)
						var d := Vector3(x0, gy3(x0, z0 + cell), z0 + cell)
						var nrm := (d - a).cross(b - a).normalized()
						_quad(st, a, b, c, d, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z), Vector2(d.x, d.z), nrm)
				st.generate_normals()
				var mesh := st.commit()
				var mi := _mesh_node(holder, mesh, gmat, Vector3.ZERO, false)
				mi.name = "t"
				var cs := CollisionShape3D.new()
				cs.shape = mesh.create_trimesh_shape()
				body.add_child(cs)
			z += GROUND_TILE
		x += GROUND_TILE


func _build_plazas() -> void:
	for pl in plazas:
		var pts: PackedVector2Array = pl["points"]
		if pts.size() < 3:
			continue
		var tris := Geometry2D.triangulate_polygon(pts)
		if tris.is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in range(0, tris.size(), 3):
			var vs := []
			for k in 3:
				var p := pts[tris[t + k]]
				vs.append(Vector3(p.x, 0.01, p.y))
			_tri(st, vs, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3.UP, Vector2.ZERO, Color.WHITE)
		_mesh_node(self, st.commit(), cobble_mat, Vector3.ZERO, false)


func _street_edges(s: Dictionary) -> Array:
	var pts: PackedVector2Array = s["points"]
	var w: float = s["width"]
	var lefts: Array = []
	var rights: Array = []
	for i in pts.size():
		var dir: Vector2
		if i == 0:
			dir = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			dir = (pts[i] - pts[i - 1]).normalized()
		else:
			dir = ((pts[i] - pts[i - 1]).normalized() + (pts[i + 1] - pts[i]).normalized()).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		var miter := 1.0
		if i > 0 and i < pts.size() - 1:
			var sd := (pts[i] - pts[i - 1]).normalized()
			miter = clampf(1.0 / maxf(nrm.dot(Vector2(-sd.y, sd.x)), 0.3), 1.0, 2.5)
		lefts.append(pts[i] + nrm * w * 0.5 * miter)
		rights.append(pts[i] - nrm * w * 0.5 * miter)
	return [lefts, rights]


func _build_streets() -> void:
	var holder := Node3D.new()
	holder.name = "Calles"
	add_child(holder)
	var k := 0
	for s in streets:
		var pts: PackedVector2Array = s["points"]
		var y := 0.02 + 0.002 * float(k % 6)
		k += 1
		var edges := _street_edges(s)
		var lefts: Array = edges[0]
		var rights: Array = edges[1]
		var mat: Material = asphalt_mat
		if s["type"] in ["track", "path", "footway", "steps", "pedestrian"]:
			mat = cobble_mat
		for i in pts.size() - 1:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			# troceado cada ~4 m para seguir el relieve
			var nseg := maxi(int(pts[i].distance_to(pts[i + 1]) / 4.0), 1) if not terrain.is_empty() else 1
			for q in nseg:
				var t0 := float(q) / nseg
				var t1 := float(q + 1) / nseg
				var l0: Vector2 = lefts[i].lerp(lefts[i + 1], t0)
				var r0: Vector2 = rights[i].lerp(rights[i + 1], t0)
				var l1: Vector2 = lefts[i].lerp(lefts[i + 1], t1)
				var r1: Vector2 = rights[i].lerp(rights[i + 1], t1)
				var a := Vector3(l0.x, y + gy(l0), l0.y)
				var b := Vector3(r0.x, y + gy(r0), r0.y)
				var c := Vector3(r1.x, y + gy(r1), r1.y)
				var d := Vector3(l1.x, y + gy(l1), l1.y)
				_quad(st, a, b, c, d, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector3.UP)
			_mesh_node(holder, st.commit(), mat, Vector3.ZERO, false)


func _dist_to_street(p: Vector2, skip = null) -> float:
	# distancia al borde de la calzada más cercana (negativa = dentro)
	var best := INF
	for s in streets:
		if s == skip or s["type"] in NO_FURNITURE:
			continue
		var pts: PackedVector2Array = s["points"]
		for i in pts.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
			best = minf(best, p.distance_to(q) - s["width"] * 0.5)
	return best


func _build_curbs() -> void:
	var holder := Node3D.new()
	holder.name = "Bordillos"
	add_child(holder)
	for s in streets:
		if s["type"] in NO_FURNITURE or s["type"] == "pedestrian":
			continue
		var edges := _street_edges(s)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var count := 0
		for side in edges:
			for i in side.size() - 1:
				var a: Vector2 = side[i]
				var b: Vector2 = side[i + 1]
				var L := a.distance_to(b)
				var n := maxi(int(L / 1.0), 1)
				for j in n:
					var p0 := a.lerp(b, float(j) / n)
					var p1 := a.lerp(b, float(j + 1) / n)
					var mid := (p0 + p1) * 0.5
					if _dist_to_street(mid, s) < 0.4 or _in_any_building(mid, 0.0):
						continue
					var dir := (p1 - p0).normalized()
					var basis := Basis(Vector3.UP, atan2(-dir.y, dir.x))
					_box_into(st, Transform3D(basis, Vector3(mid.x, 0.06 + gy(mid), mid.y)), Vector3(p0.distance_to(p1) + 0.02, 0.12, 0.16))
					count += 1
		if count > 0:
			_mesh_node(holder, st.commit(), curb_mat, Vector3.ZERO, false)


func _in_any_building(p: Vector2, pad: float) -> bool:
	if is_inside_building(p, pad):
		return true
	for pf in prefabs:
		if Geometry2D.is_point_in_polygon(p, pf["footprint"]):
			return true
	return false


## Devuelve [tipo de fachada, estilo de ventanas]
func _kind_for(b: Dictionary, idx: int) -> Array:
	var t: String = b["type"]
	var n: String = b["name"].to_lower()
	if t in ["church", "cathedral", "tower"] or n.contains("iglesia") or n.contains("torre"):
		return [Kind.PLAIN_STONE, 0]
	if n.contains("juventud"):
		return [Kind.STUCCO, 3]
	if n.contains("hogar del mayor"):
		return [Kind.GRANITE, 2]
	var c: Vector2 = b["rect"].get_center()
	var r := fmod(float(idx) * 0.618034, 1.0)
	if island_at(c) == "segundo":
		return [Kind.BRICK, 1]   # Segundo Guada: chalets de ladrillo con persianas
	var r2 := fmod(float(idx) * 0.414214, 1.0)
	if c.distance_to(_stone_spot) < 40.0:
		return [Kind.GRANITE, 0] if r < 0.5 else ([Kind.BRICK, 0] if r < 0.72 else [Kind.STUCCO, 0])
	if b["name"] != "":
		return [Kind.STUCCO, 3 if r2 < 0.5 else 1]
	if _near_avenue(c):
		# Av. Alejandro Rubio: bloques de ladrillo modernos, casas de enlucido
		# amarillo y alguna de piedra
		if r < 0.32:
			return [Kind.BRICK, 1]
		if r < 0.78:
			return [Kind.STUCCO, 1 if r2 < 0.4 else 0]
		return [Kind.GRANITE, 0]
	if r < 0.22:
		return [Kind.GRANITE, 0]
	if r < 0.38:
		return [Kind.BRICK, 1 if r2 < 0.5 else 0]
	return [Kind.STUCCO, 1 if r2 < 0.25 else 0]


func _near_avenue(c: Vector2) -> bool:
	for s in streets:
		if not s["name"].contains("Alejandro Rubio"):
			continue
		var pts: PackedVector2Array = s["points"]
		for i in pts.size() - 1:
			if c.distance_to(Geometry2D.get_closest_point_to_segment(c, pts[i], pts[i + 1])) < 16.0:
				return true
	return false


func _build_buildings() -> void:
	var holder := Node3D.new()
	holder.name = "Edificios"
	nav_region.add_child(holder)
	var idx := 0
	for b in buildings:
		idx += 1
		var pts: PackedVector2Array = b["points"]
		var h: float = b["height"]
		var ks := _kind_for(b, idx)
		var kind: int = ks[0]
		var style: int = ks[1]
		var lname: String = b["name"].to_lower()
		if lname.contains("juventud"):
			h = 7.4
		elif lname.contains("hogar del mayor"):
			h = 4.6
		var col: Color = STUCCO_COLORS[(idx * 7919) % STUCCO_COLORS.size()]
		if style == 3:
			col = Color(0.90, 0.78, 0.46)
		col.a = float(kind * 64 + style * 16 + (idx * 7) % 16) / 255.0
		var windows := kind != Kind.PLAIN_STONE
		var named_roof := lname.contains("juventud") or lname.contains("hogar del mayor")
		# tejado de teja inclinado si la planta se parece a un rectángulo (casi todo el pueblo);
		# azotea con pretil solo en bloques altos o plantas muy irregulares
		var ob: Array = _obb_dir(pts)
		var quad: bool = (pts.size() == 4 and h < 14.0) or named_roof or (float(ob[1]) > 0.78 and h < 16.0)
		var wall_top := h if quad else h + 0.7  # pretil en azoteas

		# en cuesta: el edificio se apoya en lo más alto y por abajo asoma el zócalo
		var base := -INF
		var low := INF
		for q in pts:
			var gq := gy(q)
			base = maxf(base, gq)
			low = minf(low, gq)
		var walls := SurfaceTool.new()
		walls.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := pts.size()
		for i in n:
			var a2 := pts[i]
			var b2 := pts[(i + 1) % n]
			var edge := b2 - a2
			var length := edge.length()
			if length < 0.01:
				continue
			var n2 := Vector2(edge.y, -edge.x).normalized()
			var mid := (a2 + b2) * 0.5
			if Geometry2D.is_point_in_polygon(mid + n2 * 0.05, pts):
				n2 = -n2
			var nrm := Vector3(n2.x, 0, n2.y)
			var y0 := -0.2 - (base - low)
			var uv2 := Vector2(length if windows else 0.0, wall_top)
			_quad(walls, Vector3(a2.x, y0, a2.y), Vector3(b2.x, y0, b2.y), Vector3(b2.x, wall_top, b2.y), Vector3(a2.x, wall_top, a2.y),
				Vector2(0, y0), Vector2(length, y0), Vector2(length, wall_top), Vector2(0, wall_top), nrm, uv2, col)
		var mesh := walls.commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, facade_mat)

		var body := StaticBody3D.new()
		body.name = b["name"] if b["name"] != "" else "Casa%d" % idx
		holder.add_child(body)
		body.position.y = base
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		body.add_child(cs)
		# edificios con piel de Blender (en coordenadas del mundo)
		if lname.contains("juventud") and Props.instance("skin_casa_juventud", body) != null:
			_juventud_sign(body, pts)
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		body.add_child(mi)

		if quad:
			_hip_roof(body, pts, h, b["type"] == "tower", dark_roof_mat if lname.contains("juventud") else null, ob[0])
			if named_roof:
				_public_sign(body, b)
		else:
			var roof := SurfaceTool.new()
			roof.begin(Mesh.PRIMITIVE_TRIANGLES)
			var tris := Geometry2D.triangulate_polygon(pts)
			for t in range(0, tris.size(), 3):
				var p0 := pts[tris[t]]
				var p1 := pts[tris[t + 1]]
				var p2 := pts[tris[t + 2]]
				_tri(roof, [Vector3(p0.x, h, p0.y), Vector3(p1.x, h, p1.y), Vector3(p2.x, h, p2.y)],
					[p0, p1, p2], Vector3.UP, Vector2.ZERO, Color.WHITE)
			if tris.size() >= 3:
				_mesh_node(body, roof.commit(), flat_roof_mat)


## Dirección del rectángulo orientado de menor área que envuelve la planta y cuánto
## lo llena (1 = la planta es un rectángulo).
func _obb_dir(pts: PackedVector2Array) -> Array:
	var best_u := Vector2.RIGHT
	var best_a := INF
	for i in pts.size():
		var e := pts[(i + 1) % pts.size()] - pts[i]
		if e.length() < 0.5:
			continue
		var u := e.normalized()
		var v := Vector2(-u.y, u.x)
		var umin := INF
		var umax := -INF
		var vmin := INF
		var vmax := -INF
		for p in pts:
			umin = minf(umin, p.dot(u))
			umax = maxf(umax, p.dot(u))
			vmin = minf(vmin, p.dot(v))
			vmax = maxf(vmax, p.dot(v))
		var ar := (umax - umin) * (vmax - vmin)
		if ar < best_a:
			best_a = ar
			best_u = u
	return [best_u, absf(_area(pts)) / maxf(best_a, 0.01)]


func _hip_roof(parent: Node3D, pts: PackedVector2Array, h: float, steep: bool, mat: Material = null, dir := Vector2.ZERO) -> void:
	# Ajusta un rectángulo orientado al edificio y le pone un tejado a cuatro aguas
	var u := (pts[1] - pts[0]).normalized() if dir == Vector2.ZERO else dir
	var v := Vector2(-u.y, u.x)
	var umin := INF
	var umax := -INF
	var vmin := INF
	var vmax := -INF
	for p in pts:
		umin = minf(umin, p.dot(u))
		umax = maxf(umax, p.dot(u))
		vmin = minf(vmin, p.dot(v))
		vmax = maxf(vmax, p.dot(v))
	var L := umax - umin
	var W := vmax - vmin
	var c := u * (umin + umax) * 0.5 + v * (vmin + vmax) * 0.5
	if W > L:
		var tmp := u
		u = v
		v = -tmp
		var t2 := L
		L = W
		W = t2
	var o := 0.4
	var rise := W * 0.5 * (1.4 if steep else 0.42)
	var r := maxf(0.0, L * 0.5 - W * 0.5)
	var he := h - 0.05
	var hu := L * 0.5 + o
	var hv := W * 0.5 + o
	var A := _v3(c - u * hu - v * hv, he)
	var B := _v3(c + u * hu - v * hv, he)
	var C := _v3(c + u * hu + v * hv, he)
	var D := _v3(c - u * hu + v * hv, he)
	var R1 := _v3(c - u * r, h + rise)
	var R2 := _v3(c + u * r, h + rise)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_roof_face(st, [A, B, R2, R1])
	_roof_face(st, [C, D, R1, R2])
	_roof_face(st, [D, A, R1])
	_roof_face(st, [B, C, R2])
	_mesh_node(parent, st.commit(), mat if mat else roof_mat)
	# Chimenea
	if rng.randf() < 0.35 and not steep and mat == null:
		var cp := c + u * rng.randf_range(-r, r) * 0.8 + v * W * 0.18
		var ch := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.6, rise + 1.2, 0.6)
		ch.mesh = bm
		ch.material_override = curb_mat
		ch.position = Vector3(cp.x, h + (rise + 1.2) * 0.5, cp.y)
		parent.add_child(ch)


## Cartel en la fachada que da a la calle (Casa de la Juventud, Hogar del Mayor)
## Letrero sobre el panel rojo del cuerpo de entrada de la Casa de la Juventud de Blender
## (misma regla que tools/blender_buildings.py: el lado más cercano a su plazuela).
func _juventud_sign(body: Node3D, pts: PackedVector2Array) -> void:
	var pc := Vector2.ZERO
	for pz in plazuelas:
		if str(pz["name"]).to_lower().contains("juventud"):
			for q in pz["points"]:
				pc += Vector2(q[0], q[1]) / float(pz["points"].size())
	var best := 0
	var best_d := INF
	for i in pts.size():
		var m := (pts[i] + pts[(i + 1) % pts.size()]) * 0.5
		if m.distance_to(pc) < best_d:
			best_d = m.distance_to(pc)
			best = i
	var a := pts[best]
	var c := pts[(best + 1) % pts.size()]
	var e := (c - a).normalized()
	var n := Vector2(e.y, -e.x)
	if Geometry2D.is_point_in_polygon((a + c) * 0.5 + n * 0.1, pts):
		n = -n
	var mid := (a + c) * 0.5 + n * 1.28
	var lb := Label3D.new()
	lb.text = "CASA DE LA\nJUVENTUD"
	lb.font_size = 56
	lb.pixel_size = 0.0045
	lb.modulate = Color(0.97, 0.95, 0.9)
	lb.outline_size = 0
	lb.position = Vector3(mid.x, 2.8, mid.y)
	lb.rotation.y = atan2(n.x, n.y)
	body.add_child(lb)


func _public_sign(body: Node3D, b: Dictionary) -> void:
	var pts: PackedVector2Array = b["points"]
	var lname: String = b["name"].to_lower()
	var best_i := 0
	var best_d := INF
	for i in pts.size():
		var mid := (pts[i] + pts[(i + 1) % pts.size()]) * 0.5
		var d := _dist_to_street(mid, null)
		var L := pts[i].distance_to(pts[(i + 1) % pts.size()])
		if L > 4.0 and d < best_d:
			best_d = d
			best_i = i
	var a := pts[best_i]
	var c := pts[(best_i + 1) % pts.size()]
	var e := c - a
	var n := Vector2(e.y, -e.x).normalized()
	if Geometry2D.is_point_in_polygon((a + c) * 0.5 + n * 0.1, pts):
		n = -n
	var mid := (a + c) * 0.5 + n * 0.08
	var yaw := atan2(n.x, n.y)
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var text := ""
	var y := 3.3
	var board_mat: StandardMaterial3D
	var text_col := Color.WHITE
	if lname.contains("juventud"):
		bm.size = Vector3(2.6, 0.9, 0.05)
		board_mat = _std(Color(0.92, 0.92, 0.9), 0.6)
		text = "ESCUELA MUNICIPAL DE\nMÚSICA Y DANZA\n— CASA DE LA JUVENTUD —"
		text_col = Color(0.65, 0.08, 0.06)
	else:
		bm.size = Vector3(3.6, 0.55, 0.08)
		board_mat = _std(Color(0.30, 0.17, 0.09), 0.7)
		text = "HOGAR DEL MAYOR"
		text_col = Color(0.85, 0.72, 0.5)
		y = 2.75
	board.mesh = bm
	board.material_override = board_mat
	board.position = Vector3(mid.x, y, mid.y)
	board.rotation.y = yaw
	body.add_child(board)
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = 0.005
	l.modulate = text_col
	l.outline_size = 0
	l.position = Vector3(0, 0, 0.05)
	board.add_child(l)


func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


func _roof_face(st: SurfaceTool, v: Array) -> void:
	var e0: Vector3 = v[0]
	var e1: Vector3 = v[1]
	var eave := (e1 - e0).normalized()
	var n := (e1 - e0).cross(v[2] - e0).normalized()
	if n.y < 0:
		n = -n
	var uvs: Array = []
	for p in v:
		var d: Vector3 = p - e0
		var along := d.dot(eave)
		var up := (d - eave * along).length()
		uvs.append(Vector2(along, up))
	_tri(st, [v[0], v[1], v[2]], [uvs[0], uvs[1], uvs[2]], n, Vector2.ZERO, Color.WHITE)
	if v.size() == 4:
		_tri(st, [v[0], v[2], v[3]], [uvs[0], uvs[2], uvs[3]], n, Vector2.ZERO, Color.WHITE)


func _build_prefabs() -> void:
	for pf in prefabs:
		if pf["prefab"] == "bar_chiqui":
			bar = BarChiqui.new()
			bar.name = "BarChiqui"
			nav_region.add_child(bar)
			bar.position = Vector3(pf["pos"].x, gy(pf["pos"]), pf["pos"].y)
			bar.rotation.y = pf["yaw"]
			bar.build(self)
			exterior_open = false
		else:
			var lm := Node3D.new()
			lm.name = pf["prefab"]
			nav_region.add_child(lm)
			lm.position = Vector3(pf["pos"].x, gy(pf["pos"]), pf["pos"].y)
			lm.rotation.y = pf["yaw"]
			landmark_nodes[pf["prefab"]] = lm
			match str(pf["prefab"]):
				"bazar":
					Interiors.bazar(lm, self)
				"lantica":
					Interiors.lantica(lm, self)
				"polideportivo":
					Interiors.polideportivo(lm, self)
				"ayuntamiento":
					Interiors.ayuntamiento(lm, self)
				"instituto":
					Interiors.instituto(lm, self)
				"colegio":
					Interiors.colegio(lm, self)
				"artes22":
					Interiors.artes22(lm, self)
				"casa_wawa":
					Interiors.casa_wawa(lm, self)
				"iglesia":
					Interiors.iglesia(lm, self)
				_:
					Landmarks.build(pf["prefab"], lm, self)


func _build_props() -> void:
	for p in pois:
		if p["type"] == "fountain":
			_build_fountain(p["pos"])
	for pz in plazuelas:
		Landmarks.plazuela(pz, self)
	for a in areas:
		if a["name"] == "Plaza Consistorial":
			Interiors.plaza_decor(a, self)


func _build_fountain(pos: Vector2) -> void:
	var body := StaticBody3D.new()
	body.name = "Fuente"
	body.position = Vector3(pos.x, 0, pos.y)
	nav_region.add_child(body)
	var stone := _std(Color(0.55, 0.52, 0.47), 0.9, noise_tex, 1.0)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.03, 0.05, 0.05)
	water.roughness = 0.02
	var parts := [[2.6, 2.7, 0.7, 0.35], [0.25, 0.4, 2.2, 1.1], [0.9, 0.3, 0.35, 2.2]]
	for prt in parts:
		var cm := CylinderMesh.new()
		cm.top_radius = prt[0]
		cm.bottom_radius = prt[1]
		cm.height = prt[2]
		cm.radial_segments = 32
		_mesh_node(body, cm, stone, Vector3(0, prt[3], 0))
	var sm := CylinderMesh.new()
	sm.top_radius = 2.35
	sm.bottom_radius = 2.35
	sm.height = 0.02
	_mesh_node(body, sm, water, Vector3(0, 0.66, 0))
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 2.7
	shape.height = 1.5
	cs.shape = shape
	cs.position.y = 0.75
	body.add_child(cs)


# ---------------------------------------------------------------- mobiliario urbano

func _sidewalk_points(spacing: float, offset_extra: float, side_mode: String, start_off: float) -> Array:
	# Devuelve [{pos, dir, street}] a lo largo de las aceras
	var out: Array = []
	for s in streets:
		if s["type"] in NO_FURNITURE:
			continue
		var pts: PackedVector2Array = s["points"]
		var w: float = s["width"]
		var acc := start_off
		var side := 1.0
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var seg := a.distance_to(b)
			if seg < 0.01:
				continue
			var dir := (b - a) / seg
			var nrm := Vector2(-dir.y, dir.x)
			var t := spacing - acc
			while t < seg:
				var sd := side if side_mode == "alt" else 1.0
				var p := a + dir * t + nrm * (w * 0.5 + offset_extra) * sd
				out.append({"pos": p, "dir": dir, "street": s, "side": sd})
				if side_mode == "alt":
					side = -side
				t += spacing
			acc = fmod(acc + seg, spacing)
	return out


func _in_plazuela(p: Vector2) -> bool:
	for pz in plazuelas:
		if Geometry2D.is_point_in_polygon(p, pz["points"]):
			return true
	return false


## Altura del terreno real (MDT) en un punto, sin allanar
func terrain_h(p: Vector2) -> float:
	if terrain.is_empty():
		return 0.0
	var fx := clampf((p.x - terrain_origin.x) / terrain_step, 0.0, terrain_nx - 1.001)
	var fz := clampf((p.y - terrain_origin.y) / terrain_step, 0.0, terrain_nz - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var k := j * terrain_nx + i
	var a := lerpf(terrain[k], terrain[k + 1], tx)
	var b := lerpf(terrain[k + terrain_nx], terrain[k + terrain_nx + 1], tx)
	return lerpf(a, b, tz)


## Altura del suelo del juego: el recorte principal es llano (como estaba) y
## fuera se va al relieve real; las explanadas de los edificios hechos a mano, planas.
func gy(p: Vector2) -> float:
	if terrain.is_empty():
		return 0.0
	var r := bounds.grow(FLAT_MARGIN)
	var dx := maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0)
	var dz := maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)
	var d := Vector2(dx, dz).length()
	if d <= 0.0:
		return 0.0
	var h := terrain_h(p) * smoothstep(0.0, FLAT_BLEND, d)
	for pd in pads:
		var poly: PackedVector2Array = pd["poly"]
		if Geometry2D.is_point_in_polygon(p, poly):
			return pd["h"]
		var best := INF
		for i in poly.size():
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()])))
		if best < 6.0:
			h = lerpf(pd["h"], h, smoothstep(0.0, 6.0, best))
	return h


func gy3(x: float, z: float) -> float:
	return gy(Vector2(x, z))


## Zona de parada (isla) en la que cae el punto, o "" si no está en ninguna
func island_at(p: Vector2) -> String:
	for il in islands:
		if il["rect"].has_point(p):
			return il["zone"]
	return ""


## ¿Está el punto dentro de alguna zona con detalle (recorte principal o paradas nuevas)?
func in_detail(p: Vector2, grow := 0.0) -> bool:
	if bounds.grow(grow).has_point(p):
		return true
	for il in islands:
		if il["rect"].grow(grow).has_point(p):
			return true
	return false


func _spot_free(p: Vector2, pad: float, s = null) -> bool:
	if not in_detail(p, -2.0):
		return false
	if _in_plazuela(p):
		return false
	if _in_any_building(p, pad):
		return false
	if _dist_to_street(p, null) < 0.3:
		return false
	for pf in prefabs:
		var fp: PackedVector2Array = pf["footprint"]
		var r := Rect2(fp[0], Vector2.ZERO)
		for q in fp:
			r = r.expand(q)
		if r.grow(1.5).has_point(p):
			return false
	return true


func _build_poles_and_wires() -> void:
	var holder := Node3D.new()
	holder.name = "Postes"
	nav_region.add_child(holder)
	var pole_st := SurfaceTool.new()
	pole_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cyl_into(pole_st, Transform3D(Basis(), Vector3(0, 4.0, 0)), 0.11, 0.15, 8.0, 8)
	_box_into(pole_st, Transform3D(Basis(), Vector3(0, 7.3, 0)), Vector3(1.5, 0.1, 0.1))
	for x in [-0.6, 0.0, 0.6]:
		_cyl_into(pole_st, Transform3D(Basis(), Vector3(x, 7.43, 0)), 0.03, 0.04, 0.16, 6)
	var pole_mesh := pole_st.commit()
	var shape := CylinderShape3D.new()
	shape.radius = 0.16
	shape.height = 8.0

	var poles_by_street := {}
	for c in _sidewalk_points(30.0, 0.7, "one", 12.0):
		var p: Vector2 = c["pos"]
		if not _spot_free(p, 0.6):
			continue
		var body := StaticBody3D.new()
		body.position = Vector3(p.x, gy(p), p.y)
		body.rotation.y = atan2(-c["dir"].y, c["dir"].x) + PI * 0.5
		holder.add_child(body)
		_mesh_node(body, pole_mesh, wood_mat)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position.y = 4.0
		body.add_child(cs)
		var key: int = streets.find(c["street"])
		if not poles_by_street.has(key):
			poles_by_street[key] = []
		poles_by_street[key].append(body)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for key in poles_by_street:
		var list: Array = poles_by_street[key]
		for i in list.size():
			var p0: StaticBody3D = list[i]
			if i + 1 < list.size():
				var p1: StaticBody3D = list[i + 1]
				if p0.position.distance_to(p1.position) < 45.0:
					for x in [-0.6, 0.0, 0.6]:
						var a := p0.position + p0.basis * Vector3(x, 7.45, 0)
						var b := p1.position + p1.basis * Vector3(x, 7.45, 0)
						_wire(st, a, b, 0.7)
			# acometida a una casa cercana
			if rng.randf() < 0.6:
				var target = _nearest_wall(Vector2(p0.position.x, p0.position.z), 14.0)
				if target != null:
					var a2 := p0.position + Vector3(0, 7.0, 0)
					var b2 := Vector3(target["pos"].x, minf(target["height"] - 0.4, 5.5) + gy(target["pos"]), target["pos"].y)
					_wire(st, a2, b2, 0.5)
	var wires := _mesh_node(self, st.commit(), wire_mat, Vector3.ZERO, false)
	wires.name = "Cables"


func _wire(st: SurfaceTool, a: Vector3, b: Vector3, sag: float) -> void:
	var segs := 8
	var prev := a
	for i in range(1, segs + 1):
		var t := float(i) / segs
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var d := p - prev
		var L := d.length()
		if L > 0.001:
			var y := d / L
			var x := y.cross(Vector3.UP)
			if x.length() < 0.01:
				x = Vector3.RIGHT
			x = x.normalized()
			var z := x.cross(y).normalized()
			_box_into(st, Transform3D(Basis(x, y, z), (prev + p) * 0.5), Vector3(0.022, L, 0.022))
		prev = p


func _nearest_wall(p: Vector2, max_d: float):
	var best = null
	var best_d := max_d
	for b in buildings:
		var r: Rect2 = b["rect"]
		if not r.grow(max_d).has_point(p):
			continue
		var pts: PackedVector2Array = b["points"]
		for i in pts.size():
			var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[(i + 1) % pts.size()])
			var d := p.distance_to(q)
			if d < best_d:
				best_d = d
				var e: Vector2 = pts[(i + 1) % pts.size()] - pts[i]
				var n := Vector2(e.y, -e.x).normalized()
				if Geometry2D.is_point_in_polygon(q + n * 0.1, pts):
					n = -n
				best = {"pos": q, "normal": n, "height": b["height"], "dist": d}
	return best


func _build_trees() -> void:
	# Plátanos de sombra podados (desmochados), como en la Avenida Alejandro Rubio
	var holder := Node3D.new()
	holder.name = "Arboles"
	nav_region.add_child(holder)
	var grate := BoxMesh.new()
	grate.size = Vector3(1.2, 0.03, 1.2)
	var trunk_shape := CylinderShape3D.new()
	trunk_shape.radius = 0.25
	trunk_shape.height = 3.0
	var count := 0
	for c in _sidewalk_points(10.5, 1.0, "both", 5.0):
		var s: Dictionary = c["street"]
		if not s["name"].contains("Alejandro Rubio"):
			continue
		var p: Vector2 = c["pos"]
		if not _spot_free(p, 1.2):
			continue
		if _dist_to_street(p, s) < 2.0:
			continue
		if rng.randf() < 0.25:
			continue
		var body := StaticBody3D.new()
		body.position = Vector3(p.x, gy(p), p.y)
		body.rotation.y = rng.randf() * TAU
		holder.add_child(body)
		_mesh_node(body, _tree_mesh(), bark_mat)
		_mesh_node(body, grate, iron_mat, Vector3(0, 0.015, 0), false)
		var cs := CollisionShape3D.new()
		cs.shape = trunk_shape
		cs.position.y = 1.5
		body.add_child(cs)
		count += 1


func _tree_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk_h := rng.randf_range(2.8, 3.6)
	var lean := Basis(Vector3.RIGHT, rng.randf_range(-0.06, 0.06))
	_cyl_into(st, Transform3D(lean, lean * Vector3(0, trunk_h * 0.5, 0)), 0.17, 0.24, trunk_h, 10)
	var top := lean * Vector3(0, trunk_h, 0)
	var limbs := rng.randi_range(3, 5)
	for i in limbs:
		var ang := TAU * i / limbs + rng.randf_range(-0.4, 0.4)
		var tilt := rng.randf_range(0.35, 0.75)
		var length := rng.randf_range(1.2, 2.2)
		var bs := Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, tilt)
		var center := top + bs * Vector3(0, length * 0.5, 0)
		_cyl_into(st, Transform3D(bs, center), 0.08, 0.13, length, 7)
		var tip := top + bs * Vector3(0, length, 0)
		var knob := SphereMesh.new()
		knob.radius = 0.15
		knob.height = 0.32
		knob.radial_segments = 8
		knob.rings = 4
		st.append_from(knob, 0, Transform3D(Basis(), tip))
		for k in rng.randi_range(3, 6):
			var tb := bs * Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.1, 0.6))
			var tl := rng.randf_range(0.5, 1.3)
			_cyl_into(st, Transform3D(tb, tip + tb * Vector3(0, tl * 0.5, 0)), 0.012, 0.03, tl, 4)
	return st.commit()


func _build_boundary() -> void:
	var rects: Array = [bounds]
	for il in islands:
		rects.append(il["rect"])
	for k in rects.size():
		_boundary_walls(rects[k], rects)


## Muros invisibles en los lados del recuadro, salvo donde se pega otro
## recuadro con detalle (las islas de la iglesia y del oeste de la avenida).
func _boundary_walls(r: Rect2, all_rects: Array) -> void:
	var body := StaticBody3D.new()
	body.name = "LimiteMapa"
	nav_region.add_child(body)
	var y := gy(r.get_center())   # muros altos: valen aunque haya cuesta
	# lado: [fijo (x o z), eje variable (0 = x, 1 = z), desde, hasta, normal hacia fuera]
	var sides := [
		[r.position.y, 0, r.position.x, r.end.x, Vector2(0, -1)],
		[r.end.y, 0, r.position.x, r.end.x, Vector2(0, 1)],
		[r.position.x, 1, r.position.y, r.end.y, Vector2(-1, 0)],
		[r.end.x, 1, r.position.y, r.end.y, Vector2(1, 0)],
	]
	for sd in sides:
		var pieces: Array = [[float(sd[2]) - 1.0, float(sd[3]) + 1.0]]
		for o in all_rects:
			if o == r:
				continue
			var orr: Rect2 = o
			# ¿el otro recuadro está justo al otro lado de este lado?
			var fixed: float = sd[0]
			var nrm: Vector2 = sd[4]
			var probe := fixed + (nrm.x if sd[1] == 1 else nrm.y) * 1.5
			var lo: float
			var hi: float
			if sd[1] == 0:
				if probe < orr.position.y or probe > orr.end.y:
					continue
				lo = orr.position.x
				hi = orr.end.x
			else:
				if probe < orr.position.x or probe > orr.end.x:
					continue
				lo = orr.position.y
				hi = orr.end.y
			var out: Array = []
			for pc in pieces:
				if hi <= pc[0] or lo >= pc[1]:
					out.append(pc)
					continue
				if lo > pc[0]:
					out.append([pc[0], lo])
				if hi < pc[1]:
					out.append([hi, pc[1]])
			pieces = out
		for pc in pieces:
			var L: float = pc[1] - pc[0]
			if L < 0.5:
				continue
			var mid: float = (pc[0] + pc[1]) * 0.5
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			cs.shape = box
			if sd[1] == 0:
				box.size = Vector3(L, 120, 1)
				cs.position = Vector3(mid, y, sd[0])
			else:
				box.size = Vector3(1, 120, L)
				cs.position = Vector3(sd[0], y, mid)
			body.add_child(cs)


# ---------------------------------------------------------------- jugabilidad

func is_inside_building(p: Vector2, pad: float = 0.0) -> bool:
	for b in buildings:
		var r: Rect2 = b["rect"]
		if not r.grow(pad).has_point(p):
			continue
		if Geometry2D.is_point_in_polygon(p, b["points"]):
			return true
		if pad > 0.0:
			for o in [Vector2(pad, 0), Vector2(-pad, 0), Vector2(0, pad), Vector2(0, -pad)]:
				if Geometry2D.is_point_in_polygon(p + o, b["points"]):
					return true
	return false


func _compute_spawns() -> void:
	var inner := bounds.grow(-3.0)
	for s in streets:
		var pts: PackedVector2Array = s["points"]
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var steps := maxi(int(a.distance_to(b) / 7.0), 1)
			for j in steps + 1:
				var p := a.lerp(b, float(j) / steps)
				if inner.has_point(p) and not _in_any_building(p, 0.9):
					spawn_points.append(Vector3(p.x, 0.05 + gy(p), p.y))
					spawn_zones.append("")
	for p in pois:
		if p["type"] == "fountain":
			for i in range(spawn_points.size() - 1, -1, -1):
				if Vector2(spawn_points[i].x, spawn_points[i].z).distance_to(p["pos"]) < 4.0:
					spawn_points.remove_at(i)
					spawn_zones.remove_at(i)


func _choose_player_start() -> void:
	if bar:
		player_start = bar.player_start
		player_start_yaw = bar.player_start_yaw
		return
	var target := bounds.get_center()
	for p in pois:
		if p["type"] == "fountain":
			target = p["pos"] + Vector2(0, 7)
	if is_test_town:
		player_start = Vector3(target.x, 0.05, target.y)
		player_start_yaw = 0.0
		return
	var look_at_pos = null
	for p in pois:
		if p["type"] == "start":
			target = p["pos"]
		elif p["type"] == "place_of_worship" and look_at_pos == null:
			look_at_pos = p["pos"]
	var tries := 0
	while tries < 40 and (is_inside_building(target, 0.8) or _near_fountain(target)):
		target += Vector2(1.5, 0).rotated(tries * 2.4) * (1.0 + tries * 0.25)
		tries += 1
	player_start = Vector3(target.x, 0.05, target.y)
	if look_at_pos != null:
		var to: Vector2 = look_at_pos - target
		player_start_yaw = atan2(-to.x, -to.y)


func _near_fountain(p: Vector2) -> bool:
	for f in pois:
		if f["type"] == "fountain" and f["pos"].distance_to(p) < 4.0:
			return true
	return false


func _build_lamps() -> void:
	# Farolas fernandinas: en la pared si hay fachada cerca, si no sobre poste
	var holder := Node3D.new()
	holder.name = "Farolas"
	add_child(holder)
	var lantern: Mesh = _lantern_mesh()
	var bracket := _bracket_mesh()
	var post_st := SurfaceTool.new()
	post_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cyl_into(post_st, Transform3D(Basis(), Vector3(0, 0.25, 0)), 0.12, 0.16, 0.5, 10)
	_cyl_into(post_st, Transform3D(Basis(), Vector3(0, 1.9, 0)), 0.045, 0.075, 3.0, 8)
	_cyl_into(post_st, Transform3D(Basis(), Vector3(0, 3.45, 0)), 0.09, 0.05, 0.15, 8)
	var post_mesh: Mesh = post_st.commit()
	# modelos de Blender (tools/blender_props.py) si están
	var bl_lantern := Props.mesh("farol_fernandino")
	if bl_lantern and bl_lantern.get_surface_count() >= 2:
		lantern = bl_lantern
	var bl_post := Props.mesh("farola_poste")
	if bl_post:
		post_mesh = bl_post
	var bl_bracket := Props.mesh("farola_brazo")

	var candidates: Array = []
	for c in _sidewalk_points(20.0, 0.6, "alt", 6.0):
		candidates.append(c["pos"])
	if is_test_town:
		for c in [Vector2(-13, -13), Vector2(13, -13), Vector2(-13, 13), Vector2(13, 13)]:
			candidates.push_front(c)
	var placed: Array = []
	for p in candidates:
		if lamps.size() >= MAX_LAMPS:
			break
		if not in_detail(p, -2.0) or _in_any_building(p, 0.3):
			continue
		var too_close := false
		for q in placed:
			if q.distance_to(p) < 12.0:
				too_close = true
				break
		if too_close:
			continue
		placed.append(p)
		var lamp := Node3D.new()
		holder.add_child(lamp)
		var head_y := 3.7
		var wall = _nearest_wall(p, 3.2)
		if wall != null and wall["height"] > 4.5:
			var wp: Vector2 = wall["pos"] + wall["normal"] * 0.55
			lamp.position = Vector3(wp.x, 0, wp.y)
			lamp.rotation.y = atan2(wall["normal"].x, wall["normal"].y)
			head_y = 3.9
			if bl_bracket:
				var br := _mesh_node(lamp, bl_bracket, iron_mat, Vector3(0, head_y + 0.6, 0))
				br.rotation.y = PI
			else:
				_mesh_node(lamp, bracket, iron_mat, Vector3(0, head_y + 0.35, 0))
		else:
			lamp.position = Vector3(p.x, gy(p), p.y)
			_mesh_node(lamp, post_mesh, iron_mat)
		var r := rng.randf()
		var mode := "ok"
		if r < 0.1:
			mode = "broken"
		elif r < 0.24:
			mode = "flicker"
		elif r < 0.3:
			mode = "dying"
		var head := _mesh_node(lamp, lantern, iron_mat, Vector3(0, head_y, 0))
		head.set_surface_override_material(0, glass_mat if mode != "broken" else iron_mat)
		head.set_surface_override_material(1, iron_mat)
		if mode == "broken":
			continue
		var light := OmniLight3D.new()
		light.position.y = head_y - 0.1
		# farolas de sodio naranjas y alguna vieja de vapor de mercurio (verdosa)
		var mercury := rng.randf() < 0.22
		light.light_color = Color(0.62, 0.95, 0.72) if mercury else Color(1.0, 0.58, 0.26)
		light.light_energy = 2.6 if not mercury else 2.0
		# halo de luz alrededor de la farola (se ve en la niebla)
		var halo := MeshInstance3D.new()
		halo.mesh = _lamp_halo_mesh(light.light_color)
		halo.position = Vector3(0, head_y - 0.15, 0)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_child(halo)
		light.omni_range = 13.0
		light.omni_attenuation = 1.1
		light.light_volumetric_fog_energy = 1.6
		light.shadow_enabled = lamps.size() < 6
		light.distance_fade_enabled = true
		light.distance_fade_begin = 70.0
		light.distance_fade_length = 20.0
		lamp.add_child(light)
		lamps.append({"light": light, "base": light.light_energy, "mode": mode,
			"speed": rng.randf_range(9.0, 23.0)})


var _halo_meshes := {}

## Disco de luz con degradado (aditivo, siempre de cara) para el halo de las farolas
func _lamp_halo_mesh(c: Color) -> QuadMesh:
	var key := c.to_html()
	if _halo_meshes.has(key):
		return _halo_meshes[key]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 2.6)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_color = Color(0.9, 0.9, 0.9)
	m.disable_fog = false
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 2.6)
	q.material = m
	_halo_meshes[key] = q
	return q


func _lantern_mesh() -> ArrayMesh:
	# Superficie 0: cristal; superficie 1: armazón de hierro
	var glass := CylinderMesh.new()
	glass.top_radius = 0.2
	glass.bottom_radius = 0.13
	glass.height = 0.42
	glass.radial_segments = 4
	glass.rings = 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(glass, 0, Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 0.0, 0)))
	var mesh := st.commit()
	var fr := SurfaceTool.new()
	fr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b45 := Basis(Vector3.UP, PI * 0.25)
	_cyl_into(fr, Transform3D(b45, Vector3(0, 0.29, 0)), 0.05, 0.27, 0.16, 4)
	_cyl_into(fr, Transform3D(b45, Vector3(0, 0.215, 0)), 0.235, 0.235, 0.03, 4)
	_cyl_into(fr, Transform3D(b45, Vector3(0, -0.235, 0)), 0.15, 0.08, 0.06, 4)
	_cyl_into(fr, Transform3D(Basis(), Vector3(0, 0.42, 0)), 0.015, 0.04, 0.12, 6)
	for k in 4:
		var a := PI * 0.5 * k
		var off := Vector3(cos(a), 0, sin(a)) * 0.165
		_box_into(fr, Transform3D(Basis(Vector3.UP, a), off), Vector3(0.02, 0.44, 0.02))
	fr.commit(mesh)
	return mesh


func _bracket_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box_into(st, Transform3D(Basis(), Vector3(0, 0.1, -0.3)), Vector3(0.04, 0.04, 0.62))
	_box_into(st, Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0, -0.12, -0.42)), Vector3(0.03, 0.03, 0.5))
	_box_into(st, Transform3D(Basis(), Vector3(0, -0.05, -0.6)), Vector3(0.14, 0.4, 0.03))
	_cyl_into(st, Transform3D(Basis(), Vector3(0, 0.06, 0)), 0.02, 0.02, 0.1, 6)
	return st.commit()


# ---------------------------------------------------------------- navegación

func _bake_navigation() -> void:
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nm.geometry_collision_mask = 0xFFFFFFFF & ~16   # las puertas que se compran no cuentan
	# Sólo hasta 2.6 m de altura: así no se generan zonas en tejados ni terrazas
	nm.filter_baking_aabb = AABB(Vector3(bounds.position.x, -1.5, bounds.position.y),
		Vector3(bounds.size.x, 4.1, bounds.size.y))
	# zonas de las paradas nuevas: cada una con su trozo de navmesh (antes que el principal)
	if not islands.is_empty():
		var pnm: NavigationMesh = nm.duplicate()
		var sgd := NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(pnm, sgd, nav_region)
		NavigationServer3D.map_set_edge_connection_margin(nav_region.get_navigation_map(), 1.6)
		for il in islands:
			var r: Rect2 = il["rect"]
			# las islas pegadas al recorte se hornean justo hasta su borde, para que los
			# bordes de las dos navmesh coincidan y se unan
			if r.intersects(bounds):
				if r.position.x < bounds.position.x and r.end.x > bounds.position.x:
					r = Rect2(r.position, Vector2(bounds.position.x - r.position.x, r.size.y))
				elif r.end.x > bounds.end.x and r.position.x < bounds.end.x:
					r = Rect2(Vector2(bounds.end.x, r.position.y), Vector2(r.end.x - bounds.end.x, r.size.y))
			var inm: NavigationMesh = pnm.duplicate()
			var hmin := INF
			var hmax := -INF
			var sx := r.position.x
			while sx <= r.end.x:
				var sz := r.position.y
				while sz <= r.end.y:
					var hh := gy3(sx, sz)
					hmin = minf(hmin, hh)
					hmax = maxf(hmax, hh)
					sz += 5.0
				sx += 5.0
			inm.filter_baking_aabb = AABB(Vector3(r.position.x, hmin - 1.5, r.position.y), Vector3(r.size.x, hmax - hmin + 4.1, r.size.y))
			NavigationServer3D.bake_from_source_geometry_data(inm, sgd)
			var reg := NavigationRegion3D.new()
			reg.name = "Navegacion_" + str(il["zone"])
			reg.navigation_mesh = inm
			add_child(reg)
	nav_region.navigation_mesh = nm
	_baking = true
	nav_region.bake_navigation_mesh(false)


func request_rebake() -> void:
	# Al abrir una puerta: recalcular la navegación en segundo plano
	if _baking:
		_rebake_pending = true
		return
	_baking = true
	nav_region.bake_navigation_mesh(true)


func _on_bake_finished() -> void:
	_baking = false
	if _rebake_pending:
		_rebake_pending = false
		request_rebake()
	navigation_ready.emit()


func open_exterior() -> void:
	open_zone("avenida")


func open_zone(z: String) -> void:
	open_zones[z] = true
	if z == "avenida":
		exterior_open = true


func zone_open(z: String) -> bool:
	if playable.is_empty() or z == "":
		return exterior_open
	return open_zones.get(z, false)
