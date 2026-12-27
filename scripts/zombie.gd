extends CharacterBody3D
## Zombie al estilo World at War:
##  - sale del suelo,
##  - si le toca una ventana, va hacia ella, arranca las tablas y entra,
##  - persigue al jugador por la malla de navegación y ataca,
##  - si caes con Quick Revive, se aleja mientras te levantas.
## Cuerpo procedural articulado; si hay modelos de Mixamo en
## res://assets/zombies/ (walk, run, attack, death, rise) los usa.

enum State { RISING, TO_WINDOW, TEARING, CLIMBING, CHASE, WANDER }

const ATTACK_RANGE := 1.4
const ATTACK_DAMAGE := 50.0
const NPC_FACE := "res://assets/npc/cara.png"   # foto de la cara del NPC del skatepark
const FACES_DIR := "res://assets/faces/"         # caras de los colegas (fotos recortadas, .webp: fuera de LFS)
const CROWD_FACES := ["nandigi", "chaqueta", "jointas", "peralta"]
const CROWD_FACE_CHANCE := 0.55
const HEADSHOT_MULT := 4.0
const SKIN_SHADER = preload("res://shaders/zombie_skin.gdshader")
const CLOTH_SHADER = preload("res://shaders/zombie_cloth.gdshader")
const MIXAMO_DIR := "res://assets/zombies/"

static var _noise: NoiseTexture2D
static var _mixamo_checked := false
static var _mixamo_scene: PackedScene
static var _mixamo_anims := {}

var player
var manager
var window = null              # barricada asignada
var max_health := 150.0
var speed := 1.3
var runner := false

var state := State.RISING
var health := 150.0
var dead := false
var agent: NavigationAgent3D
var col_shape: CollisionShape3D

# cuerpo procedural
var visual: Node3D
var hips: Node3D
var spine: Node3D
var head: Node3D
var jaw: Node3D
var shoulder_l: Node3D
var shoulder_r: Node3D
var elbow_l: Node3D
var elbow_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var knee_l: Node3D
var knee_r: Node3D
var limp := 0.0
var lost_arm := false
# Mixamo
var anim_player: AnimationPlayer
var cur_anim := ""

var anim_t := 0.0
var attack_cd := 0.0
var attack_anim := 0.0
var tear_cd := 0.0
var repath := 0.0
var moan_cd := 0.0
var head_tilt := 0.0
var special := ""            # "" normal, "panzer" (L'Antica) o "npc" (skatepark)
var waiting := false
var party_center = null       # Vector3: fiesta de la charanga (no atacan, bailan en corro)
var party_phase := 0.0
var uncounted := false        # no cuenta en la ronda (desafío del tanatorio, músicos)         # quieto mirándote hasta que lo despiertan (Triger junto a su coche)
var stripped := false        # npc: ya le has quitado los calzoncillos
var no_drop := false         # especiales que no sueltan nada (los del jefe final)
var nametag := ""            # nombre encima de la cabeza (Triger, el rival de Lito...)
var face := ""               # cara de un colega en la cabeza ("" = al azar entre CROWD_FACES)
var attack_damage := ATTACK_DAMAGE
var stuck_t := 0.0
var progress_t := 0.0
var last_pos := Vector3.ZERO
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
# Cañón de Zurraspa: resbalón (estilo Die Rise) y "sentirse sucio"
var slip_t := 0.0
var slip_total := 0.0
var slip_immune := 0.0
var slip_vel := Vector3.ZERO
var fall := 0.0               # 0 = de pie, 1 = en el suelo
var dirty_t := 0.0
var stink: CPUParticles3D


func _ready() -> void:
	add_to_group("zombies")
	if special == "npc":
		add_to_group("interactables")
	health = max_health
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8 | 16
	floor_snap_length = 0.3
	col_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.85
	col_shape.shape = cap
	col_shape.position.y = 0.925
	add_child(col_shape)

	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.6
	agent.target_desired_distance = 0.5
	agent.path_max_distance = 3.0
	add_child(agent)

	_load_mixamo()
	if _mixamo_scene and _mixamo_anims.has("walk"):
		_build_mixamo()
	else:
		_build_body()
	anim_t = randf() * 10.0
	head_tilt = randf_range(-0.35, 0.35)
	if special != "":
		_setup_special()
	elif head == null and anim_player:
		# zombie de Mixamo: la cara va pegada al hueso de la cabeza
		if face == "" and randf() < CROWD_FACE_CHANCE:
			face = CROWD_FACES[randi() % CROWD_FACES.size()]
		if face != "":
			var hh := _mixamo_head()
			if hh:
				add_face(hh, face, Vector3(0, 0.1, -0.105), Vector2(0.17, 0.21), true)
	elif head:
		if face == "" and randf() < CROWD_FACE_CHANCE:
			face = CROWD_FACES[randi() % CROWD_FACES.size()]
		if face != "":
			add_face(head, face, Vector3(0, 0.06, -0.135), Vector2(0.24, 0.28), true)
	moan_cd = randf_range(1.0, 5.0)
	last_pos = global_position
	_rise()


# ---------------------------------------------------------------- aparición

func _rise() -> void:
	state = State.RISING
	visual.position.y = -1.95
	if anim_player and _mixamo_anims.has("rise"):
		_play("rise")
		# la de Mixamo dura 6 s: se acelera para salir del suelo en ~2 s, como la procedural
		anim_player.speed_scale = _mixamo_anims["rise"].length / 2.0
		visual.position.y = 0.0
		get_tree().create_timer(1.9).timeout.connect(_end_rise)
		return
	var tw := create_tween()
	tw.tween_property(visual, "position:y", 0.0, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_end_rise)
	# tierra que salta
	_dust()


