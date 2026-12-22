## Easter egg secundario: la Radio de las MOAB (diseño de un colega del usuario).
##
## En el tanatorio hay un botón que empieza un desafío: el portal de vuelta se
## apaga (te quedas encerrado), sale una oleada de zombies normales, una pausa y
## luego una oleada solo de Panzers. El último Panzer suelta la Radio de las MOAB;
## al ponerla en la mesa de trabajo del tanatorio queda instalada y cada jugador
## puede coger su radio. Con [B] se pide una MOAB: cuenta atrás de 10 s, cae,
## mata a todos los zombies de la ronda y se pasa a la siguiente.
## Recarga de 20 min por jugador y solo una MOAB en marcha a la vez.
extends Node

const WAVE1 := 20               # zombies normales de la primera fase
const WAVE2 := 4                # Panzers de la segunda fase
const PAUSE := 10.0
const COOLDOWN := 20.0 * 60.0
const COUNTDOWN := 10.0
const BUTTON_POS := Vector3(-10.5, 0.0, 30.5)     # en coordenadas del tanatorio
const BENCH_POS := Vector3(-1.8, 0.0, 30.5)

enum Stage { IDLE, WAVE1, PAUSE, WAVE2, RADIO_DROPPED, RADIO_CARRIED, INSTALLED }

var game
var town
var stage := Stage.IDLE
var to_spawn := 0
var alive := 0
var spawn_cd := 0.0
var pause_t := 0.0
var bench: Node3D
var button: Node3D
var radio_on_bench: Node3D
# radios por jugador: id del jugador -> segundos de recarga que quedan
var radios := {}
var moab_busy := false          # bloqueo global: una MOAB a la vez
var busy_round := 0
var countdown := -1.0
var count_label: Label
var last_beep := 0


func setup(g) -> void:
	game = g
	town = g.town
	if town.tanatorio == null:
		return
	button = ChallengeButton.new()
	button.moab = self
	town.tanatorio.add_child(button)
	button.position = BUTTON_POS
	bench = RadioBench.new()
	bench.moab = self
	town.tanatorio.add_child(bench)
	bench.position = BENCH_POS
	var cl := CanvasLayer.new()
	cl.layer = 15
	add_child(cl)
	count_label = Label.new()
	count_label.add_theme_font_size_override("font_size", 72)
	count_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.15))
	count_label.add_theme_color_override("font_outline_color", Color.BLACK)
	count_label.add_theme_constant_override("outline_size", 10)
	count_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	count_label.position = Vector2(-60, 90)
	count_label.visible = false
	cl.add_child(count_label)


# ---------------------------------------------------------------- desafío

func start_challenge() -> void:
	if stage != Stage.IDLE:
		return
	stage = Stage.WAVE1
	to_spawn = WAVE1
	alive = 0
	spawn_cd = 1.0
	game.rounds.paused = true
	_set_portal(false)
	Sfx.play("round_start", -2.0)
	Sfx.play("boss_roar", -6.0)
	game.hud.flash(Color(0.9, 0.15, 0.1))
	game.hud.announce("¡DESAFÍO DEL TANATORIO! El portal se ha apagado")
	game.hud.subtitle("", "Fase 1: acaba con todos los zombies", 4.0)


func _set_portal(on: bool) -> void:
	var p = town.tanatorio.portal
	if p == null:
		return
	if on:
		# solo vuelve a funcionar si ya estaba encendido desde el instituto
		if p.other and p.other.active:
			p._set_power(true)
	else:
		p._set_power(false)


func _process(delta: float) -> void:
	if game == null or game.player == null:
		return
	for k in radios:
		radios[k] = maxf(0.0, radios[k] - delta)
	match stage:
		Stage.WAVE1:
			spawn_cd -= delta
			if to_spawn > 0 and alive < 12 and spawn_cd <= 0.0:
				if _spawn_normal():
					to_spawn -= 1
				spawn_cd = 0.9
			if to_spawn == 0 and alive == 0:
				stage = Stage.PAUSE
				pause_t = PAUSE
				Sfx.play("round_end", -4.0)
				game.hud.announce("Fase 1 superada. Prepárate...")
		Stage.PAUSE:
			pause_t -= delta
			if pause_t <= 0.0:
				stage = Stage.WAVE2
				to_spawn = WAVE2
				spawn_cd = 0.5
				Sfx.play("boss_roar", -2.0)
				game.hud.flash(Color(1.0, 0.4, 0.1))
				game.hud.announce("Fase 2: ¡PANZERS!")
		Stage.WAVE2:
			spawn_cd -= delta
			if to_spawn > 0 and spawn_cd <= 0.0:
				if _spawn_panzer():
					to_spawn -= 1
				spawn_cd = 4.0
	_update_moab(delta)


