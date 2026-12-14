extends CharacterBody3D
## SALVA, jefe final: zombi gigante en calzoncillos de corazones. Cae del cielo,
## lanza chorros y cartones de "Leche de Salva" (charcos que frenan), pega
## pisotones y culetazos, y llama a zombies y Panzers. Solo le hace daño lo que
## le da en el ombligo (la diana que le brilla en la barriga).

const MAX_HEALTH := 22000.0
const NAVEL := Vector3(0, 3.9, -1.5)
const NAVEL_RADIUS := 0.9
const SPEED := 2.6

enum State { INTRO, CHASE, STOMP, SLAM, THROW, DEAD }

var quest
var player
var arena
var health := MAX_HEALTH
var state := State.INTRO
var state_t := 0.0
var stomp_cd := 3.0
var slam_cd := 9.0
var throw_cd := 4.0
var adds_cd := 14.0
var panzers_done := 0
var walk_t := 0.0
var hint_cd := 0.0
var slam_from := Vector3.ZERO
var slam_to := Vector3.ZERO
var telegraph: MeshInstance3D
var visual: Node3D
var legs: Array = []
var arms: Array = []
var navel_mat: StandardMaterial3D
var navel_light: OmniLight3D
var intro_y := 60.0


func _ready() -> void:
	add_to_group("boss")
	collision_layer = 4
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.7
	cap.height = 7.4
	cs.shape = cap
	cs.position.y = 3.7
	add_child(cs)
	_build()
	telegraph = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 5.0
	cm.bottom_radius = 5.0
	cm.height = 0.05
	telegraph.mesh = cm
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.albedo_color = Color(1.0, 0.1, 0.05, 0.35)
	telegraph.material_override = tm
	telegraph.visible = false
	telegraph.top_level = true
	add_child(telegraph)