## El colega del skatepark: [F] para quitarle los calzoncillos
func can_interact(p) -> bool:
	return special == "npc" and not dead and not stripped and global_position.distance_to(p.global_position) < 2.6


func get_prompt(_p) -> String:
	return "[F] Quitarle los calzoncillos al colega"


func is_hold() -> bool:
	return false


func interact(_p) -> void:
	stripped = true
	var scene = get_tree().current_scene
	if scene and scene.has_method("collect_part"):
		scene.collect_part("calzoncillo")
	Sfx.play("part_pickup", -2.0)


func _end_rise() -> void:
	if dead:
		return
	if special == "npc" or waiting:
		state = State.WANDER
		return
	state = State.TO_WINDOW if window != null else State.CHASE


func _dust() -> void:
	var p := CPUParticles3D.new()
	p.amount = 24
	p.one_shot = true
	p.explosiveness = 0.7
	p.lifetime = 1.2
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0, -4, 0)
	var m := BoxMesh.new()
	m.size = Vector3(0.05, 0.05, 0.05)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.2, 0.15)
	m.material = mat
	p.mesh = m
	add_child(p)
	p.position.y = 0.1
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


# ---------------------------------------------------------------- cuerpo procedural

static func _noise_tex() -> NoiseTexture2D:
	if _noise == null:
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.03
		fn.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.noise = fn
	return _noise


static var _glow_mesh: QuadMesh

## Halo naranja de los ojos (se ve en la oscuridad, como en los zombies clásicos)
static func _eye_glow_mesh() -> QuadMesh:
	if _glow_mesh:
		return _glow_mesh
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 2.2)
			img.set_pixel(x, y, Color(1.0, 0.55, 0.12, a))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_color = Color(1.6, 1.0, 0.5)
	m.no_depth_test = false
	_glow_mesh = QuadMesh.new()
	_glow_mesh.size = Vector2(0.09, 0.09)
	_glow_mesh.material = m
	return _glow_mesh


func _skin_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SKIN_SHADER
	m.set_shader_parameter("noise_tex", _noise_tex())
	var tints := [Color(0.38, 0.40, 0.32), Color(0.42, 0.38, 0.34), Color(0.34, 0.37, 0.33), Color(0.44, 0.41, 0.36)]
	m.set_shader_parameter("tint", tints[randi() % tints.size()])
	m.set_shader_parameter("blood", randf_range(0.25, 0.6))
	if special == "npc":
		m.set_shader_parameter("tint", Color(0.86, 0.66, 0.54))
		m.set_shader_parameter("blood", 0.0)
	m.set_shader_parameter("seed", randf() * 10.0)
	return m