func _tanatorio_spawn() -> Variant:
	var pp: Vector3 = game.player.global_position
	var ok := []
	for i in town.spawn_points.size():
		if town.spawn_zones[i] == "tanatorio":
			var s: Vector3 = town.spawn_points[i]
			if pp.distance_to(s) > 10.0:
				ok.append(s)
	if ok.is_empty():
		return null
	return ok[randi() % ok.size()]


func _spawn_normal() -> bool:
	var pos = _tanatorio_spawn()
	if pos == null:
		return false
	var z = load("res://scripts/zombie.gd").new()
	z.player = game.player
	z.manager = game.rounds
	z.uncounted = true
	z.max_health = game.rounds.zombie_health(maxi(game.rounds.round_num, 4))
	z.runner = randf() < 0.5
	z.speed = randf_range(3.4, 4.2) if z.runner else randf_range(1.2, 1.6)
	game.rounds.get_parent().add_child(z)
	z.global_position = pos + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
	alive += 1
	return true


func _spawn_panzer() -> bool:
	var pos = _tanatorio_spawn()
	if pos == null:
		return false
	var z = game.rounds.spawn_special("panzer", pos)
	z.uncounted = true
	z.no_drop = true
	alive += 1
	return true


func on_challenge_zombie_died(z) -> void:
	alive = maxi(alive - 1, 0)
	if stage == Stage.WAVE2 and z.special == "panzer" and to_spawn == 0 and alive == 0:
		# el último Panzer suelta la radio y se acaba el encierro
		var r := RadioPickup.new()
		r.moab = self
		game.rounds.get_parent().add_child(r)
		r.global_position = z.global_position + Vector3(0, 0.7, 0)
		stage = Stage.RADIO_DROPPED
		game.rounds.paused = false
		_set_portal(true)
		Sfx.play("victory", -4.0)
		game.hud.announce("¡EL ÚLTIMO PANZER HA SOLTADO LA RADIO DE LAS MOAB!")
		game.hud.subtitle("", "Llévala a la mesa de trabajo del tanatorio", 5.0)


func pick_radio() -> void:
	stage = Stage.RADIO_CARRIED
	Sfx.play("part_pickup", -2.0)
	game.hud.announce("Tienes la RADIO DE LAS MOAB")


func install_radio() -> void:
	stage = Stage.INSTALLED
	Sfx.play("perk_jingle", -4.0)
	radio_on_bench = RadioPickup.radio_model()
	bench.add_child(radio_on_bench)
	radio_on_bench.position = Vector3(0, 1.0, 0)
	game.hud.announce("RADIO DE LAS MOAB INSTALADA")
	game.hud.subtitle("", "Coge tu radio personal en la mesa. Pídele una MOAB con [B]", 6.0)


func take_personal_radio(player) -> void:
	var key: int = player.get_instance_id()
	if radios.has(key):
		return
	radios[key] = 0.0
	Sfx.play("part_pickup", -2.0)
	game.hud.announce("Radio de las MOAB personal: pulsa [B] para pedir una MOAB")


func has_radio(player) -> bool:
	return radios.has(player.get_instance_id())


# ---------------------------------------------------------------- MOAB

## Pide una MOAB. Devuelve el motivo si no se puede.
func request_moab(player) -> String:
	var key: int = player.get_instance_id()
	if not radios.has(key):
		return "no_radio"
	if moab_busy:
		game.hud.subtitle("RADIO", "Ya hay una MOAB en camino", 2.5)
		Sfx.play("deny", -6.0)
		return "busy"
	if radios[key] > 0.0:
		var s := int(radios[key])
		game.hud.subtitle("RADIO", "Radio recargando: %d:%02d" % [s / 60, s % 60], 2.5)
		Sfx.play("deny", -6.0)
		return "cooldown"
	radios[key] = COOLDOWN
	moab_busy = true
	busy_round = game.rounds.round_num
	countdown = COUNTDOWN
	last_beep = int(COUNTDOWN) + 1
	Sfx.play("radio_call", 0.0)
	game.hud.subtitle("RADIO", "Aquí base: MOAB autorizada. ¡A cubierto!", 4.0)
	return "ok"


