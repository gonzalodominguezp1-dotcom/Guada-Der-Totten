extends Node
## Easter egg final de Guada Der Totten. Tres cadenas independientes (en
## cualquier orden) y el jefe:
##  1. TRIGER: pepino en el culo → Leche de Salva (granada, [Q]) → al coche de
##     Triger (avenida, ~100 m pasado L'Antica) → Triger Panzer → ojo loco.
##  2. LITO: teléfono de la plaza → botella de vino → teléfono → pelea en la
##     plaza (si juegas con Duyu, pasas a ser Lito; si no, Lito te ayuda) →
##     Lito se va con el vino y te da la bandera del orgullo.
##  3. LA VACA: casa de Wawa (Segundo Guada) → pista del Tuto (almas) → vaca
##     patética → iglesia (almas) → vaca sagrada.
##  FINAL: puerta del Ayuntamiento con los tres objetos → patio → SALVA.

const QuestItems = preload("res://scripts/quest_items.gd")
const SoulAltar = preload("res://scripts/soul_altar.gd")
const MilkGrenade = preload("res://scripts/milk_grenade.gd")
const Ally = preload("res://scripts/ally.gd")
const BossArena = preload("res://scripts/boss_arena.gd")
const SalvaBoss = preload("res://scripts/salva_boss.gd")
const StreetProps = preload("res://scripts/street_props.gd")

const CHARACTERS := ["Duyu", "Yuintas", "Señor Peralta", "Diablo"]
const RIVAL_NAME := "EL MATÓN DE LA PLAZA"
const GRENADE_RECHARGE := 4.0

var game
var town
var player
var items := {}
var character := "Duyu"
var arena
var boss
# cadena 2 (Lito)
var lito_stage := 0          # 0 sin llamar · 1 pide vino · 2 vino listo, falta llamar · 3 ve a la pelea · 4 pelea · 5 hecho
var phone
var wine_pickup
var fight_center := Vector3.ZERO
var rival
var lito
var fight_zombies := 0
# cadena 1 (Triger)
var triger_car
var triger_awake := false
var triger_dead := false
var triger_npc                # Triger esperando junto a su Clio
var grenade_out := false
var grenade_cd := 0.0
# cadena 3 (vaca)
var altars: Array = []
var toy_pickup
# final
var door
var door_open := false
var boss_dead := false
var talk_queue: Array = []
var talk_t := 0.0


func setup(g) -> void:
	game = g
	town = g.town
	add_to_group("quest")
	player = g.player
	player.character_name = character
	_place_triger_car()
	_place_plaza()
	_place_cow()
	_place_door()
	arena = BossArena.create(town, Vector3(town.bounds.end.x + 2500.0, 0.0, town.bounds.position.y - 1500.0))
	arena.visible = false
	_refresh()
	if _show_menu():
		var cs = load("res://scripts/character_select.gd").new()
		cs.quest = self
		g.add_child(cs)
	else:
		set_character("Duyu")


## En las pruebas (-s) no sale el menú de personajes
func _show_menu() -> bool:
	var args := OS.get_cmdline_args()
	return not (args.has("-s") or args.has("--script") or DisplayServer.get_name() == "headless")


func set_character(n: String) -> void:
	character = n
	player.character_name = n
	if game.hud:
		game.hud.set_character("Jugando como: " + n.to_upper())


# ------------------------------------------------------------------ objetos

func handles(id: String) -> bool:
	return QuestItems.is_quest(id)


func has(id: String) -> bool:
	return items.get(id, false)


func give(id: String) -> void:
	items[id] = true
	if game.hud:
		game.hud.announce("¡Has conseguido %s!" % QuestItems.NAMES[id])
	Sfx.play("part_pickup", -2.0)
	if id == "vino" and lito_stage == 1:
		lito_stage = 2
		phone.ring(true)
	_refresh()


func take(id: String) -> void:
	items.erase(id)
	_refresh()


func _refresh() -> void:
	if not game.hud:
		return
	var lines := []
	var shown := false
	for id in ["leche", "ojo", "vino", "bandera", "vaca_juguete", "vaca_patetica", "vaca_sagrada"]:
		if has(id):
			if not shown:
				lines.append("OBJETOS DE MISIÓN")
				shown = true
			lines.append("· " + QuestItems.SHORT[id])
	if has("ojo") or has("bandera") or has("vaca_sagrada"):
		lines.append("")
		lines.append("PUERTA DEL AYUNTAMIENTO")
		for p in [["ojo", "Ojo loco"], ["bandera", "Bandera"], ["vaca_sagrada", "Vaca sagrada"]]:
			lines.append(("[X] " if has(p[0]) else "[  ] ") + p[1])
	game.hud.set_quest(lines)