func _cloth_mat(c: Color, tear: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CLOTH_SHADER
	m.set_shader_parameter("noise_tex", _noise_tex())
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("tear", tear)
	m.set_shader_parameter("blood", randf_range(0.2, 0.6))
	m.set_shader_parameter("seed", randf() * 10.0)
	if special == "npc":
		m.set_shader_parameter("tear", 0.0)
		m.set_shader_parameter("blood", 0.0)
	return m


func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _cap(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, scl := Vector3.ONE) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, r * 2.0)
	m.radial_segments = 12
	m.rings = 4
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.scale = scl
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## Elipsoide (esfera escalada a "s"): formas blandas en vez de cajas
func _ell(parent: Node3D, s: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 12
	m.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation = rot
	mi.scale = s
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _boxm(parent: Node3D, s: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = s
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_body() -> void:
	var skin := _skin_mat()
	var shirts := [Color(0.42, 0.40, 0.36), Color(0.25, 0.28, 0.35), Color(0.45, 0.35, 0.25),
		Color(0.30, 0.22, 0.20), Color(0.20, 0.27, 0.22), Color(0.55, 0.52, 0.48), Color(0.35, 0.12, 0.10)]
	var pants_c := [Color(0.13, 0.14, 0.18), Color(0.25, 0.22, 0.17), Color(0.18, 0.2, 0.25), Color(0.1, 0.1, 0.1)]
	var shirt := _cloth_mat(shirts[randi() % shirts.size()], randf_range(0.2, 0.6))
	var pants := _cloth_mat(pants_c[randi() % pants_c.size()], randf_range(0.1, 0.4))
	var shoe := StandardMaterial3D.new()
	shoe.albedo_color = Color(0.08, 0.07, 0.06)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.03, 0.01, 0.01)
	var blood := StandardMaterial3D.new()
	blood.albedo_color = Color(0.3, 0.02, 0.02)
	blood.roughness = 0.3
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color(1.0, 0.6, 0.1)
	eye.emission_enabled = true
	eye.emission = Color(1.0, 0.5, 0.05)
	eye.emission_energy_multiplier = 5.0
	var hair := StandardMaterial3D.new()
	hair.albedo_color = [Color(0.08, 0.06, 0.05), Color(0.3, 0.28, 0.25), Color(0.18, 0.12, 0.08)][randi() % 3]
	hair.roughness = 1.0
	var teeth := StandardMaterial3D.new()
	teeth.albedo_color = Color(0.7, 0.65, 0.45)

	visual = Node3D.new()
	visual.name = "Cuerpo"
	add_child(visual)
	var s := randf_range(0.94, 1.06)
	visual.scale = Vector3(s, s, s)
	limp = randf_range(0.0, 0.5) if randf() < 0.4 else 0.0
	lost_arm = randf() < 0.12

	hips = _joint(visual, Vector3(0, 0.95, 0))
	_cap(hips, 0.15, 0.32, Vector3(0, 0.0, 0), pants, Vector3(1.2, 0.7, 0.85))
	for side in [-1.0, 1.0]:
		var leg := _joint(hips, Vector3(0.1 * side, -0.03, 0))
		_cap(leg, 0.075, 0.5, Vector3(0, -0.22, 0), pants)
		var knee := _joint(leg, Vector3(0, -0.45, 0))
		_cap(knee, 0.06, 0.48, Vector3(0, -0.22, 0), pants)
		_ell(knee, Vector3(0.11, 0.08, 0.27), Vector3(0, -0.46, -0.05), shoe)
		if side < 0:
			leg_l = leg
			knee_l = knee
		else:
			leg_r = leg
			knee_r = knee

	spine = _joint(hips, Vector3(0, 0.08, 0))
	_cap(spine, 0.16, 0.42, Vector3(0, 0.12, 0), shirt, Vector3(1.15, 1.0, 0.8))     # vientre
	_cap(spine, 0.18, 0.4, Vector3(0, 0.36, 0), shirt, Vector3(1.3, 1.0, 0.78))     # pecho
	_cap(spine, 0.13, 0.3, Vector3(0, 0.3, 0.0), skin, Vector3(1.1, 1.0, 0.7))      # piel bajo la camisa
	_cap(spine, 0.055, 0.16, Vector3(0, 0.6, 0.01), skin)                           # cuello
	_ell(spine, Vector3(0.18, 0.16, 0.03), Vector3(randf_range(-0.08, 0.08), randf_range(0.2, 0.45), -0.13), blood)
	# jirones de la camisa colgando
	for k in randi_range(1, 3):
		var strip := _boxm(spine, Vector3(randf_range(0.04, 0.08), randf_range(0.12, 0.22), 0.012),
			Vector3(randf_range(-0.17, 0.17), -0.08, -0.13 if randf() < 0.6 else 0.12), shirt)
		strip.rotation.z = randf_range(-0.25, 0.25)
	# a algunos se les ven las costillas por un desgarro
	if randf() < 0.3 and special == "":
		var rib_m := StandardMaterial3D.new()
		rib_m.albedo_color = Color(0.78, 0.72, 0.6)
		rib_m.roughness = 0.5
		var gash := _boxm(spine, Vector3(0.15, 0.16, 0.02), Vector3(0.05, 0.3, -0.15), blood)
		gash.rotation.z = 0.15
		for r in 4:
			var rib := _boxm(spine, Vector3(0.13, 0.014, 0.018), Vector3(0.05, 0.24 + r * 0.04, -0.162), rib_m)
			rib.rotation.z = 0.15

	head = _joint(spine, Vector3(0, 0.68, 0.0))
	var skull := SphereMesh.new()
	skull.radius = 0.12
	skull.height = 0.26
	skull.radial_segments = 16
	skull.rings = 8
	var sk := MeshInstance3D.new()
	sk.mesh = skull
	sk.material_override = skin
	sk.position = Vector3(0, 0.1, 0)
	sk.scale = Vector3(0.92, 1.08, 1.0)
	head.add_child(sk)
	if randf() < 0.7:
		var cap_m := SphereMesh.new()
		cap_m.radius = 0.125
		cap_m.height = 0.16
		cap_m.is_hemisphere = true
		var hc := MeshInstance3D.new()
		hc.mesh = cap_m
		hc.material_override = hair
		hc.position = Vector3(0, 0.15, 0.02)
		hc.scale = Vector3(0.98, 0.7, 1.04)
		head.add_child(hc)
	for side in [-1.0, 1.0]:
		var sock := SphereMesh.new()
		sock.radius = 0.028
		sock.height = 0.05
		var so := MeshInstance3D.new()
		so.mesh = sock
		so.material_override = dark
		so.position = Vector3(0.042 * side, 0.12, -0.1)
		head.add_child(so)
		var e := SphereMesh.new()
		e.radius = 0.014
		e.height = 0.028
		var eo := MeshInstance3D.new()
		eo.mesh = e
		eo.material_override = eye
		eo.position = Vector3(0.042 * side, 0.12, -0.115)
		head.add_child(eo)
		if special == "":
			var halo := MeshInstance3D.new()
			halo.mesh = _eye_glow_mesh()
			halo.position = Vector3(0.042 * side, 0.12, -0.125)
			halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			head.add_child(halo)
	_ell(head, Vector3(0.035, 0.06, 0.04), Vector3(0, 0.08, -0.12), skin)          # nariz
	# orejas, cejas marcadas y pómulos: rompen la bola de la cabeza
	for side in [-1.0, 1.0]:
		_ell(head, Vector3(0.025, 0.06, 0.045), Vector3(0.112 * side, 0.1, 0.0), skin)
		_ell(head, Vector3(0.06, 0.025, 0.04), Vector3(0.045 * side, 0.155, -0.09), skin)
		_ell(head, Vector3(0.05, 0.04, 0.05), Vector3(0.06 * side, 0.07, -0.075), skin)
	jaw = _joint(head, Vector3(0, 0.03, -0.03))
	_ell(jaw, Vector3(0.14, 0.06, 0.12), Vector3(0, -0.02, -0.05), skin)
	_boxm(jaw, Vector3(0.1, 0.015, 0.02), Vector3(0, 0.005, -0.095), teeth)
	_boxm(head, Vector3(0.1, 0.015, 0.02), Vector3(0, 0.035, -0.105), teeth)

	for side in [-1.0, 1.0]:
		var sh := _joint(spine, Vector3(0.23 * side, 0.5, 0))
		_cap(sh, 0.065, 0.2, Vector3(0, -0.02, 0), shirt)                            # hombro
		var upper := _cap(sh, 0.052, 0.34, Vector3(0, -0.16, 0), skin)
		var elbow := _joint(sh, Vector3(0, -0.31, 0))
		var fore := _cap(elbow, 0.046, 0.32, Vector3(0, -0.15, 0), skin)
		var hand := _ell(elbow, Vector3(0.075, 0.12, 0.045), Vector3(0, -0.34, 0), skin)
		for fi in 3:
			_cap(hand, 0.09, 0.5, Vector3(-0.25 + fi * 0.25, -0.55, 0.0), skin, Vector3(1, 1, 1))
		_cap(sh, 0.06, 0.2, Vector3(0, -0.08, 0), shirt)                              # manga
		if side < 0:
			shoulder_l = sh
			elbow_l = elbow
			if lost_arm:
				fore.visible = false
				hand.visible = false
				_boxm(elbow, Vector3(0.08, 0.05, 0.08), Vector3(0, -0.02, 0), blood)
		else:
			shoulder_r = sh
			elbow_r = elbow
		upper.name = "brazo"

	if runner:
		spine.rotation.x = -0.35


# ---------------------------------------------------------------- Mixamo

static func _find_file(base: String) -> String:
	for ext in ["fbx", "glb", "gltf"]:
		var p: String = MIXAMO_DIR + base + "." + str(ext)
		if ResourceLoader.exists(p):
			return p
	return ""


static func _load_mixamo() -> void:
	if _mixamo_checked:
		return
	_mixamo_checked = true
	for anim_name in ["walk", "run", "attack", "death", "rise"]:
		var path := _find_file(anim_name)
		if path == "":
			continue
		var scene = load(path)
		if not scene is PackedScene:
			continue
		if _mixamo_scene == null:
			_mixamo_scene = scene
		var inst: Node = scene.instantiate()
		var ap := _find_anim_player(inst)
		if ap:
			# la pista buena es la de más claves ("mixamo_com"); "Take 001" sale vacía (pose T)
			var best := ""
			var best_k := -1
			for n in ap.get_animation_list():
				if n == "RESET":
					continue
				var an: Animation = ap.get_animation(n)
				var k := 0
				for t in an.get_track_count():
					k = maxi(k, an.track_get_key_count(t))
				if k > best_k:
					best_k = k
					best = n
			if best != "":
				var n := best
				var a: Animation = ap.get_animation(n)
				a.loop_mode = Animation.LOOP_LINEAR if anim_name in ["walk", "run"] else Animation.LOOP_NONE
				_mixamo_anims[anim_name] = a
		inst.free()
	if not _mixamo_anims.is_empty():
		print("Zombies de Mixamo cargados: ", _mixamo_anims.keys())


static func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim_player(c)
		if r:
			return r
	return null


func _build_mixamo() -> void:
	visual = Node3D.new()
	visual.name = "Cuerpo"
	add_child(visual)
	var model: Node3D = _mixamo_scene.instantiate()
	visual.add_child(model)
	model.rotation.y = PI   # Mixamo mira a +Z
	# escalar a ~1.8 m
	var aabb := _merged_aabb(model, Transform3D())
	if aabb.size.y > 0.01:
		var s := 1.8 / aabb.size.y * randf_range(0.95, 1.05)
		model.scale = Vector3(s, s, s)
		model.position.y = -aabb.position.y * s
	anim_player = _find_anim_player(model)
	if anim_player == null:
		return
	var lib := AnimationLibrary.new()
	for k in _mixamo_anims:
		lib.add_animation(k, _mixamo_anims[k])
	anim_player.add_animation_library("z", lib)
	_play("walk")
	anim_player.seek(randf() * 1.0, true)


## Nodo pegado al hueso de la cabeza del modelo de Mixamo, en metros y mirando a -Z
## (como la cabeza del cuerpo procedural), para colgar la cara de los colegas.
func _mixamo_head() -> Node3D:
	var sk: Skeleton3D = null
	var st: Array = [visual]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is Skeleton3D:
			sk = n
			break
		st.append_array(n.get_children())
	if sk == null:
		return null
	var bi := -1
	for i in sk.get_bone_count():
		if sk.get_bone_name(i).ends_with("Head"):
			bi = i
			break
	if bi < 0:
		return null
	var att := BoneAttachment3D.new()
	att.bone_idx = bi
	sk.add_child(att)
	var holder := Node3D.new()
	att.add_child(holder)
	var gs: Vector3 = sk.global_transform.basis.get_scale()
	holder.scale = Vector3(1.0 / gs.x, 1.0 / gs.y, 1.0 / gs.z)
	holder.rotation.y = PI
	return holder


func _merged_aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	var t := xf
	if n is Node3D:
		t = xf * n.transform
	if n is MeshInstance3D and n.mesh:
		var a: AABB = t * n.get_aabb()
		out = a
		first = false
	for c in n.get_children():
		var ca := _merged_aabb(c, t)
		if ca.size != Vector3.ZERO:
			out = ca if first else out.merge(ca)
			first = false
	return out


func _play(anim_name: String, blend := 0.25) -> void:
	if anim_player == null or not _mixamo_anims.has(anim_name) or cur_anim == anim_name:
		return
	cur_anim = anim_name
	anim_player.play("z/" + anim_name, blend)


# ---------------------------------------------------------------- comportamiento

func _physics_process(delta: float) -> void:
	if not is_on_floor() and state != State.CLIMBING:
		velocity.y -= gravity * delta
	elif state != State.CLIMBING:
		velocity.y = 0.0
	if dead or player == null or state == State.RISING or state == State.CLIMBING:
		velocity.x = 0.0
		velocity.z = 0.0
		if not dead and state != State.CLIMBING:
			move_and_slide()
		return

	attack_cd -= delta
	tear_cd -= delta
	slip_immune -= delta
	# ¿atascado? cada 2 s mira cuánto ha avanzado (lo usa la ronda para reaparecerlo)
	progress_t += delta
	if progress_t >= 2.0:
		progress_t = 0.0
		var moved := Vector2(global_position.x - last_pos.x, global_position.z - last_pos.z).length()
		var busy_ok: bool = state == State.TEARING or state == State.RISING or state == State.CLIMBING or attack_anim > 0.0 \
			or (player and global_position.distance_to(player.global_position) < ATTACK_RANGE + 0.6)
		stuck_t = 0.0 if (moved > 0.6 or busy_ok) else stuck_t + 2.0
		last_pos = global_position
	if dirty_t > 0.0:
		dirty_t -= delta
		if dirty_t <= 0.0 and stink:
			stink.emitting = false
	if slip_t > 0.0:
		# resbalando: sin IA, se desliza con la inercia que llevaba
		slip_t -= delta
		slip_vel = slip_vel.move_toward(Vector3.ZERO, delta * 3.0)
		velocity.x = slip_vel.x
		velocity.z = slip_vel.z
		move_and_slide()
		if slip_t <= 0.0:
			slip_immune = 1.2   # tiempo para levantarse antes de volver a caer
		return
	var move_dir := Vector3.ZERO
	var spd := speed * (0.6 if dirty_t > 0.0 else 1.0)
	var to_player: Vector3 = player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()

	if player.downed and state == State.CHASE:
		state = State.WANDER
	elif not player.downed and state == State.WANDER and special != "npc" and not waiting:
		state = State.CHASE

	if party_center != null and state != State.RISING and state != State.TO_WINDOW and state != State.TEARING:
		_party(delta)
		return
	if (state == State.TO_WINDOW or state == State.TEARING) and not is_instance_valid(window):
		window = null
		state = State.CHASE
	match state:
		State.TO_WINDOW:
			# si el jugador ya no está dentro del bar, ir directamente a por él
			if not _player_inside_bar() and manager and manager.town.exterior_open:
				state = State.CHASE
			else:
				var target: Vector3 = window.outside_point()
				var d := Vector2(target.x - global_position.x, target.z - global_position.z).length()
				if d < 0.45:
					state = State.TEARING
					tear_cd = randf_range(0.6, 1.2)
				else:
					move_dir = _nav_dir(target, delta)
		State.TEARING:
			var inward: Vector3 = -window.global_transform.basis.z
			_face(inward, delta)
			# empujar contra la ventana
			var target: Vector3 = window.outside_point()
			var off := Vector3(target.x - global_position.x, 0, target.z - global_position.z)
			if off.length() > 0.15:
				move_dir = off.normalized()
				spd = 1.0
			if dist < ATTACK_RANGE + 0.4 and not player.downed and not player.dead:
				_try_attack()
			elif window.is_open():
				_climb()
			elif tear_cd <= 0.0:
				tear_cd = maxf(0.7, 1.5 - manager.round_num * 0.05) if manager else 1.3
				attack_anim = 1.0
				window.tear_board()
		State.CHASE:
			if dist < ATTACK_RANGE and not player.dead:
				_try_attack()
				_face(to_player, delta)
			else:
				move_dir = _nav_dir(player.global_position, delta)
				if dist < 2.2:
					move_dir = to_player.normalized()
		State.WANDER:
			if special == "npc" or waiting:
				# el colega se queda quieto mirándote
				if dist < 10.0 and dist > 0.1:
					_face(to_player.normalized(), delta)
			else:
				var away := -to_player.normalized() if dist > 0.1 else Vector3.FORWARD
				if dist < 14.0:
					move_dir = _nav_dir(global_position + away * 6.0, delta)
					spd = speed * 0.8

	if move_dir.length() > 0.01 and state != State.TEARING:
		_face(move_dir, delta)
	velocity.x = move_dir.x * spd
	velocity.z = move_dir.z * spd
	move_and_slide()


## Fiesta de la charanga: van hasta el Chiqui y dan vueltas en corro bailando
func _party(delta: float) -> void:
	var c: Vector3 = party_center
	var off := global_position - c
	off.y = 0.0
	var r := off.length()
	var move_dir := Vector3.ZERO
	party_phase += delta
	if r > 6.0:
		move_dir = _nav_dir(c, delta)
	else:
		var tang := Vector3(-off.z, 0, off.x).normalized() if r > 0.1 else Vector3.RIGHT
		var radial := -off.normalized() * (r - 3.2) * 0.6 if r > 0.1 else Vector3.ZERO
		move_dir = (tang + radial).normalized()
		# saltitos y brazos arriba al ritmo (132 bpm)
		var beat := party_phase * 2.2
		visual.position.y = absf(sin(beat * PI)) * 0.18
		visual.rotation.z = sin(beat * PI) * 0.12
	_face(move_dir, delta)
	velocity.x = move_dir.x * 2.6
	velocity.z = move_dir.z * 2.6
	move_and_slide()


func _nav_dir(target: Vector3, delta: float) -> Vector3:
	repath -= delta
	if repath <= 0.0:
		agent.target_position = target
		repath = 0.25 + randf() * 0.15
	var d := agent.get_next_path_position() - global_position
	d.y = 0.0
	if d.length() < 0.05:
		d = target - global_position
		d.y = 0.0
	return d.normalized()


func is_tearing() -> bool:
	return state == State.TEARING


func _player_inside_bar() -> bool:
	if manager == null or manager.town.bar == null:
		return true
	return manager.town.bar.is_inside_interior(player.global_position)


func _try_attack() -> void:
	if attack_cd > 0.0 or player.downed or player.dead:
		return
	attack_cd = 1.1
	attack_anim = 1.0
	Sfx.play3d("zombie_attack_%d" % (randi() % 3), global_position + Vector3(0, 1.5, 0), -2.0, randf_range(0.85, 1.15))
	_play("attack", 0.1)
	if anim_player:
		anim_player.speed_scale = 2.4
	# el golpe llega un poco después del gesto
	await get_tree().create_timer(0.25).timeout
	if dead or not is_inside_tree() or player.downed or player.dead:
		return
	var d := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
	if d < ATTACK_RANGE + 0.5:
		player.take_damage(attack_damage)


func _climb() -> void:
	state = State.CLIMBING
	col_shape.disabled = true
	var a := global_position
	var b: Vector3 = window.inside_point()
	var mid := (a + b) * 0.5 + Vector3(0, 0.9, 0)
	_face(b - a, 1.0)
	var tw := create_tween()
	tw.tween_property(self, "global_position", mid, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position", b, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		col_shape.disabled = false
		window = null
		if not dead:
			state = State.CHASE)


func _face(dir: Vector3, delta: float) -> void:
	if dir.length() < 0.01:
		return
	var yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, clampf(delta * 8.0, 0.0, 1.0))