func _update_moab(delta: float) -> void:
	if countdown >= 0.0:
		countdown -= delta
		var s := int(ceil(countdown))
		count_label.visible = true
		count_label.text = "MOAB  %d" % maxi(s, 0)
		if s < last_beep and s >= 0:
			last_beep = s
			Sfx.play("moab_beep", -4.0, 1.0 + (10 - s) * 0.02)
			if s == 2:
				Sfx.play("moab_whistle", 0.0)
		if countdown <= 0.0:
			countdown = -1.0
			count_label.visible = false
			_detonate()
	elif moab_busy and game.rounds.round_num > busy_round and not game.rounds.between:
		moab_busy = false        # ya ha empezado la ronda siguiente: se libera el bloqueo


func _detonate() -> void:
	Sfx.play("moab_blast", 6.0)
	game.hud.flash(Color(1.0, 0.95, 0.8))
	var p: Vector3 = game.player.global_position
	var fx = load("res://scripts/explosion_fx.gd").new()
	fx.radius = 45.0
	game.add_child(fx)
	fx.global_position = p + Vector3(30, 25, -40)
	# limpieza total de la ronda: los zombies normales mueren y se pasa de ronda
	game.rounds.to_spawn = 0
	for z in get_tree().get_nodes_in_group("zombies"):
		if not z.dead and (z.special == "" or z.uncounted):
			z.take_hit(999999.0, z.global_position + Vector3.UP, game.player)
	game.hud.announce("¡MOAB!")


# ---------------------------------------------------------------- objetos

## Botón rojo en un pedestal: empieza el desafío
class ChallengeButton extends StaticBody3D:
	var moab

	func _ready() -> void:
		add_to_group("interactables")
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color(0.35, 0.36, 0.38)
		steel.metallic = 0.7
		steel.roughness = 0.4
		var red := StandardMaterial3D.new()
		red.albedo_color = Color(0.9, 0.05, 0.03)
		red.emission_enabled = true
		red.emission = Color(1.0, 0.1, 0.05)
		red.emission_energy_multiplier = 1.5
		var stripes := StandardMaterial3D.new()
		stripes.albedo_color = Color(0.95, 0.75, 0.1)
		_b(Vector3(0.6, 1.0, 0.6), Vector3(0, 0.5, 0), steel)
		_b(Vector3(0.62, 0.08, 0.62), Vector3(0, 0.3, 0), stripes)
		_b(Vector3(0.62, 0.08, 0.62), Vector3(0, 0.7, 0), stripes)
		var cap := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.16
		cm.bottom_radius = 0.18
		cm.height = 0.1
		cap.mesh = cm
		cap.material_override = red
		cap.position = Vector3(0, 1.05, 0)
		add_child(cap)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.15, 0.1)
		l.light_energy = 1.2
		l.omni_range = 4.0
		l.position = Vector3(0, 1.4, 0)
		add_child(l)
		var lb := Label3D.new()
		lb.text = "NO TOCAR"
		lb.font_size = 40
		lb.pixel_size = 0.004
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.position = Vector3(0, 1.5, 0)
		add_child(lb)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.6, 1.1, 0.6)
		cs.shape = bs
		cs.position.y = 0.55
		add_child(cs)

	func _b(sz: Vector3, pos: Vector3, m: Material) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = m
		mi.position = pos
		add_child(mi)

	func can_interact(player) -> bool:
		return moab.stage == moab.Stage.IDLE and player.global_position.distance_to(global_position) < 2.8

	func get_prompt(_p) -> String:
		return "Pulsa [F] para empezar el desafío (te quedas encerrado)"

	func is_hold() -> bool:
		return false

	func interact(_p) -> void:
		Sfx.play("purchase", -4.0)
		moab.start_challenge()