func _m(c: Color, rough := 0.7, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m


func _box(p: Node3D, s: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	p.add_child(mi)
	return mi


func _sph(p: Node3D, r: float, pos: Vector3, m: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	mi.scale = sc
	p.add_child(mi)
	return mi


## Zombi gigante (~7,5 m). Mira hacia -Z.
func _build() -> void:
	visual = Node3D.new()
	add_child(visual)
	var skin := _m(Color(0.62, 0.68, 0.55), 0.8)
	var rot := _m(Color(0.42, 0.45, 0.35), 0.9)
	var boxer := _m(Color(0.85, 0.08, 0.12), 0.7)
	var heart := _m(Color(1.0, 0.55, 0.75), 0.6)
	# piernas (pivotan en la cadera)
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.75, 3.0, 0)
		visual.add_child(leg)
		_box(leg, Vector3(0.95, 3.0, 1.0), Vector3(0, -1.5, 0), skin)
		_box(leg, Vector3(1.1, 0.4, 1.5), Vector3(0, -2.85, -0.2), rot)
		legs.append(leg)
	# calzoncillos de corazones
	_box(visual, Vector3(2.7, 1.1, 1.9), Vector3(0, 3.05, 0), boxer)
	for p in [Vector3(-0.8, 3.1, -0.96), Vector3(0.3, 2.85, -0.96), Vector3(0.9, 3.3, -0.96), Vector3(-0.2, 3.35, -0.96),
			Vector3(-0.9, 3.05, 0.96), Vector3(0.6, 3.0, 0.96), Vector3(1.36, 3.1, 0.3), Vector3(-1.36, 3.0, -0.2)]:
		var hm := Node3D.new()
		hm.position = p
		visual.add_child(hm)
		_sph(hm, 0.13, Vector3(-0.09, 0.05, 0), heart, Vector3(1, 1, 0.4))
		_sph(hm, 0.13, Vector3(0.09, 0.05, 0), heart, Vector3(1, 1, 0.4))
		var tip := _box(hm, Vector3(0.18, 0.18, 0.08), Vector3(0, -0.07, 0), heart)
		tip.rotation.z = PI * 0.25
	_box(visual, Vector3(2.75, 0.2, 1.95), Vector3(0, 3.6, 0), _m(Color(0.95, 0.95, 0.95), 0.6))   # goma
	# barriga y torso
	_sph(visual, 1.6, Vector3(0, 4.3, -0.1), skin, Vector3(1.05, 1.0, 0.95))
	_box(visual, Vector3(2.8, 1.6, 1.8), Vector3(0, 5.4, 0.1), skin)
	for p in [Vector3(-0.6, 4.8, -1.35), Vector3(0.7, 4.4, -1.4), Vector3(-0.3, 3.9, 1.2)]:
		_sph(visual, 0.3, p, rot, Vector3(1, 0.6, 0.3))
	# el ombligo: diana que brilla
	navel_mat = _m(Color(1.0, 0.85, 0.2), 0.3, 2.0)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.22
	tm.outer_radius = 0.34
	ring.mesh = tm
	ring.material_override = navel_mat
	ring.position = NAVEL + Vector3(0, 0, -0.02)
	ring.rotation.x = PI * 0.5
	visual.add_child(ring)
	_sph(visual, 0.16, NAVEL, _m(Color(0.25, 0.08, 0.05), 0.5))
	navel_light = OmniLight3D.new()
	navel_light.light_color = Color(1.0, 0.8, 0.3)
	navel_light.light_energy = 1.5
	navel_light.omni_range = 3.0
	navel_light.position = NAVEL + Vector3(0, 0, -0.5)
	visual.add_child(navel_light)
	# brazos (pivotan en el hombro)
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 1.75, 5.9, 0)
		visual.add_child(arm)
		_box(arm, Vector3(0.75, 2.9, 0.8), Vector3(side * 0.15, -1.4, 0), skin)
		_box(arm, Vector3(0.85, 0.7, 0.9), Vector3(side * 0.15, -3.0, -0.1), rot)
		arms.append(arm)
	# cabeza: calva, ojos que brillan y boca abierta
	var head := Node3D.new()
	head.position = Vector3(0, 6.75, 0)
	visual.add_child(head)
	_box(head, Vector3(1.4, 1.5, 1.4), Vector3.ZERO, skin)
	# su cara (foto) y los ojos que le brillan
	var fq = load("res://scripts/zombie.gd").add_face(head, "salva", Vector3(0, 0.0, -0.71), Vector2(1.3, 1.5), true)
	if fq == null:
		for x in [-0.33, 0.33]:
			_sph(head, 0.17, Vector3(x, 0.2, -0.68), _m(Color(1.0, 0.9, 0.3), 0.3, 3.0))
		_box(head, Vector3(0.7, 0.32, 0.1), Vector3(0, -0.35, -0.7), _m(Color(0.15, 0.02, 0.02), 0.5))
	else:
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.75, 0.3)
		glow.light_energy = 1.2
		glow.omni_range = 3.0
		glow.position = Vector3(0, 0.2, -1.4)
		head.add_child(glow)
	var tag := Label3D.new()
	tag.text = "SALVA"
	tag.font_size = 96
	tag.pixel_size = 0.012
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color(1.0, 0.3, 0.3)
	tag.outline_size = 14
	tag.outline_modulate = Color.BLACK
	tag.position.y = 8.6
	add_child(tag)


func navel_world() -> Vector3:
	return global_transform * NAVEL


# ------------------------------------------------------------------ entrada

func start_intro() -> void:
	state = State.INTRO
	state_t = 0.0
	visual.position.y = intro_y
	Sfx.play("whistle_fall", 0.0)


func _intro(delta: float) -> void:
	state_t += delta
	var k := clampf(state_t / 1.8, 0.0, 1.0)
	visual.position.y = intro_y * (1.0 - k * k)
	if k >= 1.0 and state_t < 1.8 + delta * 1.5:
		visual.position.y = 0.0
		Sfx.play("stomp", 6.0, 0.7)
		_dust(global_position, 8.0)
		if player and player.hud:
			player.hud.flash(Color(1, 1, 1))
	if state_t > 2.4 and state_t - delta <= 2.4:
		Sfx.play("boss_roar", 4.0)
		if player and player.hud:
			player.hud.subtitle("SALVA", "¡¿QUIÉN SE HA BEBIDO MI LECHE?!", 3.5)
	if state_t > 4.2:
		state = State.CHASE
		state_t = 0.0
		if quest:
			quest.on_boss_ready()


# ------------------------------------------------------------------ IA