# ---------------------------------------------------------------- animación

func _process(delta: float) -> void:
	if dead or visual == null:
		return
	var want_fall := 1.0 if slip_t > 0.35 else 0.0
	fall = move_toward(fall, want_fall, delta * (4.0 if want_fall > fall else 1.6))
	visual.rotation.x = -1.35 * fall
	visual.position.y = 0.18 * fall if fall > 0.0 else visual.position.y
	moan_cd -= delta
	if moan_cd <= 0.0 and special != "npc" and not waiting:
		moan_cd = randf_range(3.0, 8.0)
		var near: bool = player != null and is_instance_valid(player) and global_position.distance_to(player.global_position) < 5.0
		if party_center != null:
			Sfx.play3d("zombie_lolo_%d" % (randi() % 3), global_position + Vector3(0, 1.6, 0), -4.0, randf_range(0.9, 1.1), 30.0)
			moan_cd = randf_range(2.0, 4.0)
		elif near:
			Sfx.play3d("zombie_growl_%d" % (randi() % 4), global_position + Vector3(0, 1.6, 0), -3.0, randf_range(0.85, 1.1), 20.0)
			moan_cd = randf_range(1.5, 3.5)
		elif runner and randf() < 0.3:
			Sfx.play3d("zombie_scream_%d" % (randi() % 2), global_position + Vector3(0, 1.6, 0), -4.0, randf_range(0.9, 1.15), 40.0)
		else:
			Sfx.play3d("zombie_moan_%d" % (randi() % 6), global_position + Vector3(0, 1.6, 0), -5.0, randf_range(0.8, 1.15), 30.0)
	var moving := Vector2(velocity.x, velocity.z).length()
	attack_anim = move_toward(attack_anim, 0.0, delta * 2.2)
	if anim_player:
		if state == State.RISING:
			return
		if attack_anim > 0.6:
			return
		_play("run" if runner and _mixamo_anims.has("run") else "walk")
		anim_player.speed_scale = clampf(moving / (3.8 if runner else 1.3), 0.4, 1.6) if moving > 0.1 else 0.35
		return
	anim_t += delta * (2.2 + moving * 2.6)
	var sw := sin(anim_t)
	var amp := clampf(moving * (0.3 if runner else 0.42), 0.0, 0.8)
	var limp_l := 1.0 - limp
	leg_l.rotation.x = sw * amp * limp_l
	leg_r.rotation.x = -sw * amp
	knee_l.rotation.x = -maxf(0.0, -sw) * amp * 1.4 * limp_l - 0.08
	knee_r.rotation.x = -maxf(0.0, sw) * amp * 1.4 - 0.08
	var swipe := sin(attack_anim * PI) * 1.2
	if runner and state == State.CHASE:
		shoulder_l.rotation.x = -sw * 1.0 + swipe
		shoulder_r.rotation.x = sw * 1.0 + swipe
		elbow_l.rotation.x = 1.3
		elbow_r.rotation.x = 1.3
		spine.rotation.x = -0.35
	else:
		var reach := 1.35 if state != State.TEARING else 1.1 + sin(anim_t * 2.0) * 0.35
		shoulder_l.rotation.x = reach + sin(anim_t * 0.5) * 0.12 + swipe
		shoulder_r.rotation.x = reach - 0.1 + sin(anim_t * 0.5 + 1.0) * 0.12 + swipe
		elbow_l.rotation.x = 0.25 + swipe * 0.3
		elbow_r.rotation.x = 0.35 + swipe * 0.3
		spine.rotation.x = -0.12 - limp * 0.15
		shoulder_l.rotation.z = -0.15
		shoulder_r.rotation.z = 0.15
	spine.rotation.z = sin(anim_t * 0.5) * 0.08 + limp * 0.12
	hips.position.y = 0.95 - absf(sw) * 0.03 * clampf(moving, 0.0, 1.0) - limp * absf(sw) * 0.06
	head.rotation.z = head_tilt + sin(anim_t * 0.3) * 0.1
	head.rotation.x = 0.15 + sin(anim_t * 0.7) * 0.05
	jaw.rotation.x = 0.25 + 0.2 * absf(sin(anim_t * 1.3))