func _process(delta: float) -> void:
	grenade_cd -= delta
	if has("leche") and not grenade_out and grenade_cd <= 0.0 and Input.is_action_just_pressed("throw_grenade") \
			and not player.dead and not player.busy():
		throw_grenade()
	# diálogos en cola
	if not talk_queue.is_empty():
		talk_t -= delta
		if talk_t <= 0.0:
			var line: Array = talk_queue.pop_front()
			game.hud.subtitle(line[0], line[1], line[2])
			talk_t = line[2] + 0.3
			if line.size() > 3 and line[3] is Callable:
				line[3].call()
	# Triger espera junto a su Clio cuando te acercas
	if triger_npc == null and not triger_dead and triger_car and game.current_level == null \
			and player.global_position.distance_to(triger_car.global_position) < 70.0:
		_spawn_triger_waiting()
	# pelea de Lito: empieza al llegar al centro de la plaza
	if lito_stage == 3 and game.current_level == null and player.global_position.distance_to(fight_center) < 9.0:
		_start_fight()


## Diálogo en cola. interrupt: corta lo que se estuviera diciendo.
func say(lines: Array, interrupt := false) -> void:
	if interrupt:
		talk_queue.clear()
		talk_t = 0.0
	for l in lines:
		talk_queue.append(l)


## Lo llama main.on_zombie_killed
func on_zombie_killed(z) -> void:
	for a in altars:
		a.on_kill(z, player)
	if lito_stage == 4 and z.get_meta("lito_fight", false):
		fight_zombies -= 1
		_check_fight_end()


func on_special_died(z) -> void:
	if z.special == "triger":
		triger_dead = true
		say([["TRIGER", "¡Mi coche... mi ojo...!", 2.5]])
	elif z.special == "rival":
		rival = null
		_check_fight_end()


# ------------------------------------------------------------------ cadena 1: Triger

## El coche de Triger: unos 100 m pasado L'Antica según se va desde el Chiqui
func _place_triger_car() -> void:
	var la: Node3D = town.landmark_nodes.get("lantica")
	var bar: Node3D = town.bar
	if la == null:
		return
	var dir := la.global_position - (bar.global_position if bar else la.global_position + Vector3.RIGHT)
	dir.y = 0.0
	dir = dir.normalized()
	var want := la.global_position + dir * 100.0
	# el punto de la avenida más cercano, pegado al bordillo
	var best := Vector2.ZERO
	var bd := 1e9
	var sdir := Vector2.RIGHT
	var width := 8.0
	for s in town.playable:
		if s["zone"] != "avenida":
			continue
		var pts: PackedVector2Array = s["points"]
		for i in pts.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(Vector2(want.x, want.z), pts[i], pts[i + 1])
			var d := q.distance_to(Vector2(want.x, want.z))
			if d < bd:
				bd = d
				best = q
				sdir = (pts[i + 1] - pts[i]).normalized()
				width = s.get("width", 8.0)
	var nrm := Vector2(-sdir.y, sdir.x)
	var spot := best + nrm * (width * 0.5 - 1.2)
	if town.is_inside_building(best + nrm * (width * 0.5 + 1.5)) == false and town.is_inside_building(best - nrm * (width * 0.5 + 1.5)):
		spot = best + nrm * (width * 0.5 - 1.2)
	elif town.is_inside_building(best + nrm * (width * 0.5 + 1.5)):
		spot = best - nrm * (width * 0.5 - 1.2)
	triger_car = TrigerCar.new()
	triger_car.quest = self
	town.nav_region.add_child(triger_car)
	triger_car.global_position = Vector3(spot.x, town.gy(spot), spot.y)
	triger_car.rotation.y = atan2(sdir.x, sdir.y)


func throw_grenade() -> void:
	take("leche")
	grenade_out = true
	var g := MilkGrenade.new()
	g.quest = self
	g.thrower = player
	game.add_child(g)
	var cam: Camera3D = player.camera
	var fwd := -cam.global_transform.basis.z
	g.global_position = cam.global_position + fwd * 0.6 + Vector3.DOWN * 0.15
	g.linear_velocity = fwd * 15.0 + Vector3.UP * 4.0 + player.velocity * 0.5
	Sfx.play("throw", 0.0)