## Mesa de trabajo del tanatorio: instalar la radio y coger la tuya
class RadioBench extends StaticBody3D:
	var moab

	func _ready() -> void:
		add_to_group("interactables")
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.4, 0.27, 0.16)
		wood.roughness = 0.8
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color(0.2, 0.2, 0.22)
		steel.metallic = 0.6
		_b(Vector3(1.8, 0.08, 0.9), Vector3(0, 0.92, 0), wood)
		for x in [-0.82, 0.82]:
			for z in [-0.38, 0.38]:
				_b(Vector3(0.07, 0.9, 0.07), Vector3(x, 0.45, z), steel)
		_b(Vector3(1.6, 0.05, 0.8), Vector3(0, 0.3, 0), wood)
		_b(Vector3(0.3, 0.12, 0.2), Vector3(-0.6, 1.02, 0.1), steel)          # tornillo de banco
		var lb := Label3D.new()
		lb.text = "MESA DE TRABAJO"
		lb.font_size = 36
		lb.pixel_size = 0.004
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.position = Vector3(0, 1.7, 0)
		add_child(lb)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.8, 1.0, 0.9)
		cs.shape = bs
		cs.position.y = 0.5
		add_child(cs)

	func _b(sz: Vector3, pos: Vector3, m: Material) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = m
		mi.position = pos
		add_child(mi)

	func can_interact(player) -> bool:
		if player.global_position.distance_to(global_position) > 2.4:
			return false
		return moab.stage == moab.Stage.RADIO_CARRIED or (moab.stage == moab.Stage.INSTALLED and not moab.has_radio(player))

	func get_prompt(_p) -> String:
		if moab.stage == moab.Stage.RADIO_CARRIED:
			return "Pulsa [F] para instalar la Radio de las MOAB"
		return "Pulsa [F] para coger tu Radio de las MOAB"

	func is_hold() -> bool:
		return false

	func interact(player) -> void:
		if moab.stage == moab.Stage.RADIO_CARRIED:
			moab.install_radio()
		elif moab.stage == moab.Stage.INSTALLED:
			moab.take_personal_radio(player)


## La radio que suelta el último Panzer
class RadioPickup extends StaticBody3D:
	var moab
	var t := 0.0
	var model: Node3D

	static func radio_model() -> Node3D:
		var n := Node3D.new()
		var olive := StandardMaterial3D.new()
		olive.albedo_color = Color(0.25, 0.28, 0.18)
		olive.roughness = 0.7
		var black := StandardMaterial3D.new()
		black.albedo_color = Color(0.05, 0.05, 0.05)
		var led := StandardMaterial3D.new()
		led.albedo_color = Color(1.0, 0.2, 0.1)
		led.emission_enabled = true
		led.emission = Color(1.0, 0.15, 0.05)
		led.emission_energy_multiplier = 2.5
		for spec in [[Vector3(0.32, 0.22, 0.14), Vector3(0, 0.11, 0), olive], [Vector3(0.26, 0.06, 0.01), Vector3(0, 0.15, 0.071), black],
				[Vector3(0.03, 0.03, 0.01), Vector3(0.1, 0.06, 0.072), led], [Vector3(0.012, 0.32, 0.012), Vector3(-0.12, 0.38, 0), black],
				[Vector3(0.08, 0.12, 0.05), Vector3(0.2, 0.12, 0.0), black]]:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = spec[0]
			mi.mesh = bm
			mi.material_override = spec[2]
			mi.position = spec[1]
			n.add_child(mi)
		return n

	func _ready() -> void:
		add_to_group("interactables")
		add_to_group("moab_radio")
		collision_layer = 0
		model = radio_model()
		add_child(model)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.3, 0.15)
		l.light_energy = 1.5
		l.omni_range = 3.0
		add_child(l)

	func _process(delta: float) -> void:
		t += delta
		model.rotation.y = t * 1.5
		model.position.y = sin(t * 2.5) * 0.08

	func can_interact(player) -> bool:
		return player.global_position.distance_to(global_position) < 2.5

	func get_prompt(_p) -> String:
		return "Pulsa [F] para coger la Radio de las MOAB"

	func is_hold() -> bool:
		return false

	func interact(_p) -> void:
		moab.pick_radio()
		queue_free()