# ---------------------------------------------------------------- daño

func head_height() -> float:
	if head:
		return head.global_position.y + 0.05
	return global_position.y + 1.62


## Se queda quieto mirándote hasta que lo despiertan (wake)
func hold() -> void:
	waiting = true
	state = State.WANDER


## Deja de esperar y va a por el jugador
func wake() -> void:
	if not waiting:
		return
	waiting = false
	state = State.CHASE
	var q = get_tree().get_first_node_in_group("quest")
	if q and q.has_method("on_special_woken"):
		q.on_special_woken(self)


func take_hit(dmg: float, pos: Vector3, attacker, melee := false) -> void:
	if dead:
		return
	if waiting:
		wake()
	var headshot := not melee and pos.y > head_height() - 0.1
	health -= dmg * (HEADSHOT_MULT if headshot else 1.0)
	_blood(pos, 10)
	var killed := health <= 0.0
	if attacker:
		if killed:
			attacker.add_points(130 if melee else (100 if headshot else 60))
		else:
			attacker.add_points(10)
		attacker.hit_feedback(killed)
	if killed:
		_die(headshot)
	elif not melee:
		# retroceso al recibir el disparo
		if spine:
			var tw := create_tween()
			tw.tween_property(spine, "rotation:x", spine.rotation.x + 0.3, 0.05)