func on_grenade_burst(pos: Vector3, hit_car: bool) -> void:
	grenade_out = false
	if hit_car and not triger_awake:
		triger_car.splattered()
		car_hit()
		return
	# fallo: la leche vuelve al bolsillo hasta que dé en el coche
	if not triger_awake or not triger_dead:
		grenade_cd = GRENADE_RECHARGE
		get_tree().create_timer(GRENADE_RECHARGE).timeout.connect(func():
			if not has("leche") and not (triger_awake and triger_dead):
				items["leche"] = true
				_refresh()
				if game.hud:
					game.hud.announce("La Leche de Salva vuelve a tu bolsillo [Q]"))


## Triger aparece de pie junto a su Clio cuando te acercas y se queda mirándote
func _spawn_triger_waiting() -> void:
	var p: Vector3 = triger_car.global_transform * Vector3(1.9, 0.2, 0.6)
	triger_npc = game.rounds.spawn_special("triger", p)
	if triger_npc:
		triger_npc.hold()


## Le has dado al coche (tiro, cuchillo o la leche): Triger va a por ti
func car_hit() -> void:
	if triger_awake or triger_dead:
		return
	if triger_npc and is_instance_valid(triger_npc) and not triger_npc.dead:
		triger_npc.wake()
	else:
		triger_npc = game.rounds.spawn_special("triger", triger_car.global_transform * Vector3(1.9, 0.2, 0.6))
		on_special_woken(triger_npc)


func on_special_woken(z) -> void:
	if z == null or z.special != "triger" or triger_awake:
		return
	triger_awake = true
	var p: Vector3 = z.global_position
	Sfx.play3d("scream", p + Vector3.UP * 2.0, 6.0, 1.0, 80.0)
	Sfx.play3d("boss_roar", p, 0.0, 1.5, 60.0)
	game.hud.flash(Color(1.0, 0.2, 0.1))
	say([["TRIGER", "¡¡NO TOQUES MI COCHE!!", 3.0]], true)


## Coche de Triger: un Clio negro con su matrícula. Si le das (disparo, cuchillo o
## la leche), Triger se enfada y va a por ti.
class TrigerCar extends StaticBody3D:
	var quest
	var stain: Node3D

	func _ready() -> void:
		add_to_group("triger_car")
		add_to_group("interactables")
		var mesh: ArrayMesh = load("res://scripts/street_props.gd")._car_mesh(4.06, 1.73, 1.45, 0.3)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(0.025, 0.025, 0.03)
		paint.metallic = 0.7
		paint.roughness = 0.18
		paint.clearcoat_enabled = true
		mi.set_surface_override_material(0, paint)
		add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.73, 1.45, 4.06)
		cs.shape = bs
		cs.position.y = 0.72
		add_child(cs)
		for z in [2.04, -2.04]:
			var plate := Label3D.new()
			plate.text = "TRIGER"
			plate.font_size = 32
			plate.pixel_size = 0.004
			plate.modulate = Color(0.05, 0.05, 0.1)
			plate.outline_size = 0
			plate.position = Vector3(0, 0.45, z + signf(z) * 0.02)
			plate.rotation.y = 0.0 if z > 0 else PI
			var bg := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.52, 0.12)
			bg.mesh = qm
			var wm := StandardMaterial3D.new()
			wm.albedo_color = Color(0.95, 0.95, 0.92)
			bg.material_override = wm
			bg.position = Vector3(0, 0.45, z + signf(z) * 0.015)
			bg.rotation.y = 0.0 if z > 0 else PI
			add_child(bg)
			add_child(plate)

	func can_interact(player) -> bool:
		return not quest.triger_awake and player.global_position.distance_to(global_position) < 6.0

	func get_prompt(_p) -> String:
		return "El Clio de Triger. Dale un golpe [F]" + (" o lánzale la Leche de Salva [Q]" if quest.has("leche") else "")

	func take_hit(_dmg: float, _pos: Vector3, _attacker, _melee := false) -> void:
		quest.car_hit()

	func is_hold() -> bool:
		return false

	func interact(_p) -> void:
		Sfx.play3d("knife", global_position + Vector3.UP, 0.0, 0.8, 20.0)
		quest.car_hit()

	## Leche por todo el coche
	func splattered() -> void:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.97, 0.97, 0.95)
		m.roughness = 0.1
		for k in 9:
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = randf_range(0.25, 0.5)
			sm.height = sm.radius * 2.0
			mi.mesh = sm
			mi.material_override = m
			mi.scale = Vector3(1, 0.12, 1)
			mi.position = Vector3(randf_range(-0.8, 0.8), 1.38 if k < 4 else 0.95, randf_range(-1.8, 1.8))
			add_child(mi)


