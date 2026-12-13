extends Node3D
## Nivel del jefe final: el patio de armas del Ayuntamiento (como un claustro
## de granito con soportales), de noche y con braseros. Se entra por la puerta
## del Ayuntamiento cuando tiene el ojo, la bandera y la vaca. Aquí cae Salva.

const PLAY := Rect2(-26, -26, 52, 52)

var town
var nav: NavigationRegion3D
var entry := Vector3(0, 0.2, 20)      # donde apareces (local)
var exit_portal: Area3D
var started := false


static func create(t, origin: Vector3):
	var a = load("res://scripts/boss_arena.gd").new()
	a.name = "PatioAyuntamiento"
	a.town = t
	t.add_child(a)
	a.position = origin
	a._build()
	return a


func _m(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, collide := false) -> Node3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	if not collide:
		mi.position = pos
		parent.add_child(mi)
		return mi
	var b := StaticBody3D.new()
	b.position = pos
	parent.add_child(b)
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	return b


func _build() -> void:
	nav = NavigationRegion3D.new()
	nav.name = "NavPatio"
	add_child(nav)
	var granite := _m(Color(0.5, 0.49, 0.46), 0.95)
	granite.albedo_texture = town.soft_noise
	granite.uv1_triplanar = true
	granite.uv1_scale = Vector3(0.3, 0.3, 0.3)
	var paving := granite.duplicate() as StandardMaterial3D
	paving.albedo_color = Color(0.36, 0.35, 0.33)
	var dark := _m(Color(0.25, 0.24, 0.22), 0.95)
	# suelo enlosado
	_box(nav, Vector3(70, 1.0, 70), Vector3(0, -0.5, 0), paving, true)
	# soportales: columnas y arcos en los cuatro lados, muros detrás
	for side in 4:
		var a := side * PI * 0.5
		var fwd := Vector3(sin(a), 0, cos(a))
		var right := Vector3(cos(a), 0, -sin(a))
		var wall := _box(nav, Vector3(60, 14, 2), fwd * 31.0 + Vector3.UP * 7.0, granite, true)
		wall.rotation.y = a
		var k := -24.0
		while k <= 24.0:
			var col := _box(nav, Vector3(1.0, 6.0, 1.0), fwd * 27.0 + right * k + Vector3.UP * 3.0, granite, true)
			col.rotation.y = a
			k += 6.0
		var beam := _box(nav, Vector3(54, 1.2, 1.2), fwd * 27.0 + Vector3.UP * 6.6, dark)
		beam.rotation.y = a
		var roof := _box(nav, Vector3(56, 0.4, 5.0), fwd * 28.5 + Vector3.UP * 7.4, dark)
		roof.rotation.y = a
		# balcones con barandilla (piso de arriba)
		var balc := _box(nav, Vector3(52, 0.15, 1.2), fwd * 29.4 + Vector3.UP * 10.0, dark)
		balc.rotation.y = a
	# braseros
	for p in [Vector3(-14, 0, -14), Vector3(14, 0, -14), Vector3(-14, 0, 14), Vector3(14, 0, 14)]:
		_box(nav, Vector3(0.6, 1.2, 0.6), p + Vector3.UP * 0.6, dark, true)
		var fire := OmniLight3D.new()
		fire.light_color = Color(1.0, 0.55, 0.2)
		fire.light_energy = 2.5
		fire.omni_range = 16.0
		fire.position = p + Vector3.UP * 1.8
		add_child(fire)
		var fl := CPUParticles3D.new()
		fl.amount = 24
		fl.lifetime = 0.7
		fl.direction = Vector3.UP
		fl.spread = 15.0
		fl.initial_velocity_min = 1.0
		fl.initial_velocity_max = 2.0
		fl.gravity = Vector3(0, 1, 0)
		fl.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		fl.emission_sphere_radius = 0.2
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.16
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(1.0, 0.6, 0.15)
		sm.material = fm
		fl.mesh = sm
		fl.position = p + Vector3.UP * 1.3
		add_child(fl)
	# escudo del pueblo en el muro del fondo
	var shield := _box(self, Vector3(4, 5, 0.3), Vector3(0, 9.0, -29.8), _m(Color(0.6, 0.12, 0.1), 0.6))
	var lbl := Label3D.new()
	lbl.text = "GUADALIX DE LA SIERRA"
	lbl.font_size = 64
	lbl.pixel_size = 0.012
	lbl.modulate = Color(1.0, 0.85, 0.4)
	lbl.position = Vector3(0, 12.5, -29.6)
	add_child(lbl)
	# zombies de las oleadas: puntos de aparición en los soportales (zona "salva")
	for side in 4:
		var a := side * PI * 0.5
		var fwd := Vector3(sin(a), 0, cos(a))
		var right := Vector3(cos(a), 0, -sin(a))
		for k in [-18.0, -6.0, 6.0, 18.0]:
			town.spawn_points.append(position + fwd * 28.5 + right * k + Vector3.UP * 0.05)
			town.spawn_zones.append("salva")
	_bake()


func contains(p: Vector3) -> bool:
	var lp := p - position
	return absf(lp.x) < 200.0 and absf(lp.z) < 200.0


func _bake() -> void:
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nm.geometry_collision_mask = 0xFFFFFFFF & ~16
	var lim := PLAY.grow(4.0)
	nm.filter_baking_aabb = AABB(Vector3(lim.position.x, -1.5, lim.position.y), Vector3(lim.size.x, 4.1, lim.size.y))
	nav.navigation_mesh = nm
	nav.bake_navigation_mesh(false)


## Salida al pueblo (aparece al derrotar a Salva)
func open_exit(back_to: Vector3) -> void:
	exit_portal = Area3D.new()
	exit_portal.collision_layer = 0
	exit_portal.collision_mask = 2
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3, 3, 1.5)
	cs.shape = bs
	cs.position.y = 1.5
	exit_portal.add_child(cs)
	add_child(exit_portal)
	exit_portal.position = Vector3(0, 0, 25.5)
	var glow := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(3, 3)
	glow.mesh = qm
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(1.0, 0.85, 0.4, 0.7)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.material_override = gm
	glow.position.y = 1.5
	exit_portal.add_child(glow)
	var l := Label3D.new()
	l.text = "VOLVER AL PUEBLO"
	l.font_size = 48
	l.pixel_size = 0.006
	l.position.y = 3.4
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	exit_portal.add_child(l)
	exit_portal.body_entered.connect(func(b):
		if b.is_in_group("player"):
			b.global_position = back_to
			b.velocity = Vector3.ZERO)