## Daño continuo (charcos, avalancha): solo da puntos si mata.
func take_damage(amount: float, attacker = null) -> void:
	if dead:
		return
	health -= amount
	if health <= 0.0:
		if attacker:
			attacker.add_points(60)
			attacker.hit_feedback(true)
		_die(false)


## Resbalón al pisar zurraspa: cae de culo y se desliza un poco.
func apply_slip(duration: float) -> void:
	if dead or slip_t > 0.0 or slip_immune > 0.0:
		return
	if state == State.RISING or state == State.CLIMBING:
		return
	slip_t = duration
	slip_total = duration
	var v := Vector3(velocity.x, 0, velocity.z)
	if v.length() < 0.3:
		v = -global_transform.basis.z * 0.5
	slip_vel = v.normalized() * clampf(v.length() * 2.5, 1.5, 4.0)
	Sfx.play3d("splat", global_position, -6.0, randf_range(1.1, 1.4))


## "Se siente sucio": va más lento y suelta una nube de peste.
func apply_dirty(duration: float) -> void:
	if dead:
		return
	dirty_t = maxf(dirty_t, duration)
	if stink == null:
		stink = CPUParticles3D.new()
		stink.amount = 14
		stink.lifetime = 1.4
		stink.local_coords = false
		stink.direction = Vector3.UP
		stink.spread = 25.0
		stink.initial_velocity_min = 0.2
		stink.initial_velocity_max = 0.5
		stink.gravity = Vector3(0, 0.2, 0)
		stink.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		stink.emission_sphere_radius = 0.35
		stink.scale_amount_min = 0.6
		stink.scale_amount_max = 1.6
		var m := SphereMesh.new()
		m.radius = 0.07
		m.height = 0.14
		m.radial_segments = 6
		m.rings = 3
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.45, 0.5, 0.15, 0.35)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.material = mat
		stink.mesh = m
		stink.position.y = 1.2
		add_child(stink)
	stink.emitting = true


