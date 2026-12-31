extends RefCounted
## Objetos de misión del easter egg final (cadenas de Triger, Lito y la vaca).
## Modelos hechos con primitivas, como las piezas del cañón.

const NAMES := {
	"leche": "LA LECHE DE SALVA",
	"ojo": "EL OJO LOCO DE TRIGER",
	"vino": "LA BOTELLA DE VINO",
	"bandera": "LA BANDERA DEL ORGULLO",
	"vaca_juguete": "LA VACA DE JUGUETE",
	"vaca_patetica": "LA VACA PATÉTICA",
	"vaca_sagrada": "LA VACA SAGRADA",
}
const SHORT := {
	"leche": "Leche de Salva (granada) [Q]",
	"ojo": "Ojo loco de Triger",
	"vino": "Botella de vino",
	"bandera": "Bandera del orgullo",
	"vaca_juguete": "Vaca de juguete",
	"vaca_patetica": "Vaca patética",
	"vaca_sagrada": "Vaca sagrada",
}


static func is_quest(id: String) -> bool:
	return NAMES.has(id)


static func _m(c: Color, rough := 0.6, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m


static func _box(p: Node3D, s: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	p.add_child(mi)
	return mi


static func _sph(p: Node3D, r: float, pos: Vector3, m: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	mi.scale = sc
	p.add_child(mi)
	return mi


static func _cyl(p: Node3D, r: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO, r_top := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = r
	cm.top_radius = r if r_top < 0.0 else r_top
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	p.add_child(mi)
	return mi


## Escala de cada objeto modelado en Blender (tools/blender_items.py) respecto a su GLB.
const BLENDER_SCALE := {"vaca_juguete": 0.22, "vaca_patetica": 0.55, "vaca_sagrada": 0.6}


static func model(id: String, s := 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = id
	var pm := Props.mesh("item_" + id)
	if pm:
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		var k: float = BLENDER_SCALE.get(id, 1.0)
		mi.scale = Vector3.ONE * k
		root.add_child(mi)
		if id == "vaca_sagrada":
			_halo(root, k, 0.85 * k)
		if s != 1.0:
			root.scale = Vector3(s, s, s)
		return root
	match id:
		"leche":
			_carton(root)
		"ojo":
			var white := _m(Color(0.95, 0.93, 0.88), 0.3)
			_sph(root, 0.13, Vector3.ZERO, white)
			_sph(root, 0.07, Vector3(0.03, 0.02, -0.08), _m(Color(0.1, 0.75, 0.2), 0.3, 0.0, 1.2), Vector3(1, 1, 0.5))
			_sph(root, 0.035, Vector3(0.035, 0.025, -0.115), _m(Color(0.02, 0.02, 0.02), 0.2))
			var vein := _m(Color(0.8, 0.05, 0.05), 0.5)
			for k in 5:
				var a := k * 1.25
				_box(root, Vector3(0.006, 0.006, 0.09), Vector3(cos(a) * 0.1, sin(a) * 0.1, -0.03), vein, Vector3(0, 0, a))
			_cyl(root, 0.025, 0.12, Vector3(0, 0, 0.16), vein, Vector3(PI * 0.5, 0, 0), 0.01)   # nervio colgando
		"vino":
			var glass := _m(Color(0.12, 0.3, 0.12), 0.1, 0.3)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.albedo_color.a = 0.85
			_cyl(root, 0.045, 0.22, Vector3(0, 0.11, 0), glass)
			_cyl(root, 0.045, 0.06, Vector3(0, 0.25, 0), glass, Vector3.ZERO, 0.016)
			_cyl(root, 0.016, 0.09, Vector3(0, 0.32, 0), glass)
			_cyl(root, 0.018, 0.03, Vector3(0, 0.375, 0), _m(Color(0.5, 0.05, 0.1), 0.4))
			_box(root, Vector3(0.07, 0.08, 0.005), Vector3(0, 0.11, -0.046), _m(Color(0.92, 0.88, 0.75)))
		"bandera":
			_cyl(root, 0.012, 1.1, Vector3(0, 0.55, 0), _m(Color(0.75, 0.75, 0.78), 0.3, 0.7))
			var cols := [Color(0.9, 0.1, 0.1), Color(1.0, 0.55, 0.0), Color(1.0, 0.9, 0.1), Color(0.1, 0.6, 0.2),
				Color(0.15, 0.3, 0.85), Color(0.5, 0.15, 0.6)]
			for k in 6:
				_box(root, Vector3(0.6, 0.06, 0.01), Vector3(0.31, 1.05 - k * 0.06, 0), _m(cols[k], 0.8))
			# símbolo feminista sobre las franjas
			var w := _m(Color(1, 1, 1), 0.5)
			_cyl(root, 0.06, 0.012, Vector3(0.31, 0.92, -0.012), w, Vector3(PI * 0.5, 0, 0))
			_cyl(root, 0.042, 0.016, Vector3(0.31, 0.92, -0.014), _m(cols[2], 0.8), Vector3(PI * 0.5, 0, 0))
			_box(root, Vector3(0.012, 0.09, 0.01), Vector3(0.31, 0.83, -0.014), w)
			_box(root, Vector3(0.06, 0.012, 0.01), Vector3(0.31, 0.83, -0.014), w)
		"vaca_juguete":
			_cow(root, 0.22, Color(0.97, 0.97, 0.95), Color(0.08, 0.08, 0.08), false, false)
		"vaca_patetica":
			_cow(root, 0.55, Color(0.7, 0.66, 0.6), Color(0.35, 0.3, 0.26), true, false)
		"vaca_sagrada":
			_cow(root, 0.6, Color(1.0, 0.82, 0.3), Color(0.85, 0.6, 0.1), false, true)
	if s != 1.0:
		root.scale = Vector3(s, s, s)
	return root


## Cartón de leche (granada): brick con etiqueta y tapón
static func _carton(root: Node3D) -> void:
	var white := _m(Color(0.96, 0.96, 0.95), 0.6)
	var blue := _m(Color(0.15, 0.35, 0.8), 0.6)
	_box(root, Vector3(0.09, 0.18, 0.06), Vector3(0, 0.09, 0), white)
	_box(root, Vector3(0.092, 0.07, 0.062), Vector3(0, 0.1, 0), blue)
	_box(root, Vector3(0.09, 0.03, 0.04), Vector3(0, 0.195, 0), white, Vector3(PI * 0.25, 0, 0))
	_cyl(root, 0.012, 0.02, Vector3(0.02, 0.2, 0.0), _m(Color(0.1, 0.5, 0.9), 0.4))
	var l := Label3D.new()
	l.text = "LECHE\nDE SALVA"
	l.font_size = 22
	l.pixel_size = 0.0012
	l.modulate = Color(1, 1, 1)
	l.outline_size = 4
	l.outline_modulate = Color(0.05, 0.1, 0.3)
	l.position = Vector3(0, 0.1, -0.032)
	l.rotation.y = PI
	root.add_child(l)


## Vaca: juguete (pequeña y blanca con manchas), patética (flaca, gris y triste)
## o sagrada (dorada con aureola). Mira hacia -Z.
static func _cow(root: Node3D, s: float, base: Color, spot: Color, sad: bool, holy: bool) -> void:
	var skin := _m(base, 0.45 if holy else 0.8, 0.7 if holy else 0.0, 0.6 if holy else 0.0)
	var dark := _m(spot, 0.6, 0.5 if holy else 0.0)
	var pink := _m(Color(0.95, 0.6, 0.65), 0.6)
	var thin := 0.6 if sad else 1.0
	var body := Vector3(0.5 * thin, 0.42 * thin, 1.0) * s
	_box(root, body, Vector3(0, 0.62 * s, 0), skin)
	if not holy:
		for p in [Vector3(0.18, 0.7, 0.1), Vector3(-0.2, 0.62, -0.2), Vector3(0.1, 0.55, 0.32)]:
			_box(root, Vector3(0.02 + body.x * 0.5, 0.18, 0.22) * Vector3(1, s, s), Vector3(p.x * thin, p.y, p.z) * s + Vector3(0.0, 0, 0), dark)
	# cabeza (gacha si es la patética)
	var hy := (0.62 if sad else 0.85) * s
	var head := Node3D.new()
	head.position = Vector3(0, hy, -0.55 * s)
	head.rotation.x = 0.5 if sad else 0.0
	root.add_child(head)
	_box(head, Vector3(0.3, 0.3, 0.34) * s, Vector3(0, 0, -0.1 * s), skin)
	_box(head, Vector3(0.26, 0.16, 0.12) * s, Vector3(0, -0.08 * s, -0.3 * s), pink)
	for x in [-1.0, 1.0]:
		_sph(head, 0.035 * s, Vector3(x * 0.09 * s, 0.06 * s, -0.27 * s), _m(Color(0.05, 0.05, 0.05), 0.2))
		_box(head, Vector3(0.14, 0.05, 0.08) * s, Vector3(x * 0.2 * s, 0.08 * s, -0.05 * s), skin, Vector3(0, 0, x * (0.6 if sad else -0.2)))
		_cyl(head, 0.03 * s, 0.14 * s, Vector3(x * 0.12 * s, 0.2 * s, -0.08 * s), dark if not holy else _m(Color(1, 0.95, 0.7), 0.3, 0.9, 1.0), Vector3(0, 0, -x * 0.5), 0.012 * s)
	if sad:
		# lagrimón
		_sph(head, 0.03 * s, Vector3(0.1 * s, -0.02 * s, -0.28 * s), _m(Color(0.5, 0.8, 1.0), 0.1, 0.0, 0.8), Vector3(0.7, 1.3, 0.7))
	# patas
	for px in [-1.0, 1.0]:
		for pz in [-1.0, 1.0]:
			_cyl(root, 0.06 * s * thin, 0.42 * s, Vector3(px * 0.17 * s * thin, 0.21 * s, pz * 0.38 * s), skin)
			_cyl(root, 0.065 * s * thin, 0.06 * s, Vector3(px * 0.17 * s * thin, 0.03 * s, pz * 0.38 * s), dark)
	_sph(root, 0.1 * s, Vector3(0, 0.42 * s, 0.2 * s), pink, Vector3(1, 0.7 * thin, 1))   # ubre
	_cyl(root, 0.015 * s, 0.4 * s, Vector3(0, 0.62 * s, 0.6 * s), skin, Vector3(0.6, 0, 0))   # rabo
	if holy:
		var halo := _m(Color(1.0, 0.95, 0.6), 0.2, 0.8, 3.0)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.16 * s
		tm.outer_radius = 0.2 * s
		ring.mesh = tm
		ring.material_override = halo
		ring.position = Vector3(0, hy + 0.35 * s, -0.6 * s)
		root.add_child(ring)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.85, 0.4)
		l.light_energy = 1.5
		l.omni_range = 4.0
		l.position = Vector3(0, s * 1.2, 0)
		root.add_child(l)


## Aureola y luz de la vaca sagrada (versión de Blender).
static func _halo(root: Node3D, s: float, hy: float) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.16 * s
	tm.outer_radius = 0.2 * s
	ring.mesh = tm
	ring.material_override = _m(Color(1.0, 0.95, 0.6), 0.2, 0.8, 3.0)
	ring.position = Vector3(0, hy + 0.4 * s, -0.58 * s)
	root.add_child(ring)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.85, 0.4)
	l.light_energy = 1.5
	l.omni_range = 4.0
	l.position = Vector3(0, s * 1.2, 0)
	root.add_child(l)