# ------------------------------------------------------------------ cadena 2: Lito

## Teléfono, botella de vino y sitio de la pelea, todo en la Plaza Consistorial
func _place_plaza() -> void:
	var ay: Node3D = town.landmark_nodes.get("ayuntamiento")
	if ay == null:
		return
	phone = PhoneBooth.new()
	phone.quest = self
	ay.add_child(phone)
	phone.position = Vector3(-9.5, 0.0, 9.0)
	phone.rotation.y = PI * 0.5
	phone.ring(true)
	# la botella de vino, en el mostrador del bazar chino
	var bz: Node3D = town.landmark_nodes.get("bazar")
	wine_pickup = load("res://scripts/part_pickup.gd").new()
	wine_pickup.part = "vino"
	if bz:
		bz.add_child(wine_pickup)
		wine_pickup.position = Vector3(4.3, 1.08, -3.4)
	else:
		ay.add_child(wine_pickup)
		wine_pickup.position = Vector3(10.0, 0.8, 13.0)
	fight_center = ay.to_global(Vector3(0, 0, 17.0))


func on_phone() -> void:
	match lito_stage:
		0:
			lito_stage = 1 if not has("vino") else 2
			phone.ring(false)
			say([["LITO", "¿Sí? ¡Por fin alguien coge el teléfono! Soy Lito.", 3.0],
				["LITO", "Necesito una botella de vino, y rápido. En el bazar chino de la avenida seguro que tienen.", 4.0],
				["LITO", "Cuando la tengas, vuelve al teléfono.", 3.0]], true)
			if lito_stage == 2:
				phone.ring(true)
		2:
			lito_stage = 3
			phone.ring(false)
			say([["LITO", "¿La tienes? ¡Eres un crack!", 2.5],
				["LITO", "Ahora échame un cable: me quieren zurrar en el centro de la plaza. ¡Vente!", 4.0]], true)
			game.hud.announce("Ve al centro de la Plaza Consistorial")
			_marker(fight_center)


var marker: Node3D


func _marker(at: Vector3) -> void:
	marker = Node3D.new()
	game.add_child(marker)
	marker.global_position = at
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 0.6
	cm.height = 30.0
	cm.cap_top = false
	cm.cap_bottom = false
	beam.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.3, 1.0, 0.4, 0.2)
	m.disable_fog = true
	beam.material_override = m
	beam.position.y = 15.0
	marker.add_child(beam)


func _start_fight() -> void:
	lito_stage = 4
	if marker:
		marker.queue_free()
		marker = null
	take("vino")
	# Duyu no traga a Lito: si juegas con él, durante la pelea eres Lito
	if character == "Duyu":
		player.character_name = "Lito"
		game.hud.set_character("Jugando como: LITO (Duyu se niega a ayudarle)")
		say([["", "Duyu odia a Lito y se queda fuera de esta pelea: ¡ahora juegas como LITO!", 4.0],
			[RIVAL_NAME, "¿Tú otra vez, Lito? Hoy te vas calentito.", 3.0]], true)
	else:
		lito = Ally.new()
		lito.player = player
		game.add_child(lito)
		lito.global_position = fight_center + Vector3(2.0, 0.3, 0)
		say([["LITO", "¡Vamos, que estos no saben con quién se meten!", 3.0],
			[RIVAL_NAME, "¿Has traído amigos, Lito? Me da igual.", 3.0]], true)
	rival = game.rounds.spawn_special("rival", fight_center + Vector3(-6.0, 0.2, 4.0))
	rival.nametag = RIVAL_NAME
	rival.set_meta("lito_fight", true)
	fight_zombies = 0
	for k in 6:
		var a := k * TAU / 6.0
		var z = spawn_zombie(fight_center + Vector3(cos(a), 0, sin(a)) * 11.0)
		if z:
			z.set_meta("lito_fight", true)
			fight_zombies += 1
	Sfx.play("round_start", -2.0)