## Enemigos especiales: el Panzer de L'Antica y el NPC del skatepark
func _setup_special() -> void:
	var cap: CapsuleShape3D = col_shape.shape
	if nametag != "":
		var tag := Label3D.new()
		tag.text = nametag
		tag.font_size = 48
		tag.pixel_size = 0.006
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.modulate = Color(1.0, 0.85, 0.3)
		tag.outline_size = 10
		tag.outline_modulate = Color.BLACK
		tag.no_depth_test = true
		tag.position.y = 3.3 if (special == "panzer" or special == "triger") else 2.9
		add_child(tag)
	if special == "rival":
		# el rival de Lito: un tío enorme en camiseta de tirantes
		visual.scale = Vector3(1.3, 1.3, 1.3)
		cap.radius = 0.5
		cap.height = 2.4
		col_shape.position.y = 1.2
		attack_damage = 45.0
		var shirt := StandardMaterial3D.new()
		shirt.albedo_color = Color(0.92, 0.92, 0.9)
		var parent0: Node3D = spine if spine else visual
		_boxm(parent0, Vector3(0.48, 0.5, 0.3), Vector3(0, (0.0 if spine else 1.2) + 0.3, 0), shirt)
		if head:
			var hair := StandardMaterial3D.new()
			hair.albedo_color = Color(0.05, 0.04, 0.03)
			_boxm(head, Vector3(0.24, 0.06, 0.26), Vector3(0, 0.15, 0), hair)
		return
	if special == "panzer" or special == "triger":
		visual.scale = Vector3(1.35, 1.35, 1.35)
		cap.radius = 0.5
		cap.height = 2.5
		col_shape.position.y = 1.25
		attack_damage = 90.0
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color(0.16, 0.17, 0.16)
		steel.metallic = 0.8
		steel.roughness = 0.4
		var visor := StandardMaterial3D.new()
		visor.albedo_color = Color(1.0, 0.45, 0.05)
		visor.emission_enabled = true
		visor.emission = Color(1.0, 0.4, 0.05)
		visor.emission_energy_multiplier = 3.0
		var parent: Node3D = spine if spine else visual
		var y0 := 0.0 if spine else 1.2
		_boxm(parent, Vector3(0.5, 0.55, 0.36), Vector3(0, y0 + 0.3, 0), steel)            # coraza
		_boxm(parent, Vector3(0.6, 0.15, 0.4), Vector3(0, y0 + 0.6, 0), steel)             # hombreras
		var hparent: Node3D = head if head else visual
		var hy := 0.0 if head else 1.75
		_boxm(hparent, Vector3(0.3, 0.3, 0.3), Vector3(0, hy + 0.08, 0), steel)           # casco
		_boxm(hparent, Vector3(0.22, 0.05, 0.02), Vector3(0, hy + 0.1, -0.16), visor)
		var tank := _boxm(parent, Vector3(0.36, 0.5, 0.2), Vector3(0, y0 + 0.3, 0.3), steel)
		tank.name = "mochila"
		if special == "triger":
			# Triger: su cara bajo el casco
			add_face(hparent, "triger", Vector3(0, hy + 0.02, -0.16), Vector2(0.26, 0.3), true)
			# y un ojo loco enorme y verde en el casco
			var eye_w := StandardMaterial3D.new()
			eye_w.albedo_color = Color(0.95, 0.93, 0.88)
			var eye_g := StandardMaterial3D.new()
			eye_g.albedo_color = Color(0.1, 0.9, 0.2)
			eye_g.emission_enabled = true
			eye_g.emission = Color(0.1, 0.9, 0.2)
			eye_g.emission_energy_multiplier = 2.5
			var ew := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.11
			sm.height = 0.22
			ew.mesh = sm
			ew.material_override = eye_w
			ew.position = Vector3(0.07, hy + 0.08, -0.17)
			hparent.add_child(ew)
			var ep := MeshInstance3D.new()
			var sp2 := SphereMesh.new()
			sp2.radius = 0.05
			sp2.height = 0.1
			ep.mesh = sp2
			ep.material_override = eye_g
			ep.position = Vector3(0.09, hy + 0.1, -0.26)
			hparent.add_child(ep)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.45, 0.1)
		l.light_energy = 1.2
		l.omni_range = 3.0
		l.position = Vector3(0, 2.1, -0.4)
		add_child(l)
	elif special == "npc":
		if ResourceLoader.exists(NPC_FACE) and head:
			var face := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.24, 0.28)
			face.mesh = qm
			var fm := StandardMaterial3D.new()
			fm.albedo_texture = load(NPC_FACE)
			fm.cull_mode = BaseMaterial3D.CULL_DISABLED
			face.material_override = fm
			face.position = Vector3(0, 0.06, -0.135)
			face.rotation.y = PI
			head.add_child(face)
		# gorra y sudadera roja para distinguirlo
		if head:
			var capm := StandardMaterial3D.new()
			capm.albedo_color = Color(0.1, 0.1, 0.12)
			_boxm(head, Vector3(0.24, 0.08, 0.26), Vector3(0, 0.17, 0), capm)
			_boxm(head, Vector3(0.22, 0.02, 0.12), Vector3(0, 0.14, -0.17), capm)