func _physics_process(delta: float) -> void:
	if not is_on_floor() and state != State.SLAM:
		velocity.y -= 25.0 * delta
	else:
		velocity.y = 0.0
	hint_cd -= delta
	navel_mat.emission_energy_multiplier = 1.5 + sin(Time.get_ticks_msec() * 0.008) * 1.0
	match state:
		State.INTRO:
			_intro(delta)
			velocity.x = 0
			velocity.z = 0
		State.DEAD:
			velocity = Vector3.ZERO
			return
		State.CHASE:
			_chase(delta)
		State.STOMP:
			_stomp(delta)
		State.SLAM:
			_slam(delta)
		State.THROW:
			_throw(delta)
	if state != State.SLAM:
		move_and_slide()
	if quest and player and player.hud:
		player.hud.set_boss("SALVA", health / MAX_HEALTH, true)


func _face_player(delta: float) -> Vector3:
	var to: Vector3 = player.global_position - global_position
	to.y = 0.0
	if to.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), delta * 3.0)
	return to


func _chase(delta: float) -> void:
	stomp_cd -= delta
	slam_cd -= delta
	throw_cd -= delta
	adds_cd -= delta
	var to := _face_player(delta)
	var dist := to.length()
	if dist > 5.0:
		var dir := to.normalized()
		velocity.x = dir.x * SPEED
		velocity.z = dir.z * SPEED
		walk_t += delta * 3.0
	else:
		velocity.x = 0
		velocity.z = 0
	for i in legs.size():
		legs[i].rotation.x = sin(walk_t + i * PI) * 0.35
		arms[i].rotation.x = -sin(walk_t + i * PI) * 0.3
	if adds_cd <= 0.0:
		adds_cd = 18.0
		if quest:
			quest.boss_adds(4)
	if dist < 7.0 and stomp_cd <= 0.0:
		_enter(State.STOMP)
	elif dist > 9.0 and dist < 28.0 and slam_cd <= 0.0:
		_enter(State.SLAM)
	elif dist > 6.0 and throw_cd <= 0.0:
		_enter(State.THROW)


func _enter(s: State) -> void:
	state = s
	state_t = 0.0
	velocity.x = 0
	velocity.z = 0
	if s == State.SLAM:
		slam_from = global_position
		slam_to = player.global_position
		slam_to.y = global_position.y
		telegraph.visible = true
		telegraph.global_position = slam_to + Vector3.UP * 0.05
		Sfx.play3d("boss_roar", global_position + Vector3.UP * 5.0, 0.0, 1.3, 80.0)


## Pisotón: levanta la pierna y golpea; onda de choque de 7 m
func _stomp(delta: float) -> void:
	state_t += delta
	_face_player(delta)
	legs[0].rotation.x = -clampf(state_t / 0.8, 0.0, 1.0) * 0.9 if state_t < 0.8 else 0.0
	if state_t >= 0.8 and state_t - delta < 0.8:
		Sfx.play3d("stomp", global_position, 6.0, 1.0, 80.0)
		_dust(global_position, 7.0)
		if player.global_position.distance_to(global_position) < 7.0 and player.is_on_floor():
			player.take_damage(55.0)
	if state_t > 1.4:
		stomp_cd = 4.0
		state = State.CHASE


## Culetazo: salta y cae de culo donde estabas (círculo rojo de aviso)
func _slam(delta: float) -> void:
	state_t += delta
	var dur := 1.5
	var k := clampf(state_t / dur, 0.0, 1.0)
	var p := slam_from.lerp(slam_to, k)
	p.y = slam_from.y + sin(k * PI) * 9.0
	global_position = p
	visual.rotation.x = k * 0.6
	if k >= 1.0:
		visual.rotation.x = 0.0
		telegraph.visible = false
		Sfx.play3d("stomp", global_position, 8.0, 0.6, 90.0)
		_dust(global_position, 9.0)
		if player.hud:
			player.hud.flash(Color(1, 0.9, 0.8))
		if player.global_position.distance_to(global_position) < 5.0:
			player.take_damage(85.0)
		slam_cd = 11.0
		state = State.CHASE