func _check_fight_end() -> void:
	if lito_stage != 4 or rival != null or fight_zombies > 0:
		return
	lito_stage = 5
	player.character_name = character
	set_character(character)
	var dir: Vector3 = (fight_center - player.global_position)
	if lito == null:
		lito = Ally.new()
		lito.player = player
		game.add_child(lito)
		lito.global_position = player.global_position + player.global_transform.basis.x * 2.5 + Vector3.UP * 0.3
	lito.fighting = false
	say([["LITO", "¡Toma ya! Esto me lo he ganado: el vino me lo llevo yo.", 3.5],
		["LITO", "Toma, para ti: la bandera. ¡Que ondee bien alto!", 3.0]], true)
	give("bandera")
	var leaving = lito
	lito = null
	get_tree().create_timer(6.5).timeout.connect(func():
		if is_instance_valid(leaving):
			leaving.leave(dir if dir.length() > 0.1 else Vector3.FORWARD))


## Cabina telefónica de las de antes (Telefónica)
class PhoneBooth extends StaticBody3D:
	var quest
	var ringing := false
	var ring_player: AudioStreamPlayer3D
	var lamp: OmniLight3D
	var t := 0.0

	func _ready() -> void:
		add_to_group("interactables")
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.7, 0.85, 0.9, 0.35)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var frame := StandardMaterial3D.new()
		frame.albedo_color = Color(0.85, 0.85, 0.85)
		frame.metallic = 0.5
		var green := StandardMaterial3D.new()
		green.albedo_color = Color(0.1, 0.45, 0.3)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.15, 0.15, 0.17)
		_b(Vector3(1.0, 0.12, 1.0), Vector3(0, 0.06, 0), frame)
		_b(Vector3(1.05, 0.35, 1.05), Vector3(0, 2.3, 0), green)
		for x in [-0.48, 0.48]:
			for z in [-0.48, 0.48]:
				_b(Vector3(0.05, 2.2, 0.05), Vector3(x, 1.1, z), frame)
		for side in [[Vector3(0.02, 2.0, 0.95), Vector3(-0.48, 1.1, 0)], [Vector3(0.02, 2.0, 0.95), Vector3(0.48, 1.1, 0)],
				[Vector3(0.95, 2.0, 0.02), Vector3(0, 1.1, 0.48)]]:
			_b(side[0], side[1], glass)
		_b(Vector3(0.3, 0.45, 0.15), Vector3(0, 1.35, 0.4), dark)              # aparato
		_b(Vector3(0.06, 0.22, 0.06), Vector3(0.12, 1.4, 0.32), dark)          # auricular
		var l := Label3D.new()
		l.text = "TELÉFONO"
		l.font_size = 40
		l.pixel_size = 0.004
		l.position = Vector3(0, 2.3, -0.54)
		l.rotation.y = PI
		add_child(l)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.0, 2.4, 1.0)
		cs.shape = bs
		cs.position.y = 1.2
		add_child(cs)
		# cabina de Blender (tools/blender_items.py): oculta la de cajas
		if Props.mesh("cabina"):
			for c in get_children():
				if c is MeshInstance3D or c is Label3D:
					c.visible = false
			Props.instance("cabina", self)
		lamp = OmniLight3D.new()
		lamp.light_color = Color(0.5, 1.0, 0.6)
		lamp.omni_range = 4.0
		lamp.position = Vector3(0, 2.6, 0)
		add_child(lamp)

	func _b(s: Vector3, p: Vector3, m: Material) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = s
		mi.mesh = bm
		mi.material_override = m
		mi.position = p
		add_child(mi)

	func ring(on: bool) -> void:
		ringing = on
		if on and ring_player == null and is_inside_tree():
			ring_player = Sfx.attach_loop("phone_ring", self, 0.0, 30.0)
		elif not on and ring_player:
			ring_player.queue_free()
			ring_player = null
		if not is_inside_tree():
			call_deferred("ring", on)

	func _process(delta: float) -> void:
		t += delta
		lamp.light_energy = (1.5 if fmod(t, 1.0) < 0.4 else 0.2) if ringing else 0.0

	func can_interact(player) -> bool:
		return ringing and player.global_position.distance_to(global_position) < 2.6

	func get_prompt(_p) -> String:
		return "Pulsa [F] para contestar el teléfono"

	func is_hold() -> bool:
		return false

	func interact(_p) -> void:
		Sfx.play("click" if Sfx.get_stream("click") else "purchase", -6.0)
		quest.on_phone()