## Pega la foto de una cara (assets/faces/<nombre>.png) delante de una cabeza.
## zombi = verdosa, apagada y con ojeras, como un muerto.
static func add_face(parent: Node3D, who: String, pos: Vector3, size: Vector2, zombi: bool) -> MeshInstance3D:
	var path: String = FACES_DIR + who + ".webp"
	if not ResourceLoader.exists(path):
		return null
	# media esfera (algo aplastada) cuyo frente pasa por "pos": la foto se proyecta
	# de frente y se curva con el cráneo
	var r := maxf(size.x, size.y) * 0.62
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 24
	sm.rings = 12
	var fq := MeshInstance3D.new()
	fq.mesh = sm
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/face_wrap.gdshader")
	fm.set_shader_parameter("face_tex", load(path))
	fm.set_shader_parameter("size", size)
	fm.set_shader_parameter("zombi", 1.0 if zombi else 0.0)
	fq.material_override = fm
	# aplastada en Z para que no sobresalga; el frente (z = -r * 0.62) queda en pos
	fq.scale = Vector3(1.0, 1.0, 0.62)
	fq.position = pos + Vector3(0, 0, r * 0.62)
	fq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fq)
	return fq


## Sale ya de pie (sin salir del suelo)
func skip_rise() -> void:
	if visual:
		visual.position.y = 0.0
	state = State.WANDER if special == "npc" else State.CHASE


## Desaparece sin morir (sin puntos ni power-ups): la ronda lo vuelve a sacar cerca.
func despawn() -> void:
	if dead:
		return
	dead = true
	remove_from_group("zombies")
	queue_free()


## Defecación Nuclear del cañón mejorado.
func nuclear_kill(attacker = null) -> void:
	if dead:
		return
	health = 0.0
	if attacker:
		attacker.add_points(60)
	_die(false)


func _blood(pos: Vector3, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.6
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.5
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var m := SphereMesh.new()
	m.radius = 0.025
	m.height = 0.05
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.0, 0.0)
	mat.roughness = 0.3
	m.material = mat
	p.mesh = m
	get_tree().current_scene.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


func _die(headshot: bool) -> void:
	dead = true
	if special == "" or special == "rival":
		Sfx.play3d("zombie_death_%d" % (randi() % 4), global_position + Vector3(0, 1.4, 0), -4.0, randf_range(0.85, 1.15), 25.0)
	if stink:
		stink.emitting = false
	collision_layer = 0
	collision_mask = 1
	col_shape.disabled = state == State.CLIMBING
	if manager:
		manager.on_zombie_died(self)
	if headshot and head:
		_blood(head.global_position + Vector3(0, 0.1, 0), 28)
		head.visible = false
	if anim_player:
		if _mixamo_anims.has("death"):
			_play("death", 0.1)
		var tw0 := create_tween()
		tw0.tween_interval(5.0)
		tw0.tween_property(visual, "position:y", -0.8, 1.5)
		tw0.tween_callback(queue_free)
		return
	var dir := 1.0 if randf() < 0.6 else -1.0
	var tw := create_tween()
	tw.tween_property(visual, "rotation:x", deg_to_rad(86) * dir, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(visual, "position:y", 0.12, 0.55)
	tw.parallel().tween_property(shoulder_l, "rotation:x", 2.6, 0.5)
	tw.parallel().tween_property(shoulder_r, "rotation:x", 2.2, 0.5)
	tw.parallel().tween_property(knee_l, "rotation:x", -0.6, 0.4)
	tw.parallel().tween_property(leg_r, "rotation:x", 0.4, 0.4)
	tw.tween_interval(4.0)
	tw.tween_property(visual, "position:y", -0.7, 1.5)
	tw.tween_callback(queue_free)