## Lanza un cartón de Leche de Salva en parábola hacia el jugador
func _throw(delta: float) -> void:
	state_t += delta
	_face_player(delta)
	arms[1].rotation.x = -clampf(state_t / 0.6, 0.0, 1.0) * 2.4
	if state_t >= 0.6 and state_t - delta < 0.6:
		var milk := MilkShot.new()
		milk.boss = self
		get_parent().add_child(milk)
		milk.launch(global_transform * Vector3(1.9, 6.5, -0.5), player.global_position + player.velocity * 0.6)
		Sfx.play3d("throw", global_position + Vector3.UP * 6.0, 2.0)
	if state_t > 1.1:
		arms[1].rotation.x = 0.0
		throw_cd = 4.5
		state = State.CHASE


# ------------------------------------------------------------------ daño

func take_hit(dmg: float, pos: Vector3, attacker, _melee := false) -> void:
	if state == State.DEAD or state == State.INTRO:
		return
	if pos.distance_to(navel_world()) > NAVEL_RADIUS:
		if attacker and attacker.get("hud") and hint_cd <= 0.0:
			hint_cd = 4.0
			attacker.hud.announce("¡No le hace nada! Dale en el OMBLIGO")
		return
	health -= dmg
	navel_light.light_energy = 6.0
	create_tween().tween_property(navel_light, "light_energy", 1.5, 0.2)
	if attacker:
		attacker.add_points(10)
		attacker.hit_feedback(health <= 0.0)
	if health <= MAX_HEALTH * 0.66 and panzers_done == 0 or health <= MAX_HEALTH * 0.33 and panzers_done == 1:
		panzers_done += 1
		if quest:
			quest.boss_panzer()
			player.hud.subtitle("SALVA", "¡A MÍ, MIS PANZERS!" if panzers_done == 1 else "¡QUE NO ME TOQUÉIS LA BARRIGA!", 3.0)
	if health <= 0.0:
		_die()


func apply_slip(_d: float) -> void:
	pass


func apply_dirty(_d: float) -> void:
	pass


func _die() -> void:
	state = State.DEAD
	health = 0.0
	telegraph.visible = false
	Sfx.play("boss_roar", 6.0, 0.7)
	var tw := create_tween()
	tw.tween_property(visual, "rotation:x", PI * 0.48, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		Sfx.play3d("stomp", global_position, 10.0, 0.5, 120.0)
		_dust(global_position + transform.basis.z * 4.0, 10.0))
	if quest:
		quest.on_boss_dead()


func _dust(at: Vector3, r: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 70
	p.lifetime = 1.4
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = r * 0.6
	p.initial_velocity_max = r * 1.2
	p.gravity = Vector3(0, -6, 0)
	p.damping_min = 3.0
	p.damping_max = 5.0
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.5, 0.45, 0.6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = m
	p.mesh = sm
	get_parent().add_child(p)
	p.global_position = at + Vector3.UP * 0.3
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


## Cartón / chorro de leche del jefe: vuela en parábola y deja un charco que frena
class MilkShot extends Node3D:
	var boss
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var t := 0.0
	var dur := 1.2

	func launch(from: Vector3, to: Vector3) -> void:
		a = from
		b = to
		global_position = a
		var m = load("res://scripts/quest_items.gd").model("leche")
		m.scale = Vector3(6, 6, 6)
		add_child(m)

	func _process(delta: float) -> void:
		t += delta
		var k := clampf(t / dur, 0.0, 1.0)
		var p := a.lerp(b, k)
		p.y += sin(k * PI) * 6.0
		global_position = p
		rotation.x += delta * 8.0
		if k >= 1.0:
			_land()

	func _land() -> void:
		Sfx.play3d("splash", b, 4.0, 0.8)
		var pl = boss.player
		if pl and pl.global_position.distance_to(b) < 2.6:
			pl.take_damage(30.0)
		var pd := MilkPuddle.new()
		get_parent().add_child(pd)
		pd.global_position = b + Vector3.UP * 0.03
		queue_free()


## Charco de leche: mientras lo pisas vas más lento
class MilkPuddle extends Area3D:
	var life := 9.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 2.4
		cyl.height = 1.0
		cs.shape = cyl
		add_child(cs)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.4
		cm.bottom_radius = 2.4
		cm.height = 0.02
		mi.mesh = cm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.96, 0.96, 0.94)
		m.roughness = 0.1
		mi.material_override = m
		add_child(mi)

	func _physics_process(delta: float) -> void:
		life -= delta
		for b in get_overlapping_bodies():
			if b.is_in_group("player"):
				b.slow_t = 0.3
		if life <= 0.0:
			queue_free()