# ------------------------------------------------------------------ cadena 3: la vaca

func _place_cow() -> void:
	var wawa: Node3D = town.landmark_nodes.get("casa_wawa")
	if wawa:
		toy_pickup = load("res://scripts/part_pickup.gd").new()
		toy_pickup.part = "vaca_juguete"
		wawa.add_child(toy_pickup)
		toy_pickup.position = wawa.get_meta("toy_spot", Vector3(0, 0.5, -5))
	# pista del Tuto (patio del instituto)
	if town.school_court_center != Vector3.ZERO:
		var a1 := SoulAltar.new()
		a1.quest = self
		a1.accepts = "vaca_juguete"
		a1.gives = "vaca_patetica"
		a1.needed = 12
		a1.place_name = "la pista del Tuto"
		town.nav_region.add_child(a1)
		a1.global_position = town.school_court_center
		altars.append(a1)
	# iglesia de San Juan Bautista
	var ig: Node3D = town.landmark_nodes.get("iglesia")
	if ig:
		var a2 := SoulAltar.new()
		a2.quest = self
		a2.accepts = "vaca_patetica"
		a2.gives = "vaca_sagrada"
		a2.needed = 18
		a2.place_name = "la iglesia"
		town.nav_region.add_child(a2)
		var lp: Vector3 = ig.get_meta("altar_spot", Vector3(3.5, 0, 7))
		var w: Vector3 = ig.to_global(lp)
		a2.global_position = Vector3(w.x, town.gy(Vector2(w.x, w.z)), w.z)
		altars.append(a2)


func spawn_zombie(pos: Vector3):
	var Z = load("res://scripts/zombie.gd")
	var z = Z.new()
	z.player = player
	z.manager = game.rounds
	game.add_child(z)
	game.rounds.alive += 1
	z.global_position = pos
	return z


# ------------------------------------------------------------------ final: Ayuntamiento y Salva

func _place_door() -> void:
	var ay: Node3D = town.landmark_nodes.get("ayuntamiento")
	if ay == null:
		return
	door = AytoDoor.new()
	door.quest = self
	ay.add_child(door)
	door.position = Vector3(0, 0, 0.15)


func open_door() -> void:
	take("ojo")
	take("bandera")
	take("vaca_sagrada")
	door_open = true
	door.open()
	game.hud.flash(Color(1.0, 0.9, 0.6))
	game.hud.announce("¡LA PUERTA DEL AYUNTAMIENTO SE HA ABIERTO!")
	Sfx.play("door_open", 2.0, 0.7)


## Cruzar la puerta: al patio del Ayuntamiento, y cae Salva
func enter_arena() -> void:
	if boss_dead:
		return
	game.hud.flash(Color(0, 0, 0))
	player.global_position = arena.to_global(arena.entry)
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0
	town.open_zone("salva")
	if boss == null:
		boss = SalvaBoss.new()
		boss.quest = self
		boss.player = player
		boss.arena = arena
		arena.add_child(boss)
		boss.position = Vector3(0, 0, -6)
		boss.start_intro()
		player.riding_bus = true   # quieto mirando la entrada
		get_tree().create_timer(4.2).timeout.connect(func(): player.riding_bus = false)


func on_boss_ready() -> void:
	game.hud.announce("¡DERROTA A SALVA! Dispara al OMBLIGO")


func boss_adds(n: int) -> void:
	for k in n:
		var a := randf() * TAU
		spawn_zombie(arena.to_global(Vector3(cos(a) * 24.0, 0.2, sin(a) * 24.0)))


func boss_panzer() -> void:
	var a := randf() * TAU
	var pz = game.rounds.spawn_special("panzer", arena.to_global(Vector3(cos(a) * 20.0, 0.2, sin(a) * 20.0)))
	pz.no_drop = true


func on_boss_dead() -> void:
	boss_dead = true
	town.open_zones.erase("salva")
	for z in get_tree().get_nodes_in_group("zombies"):
		if not z.dead and arena.contains(z.global_position):
			z.despawn()
	Sfx.play("victory", 0.0)
	game.hud.set_boss("", 0.0, false)
	game.hud.flash(Color(1.0, 0.95, 0.7))
	game.hud.announce("¡HAS DERROTADO A SALVA!")
	say([["", "EASTER EGG COMPLETADO — GUADA DER TOTTEN", 5.0],
		["", "Ojo loco, bandera y vaca sagrada... Guadalix está a salvo (por ahora).", 5.0]], true)
	var ay: Node3D = town.landmark_nodes.get("ayuntamiento")
	arena.open_exit(ay.to_global(Vector3(0, 0.3, 5.0)) if ay else town.player_start)


## Puerta del Ayuntamiento: sellada hasta tener el ojo, la bandera y la vaca
class AytoDoor extends Node3D:
	var quest
	var leaves: Array = []
	var slots: Array = []
	var area: Area3D
	var blocker: StaticBody3D

	func _ready() -> void:
		add_to_group("interactables")
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.3, 0.17, 0.08)
		wood.roughness = 0.7
		var iron := StandardMaterial3D.new()
		iron.albedo_color = Color(0.1, 0.1, 0.1)
		iron.metallic = 0.7
		for side in [-1.0, 1.0]:
			var hinge := Node3D.new()
			hinge.position = Vector3(side * 1.3, 0, 0)
			add_child(hinge)
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.3, 3.3, 0.14)
			mi.mesh = bm
			mi.material_override = wood
			mi.position = Vector3(-side * 0.65, 1.65, 0)
			hinge.add_child(mi)
			var knob := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.06
			sm.height = 0.12
			knob.mesh = sm
			knob.material_override = iron
			knob.position = Vector3(-side * 1.15, 1.5, 0.1)
			hinge.add_child(knob)
			leaves.append(hinge)
		# tres huecos para los objetos encima de la puerta
		var stone := StandardMaterial3D.new()
		stone.albedo_color = Color(0.45, 0.43, 0.4)
		for k in 3:
			var slot := Node3D.new()
			slot.position = Vector3((k - 1) * 0.9, 3.75, 0.25)
			add_child(slot)
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.7, 0.08, 0.4)
			mi.mesh = bm
			mi.material_override = stone
			slot.add_child(mi)
			slots.append(slot)
		blocker = StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.6, 3.3, 0.4)
		cs.shape = bs
		cs.position.y = 1.65
		blocker.add_child(cs)
		add_child(blocker)

	func can_interact(player) -> bool:
		return not quest.door_open and player.global_position.distance_to(global_position) < 3.5

	func get_prompt(_p) -> String:
		var missing := []
		for p in [["ojo", "el ojo loco de Triger"], ["bandera", "la bandera del orgullo"], ["vaca_sagrada", "la vaca sagrada"]]:
			if not quest.has(p[0]):
				missing.append(p[1])
		if missing.is_empty():
			return "Mantén [F] para colocar el ojo, la bandera y la vaca"
		return "La puerta está sellada. Falta: " + ", ".join(missing)

	func is_hold() -> bool:
		return false

	func interact(_p) -> void:
		if quest.has("ojo") and quest.has("bandera") and quest.has("vaca_sagrada"):
			quest.open_door()
		else:
			Sfx.play("deny", -4.0)

	func open() -> void:
		var ids := ["ojo", "bandera", "vaca_sagrada"]
		for k in 3:
			var m = load("res://scripts/quest_items.gd").model(ids[k])
			var s := 0.6 if ids[k] == "vaca_sagrada" else (0.5 if ids[k] == "bandera" else 1.5)
			m.scale = Vector3(s, s, s)
			m.position.y = 0.05
			slots[k].add_child(m)
		for i in leaves.size():
			var side := -1.0 if i == 0 else 1.0
			leaves[i].create_tween().tween_property(leaves[i], "rotation:y", side * 1.6, 1.5).set_delay(0.8)
		blocker.queue_free()
		# luz y paso al patio
		var glow := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.6, 3.3)
		glow.mesh = qm
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.albedo_color = Color(1.0, 0.75, 0.35, 0.8)
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.material_override = gm
		glow.position = Vector3(0, 1.65, -0.2)
		add_child(glow)
		area = Area3D.new()
		area.collision_layer = 0
		area.collision_mask = 2
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.4, 3.0, 0.8)
		cs.shape = bs
		cs.position = Vector3(0, 1.5, -0.4)
		area.add_child(cs)
		add_child(area)
		area.body_entered.connect(func(b):
			if b.is_in_group("player"):
				quest.enter_arena())
