extends Node
## Rondas al estilo World at War / Black Ops: cada ronda hay más zombies,
## con más vida y, a partir de la ronda 3, algunos corren.
## Los zombies aparecen junto a las ventanas del bar mientras la calle
## está cerrada; al abrir una puerta también salen por las calles.

const ZombieScript = preload("res://scripts/zombie.gd")
const PowerUp = preload("res://scripts/powerup.gd")
const MAX_ALIVE := 24
const MAX_DROPS := 4

var player
var town
var hud
var game
var round_num := 0
var to_spawn := 0
var alive := 0
var spawn_cd := 0.0
var between := true
var drops_this_round := 0
var respawn_cd := 1.0
const FAR_RESPAWN := 70.0     # más lejos de esto, reaparece cerca del jugador
const STUCK_RESPAWN := 6.0    # segundos sin avanzar


func setup(p, t, h, g = null) -> void:
	player = p
	town = t
	hud = h
	game = g


func start() -> void:
	_next_round()


static func zombie_count(r: int) -> int:
	var early := [6, 8, 13, 18]
	if r <= early.size():
		return early[r - 1]
	return int(24.0 + (r - 5) * 3.5 + 0.08 * r * r)


static func zombie_health(r: int) -> float:
	if r < 10:
		return 150.0 + 100.0 * (r - 1)
	return 950.0 * pow(1.1, r - 9)


func _next_round() -> void:
	between = true
	if round_num > 0:
		Sfx.play("round_end", -4.0)
	round_num += 1
	to_spawn = zombie_count(round_num)
	drops_this_round = 0
	if hud:
		hud.show_round(round_num)
	await get_tree().create_timer(2.5 if round_num == 1 else 8.0).timeout
	if not is_inside_tree():
		return
	Sfx.play("round_start", -6.0)
	await get_tree().create_timer(1.5).timeout
	if not is_inside_tree():
		return
	between = false
	spawn_cd = 0.0


var paused := false          # desafío del tanatorio: la ronda normal se para


func _process(delta: float) -> void:
	if between or paused or player == null or player.dead:
		return
	spawn_cd -= delta
	respawn_cd -= delta
	if respawn_cd <= 0.0:
		respawn_cd = 1.0
		_respawn_lost()
	if to_spawn > 0 and alive < MAX_ALIVE and spawn_cd <= 0.0:
		if _spawn():
			to_spawn -= 1
		spawn_cd = maxf(0.4, 2.2 - round_num * 0.12)
	if to_spawn == 0 and alive == 0:
		_next_round()


func _pick_spawn() -> Variant:
	var pp: Vector3 = player.global_position
	var window_spots: Array = []
	if town.bar:
		for s in town.bar.window_spawners:
			if pp.distance_to(s["pos"]) > 2.5:
				window_spots.append(s)
	var street_spots: Array = []
	for i in town.spawn_points.size():
		var s: Vector3 = town.spawn_points[i]
		if not town.zone_open(town.spawn_zones[i]):
			continue
		var d := pp.distance_to(s)
		if d > 16.0 and d < 50.0:
			street_spots.append({"pos": s, "barricade": null})
	var inside: bool = town.bar != null and town.bar.is_inside_interior(pp)
	var use_window := not window_spots.is_empty() and (street_spots.is_empty() or (inside and randf() < 0.7))
	if use_window:
		return window_spots[randi() % window_spots.size()]
	if not street_spots.is_empty():
		return street_spots[randi() % street_spots.size()]
	# sin bar (pueblo de prueba): cualquier punto razonable
	var ok: Array = []
	for i in town.spawn_points.size():
		var s: Vector3 = town.spawn_points[i]
		if town.zone_open(town.spawn_zones[i]) and pp.distance_to(s) > 12.0:
			ok.append({"pos": s, "barricade": null})
	if ok.is_empty():
		return null
	return ok[randi() % ok.size()]


func _spawn() -> bool:
	var spot = _pick_spawn()
	if spot == null:
		return false
	var z := ZombieScript.new()
	z.player = player
	z.manager = self
	z.window = spot["barricade"]
	z.max_health = zombie_health(round_num)
	var runner_chance := clampf((round_num - 2) * 0.18, 0.0, 0.9)
	z.runner = randf() < runner_chance
	z.speed = randf_range(3.4, 4.3) if z.runner else randf_range(1.1, 1.6)
	get_parent().add_child(z)
	z.global_position = spot["pos"] + Vector3(randf_range(-0.6, 0.6), 0.0, randf_range(-0.6, 0.6))
	alive += 1
	return true


func on_zombie_died(z) -> void:
	if game and game.has_method("on_zombie_killed"):
		game.on_zombie_killed(z)
	if z.uncounted:
		if game and game.get("moab") and game.moab:
			game.moab.on_challenge_zombie_died(z)
		return
	if z.special != "":
		# los especiales no cuentan en la ronda; sueltan su pieza
		var part: String = {"panzer": "tele", "npc": "calzoncillo", "triger": "ojo"}.get(z.special, "")
		if (z.special == "npc" and z.stripped) or z.no_drop:
			part = ""
		if game and game.get("quest") and game.quest:
			game.quest.on_special_died(z)
		if part != "":
			var pp = load("res://scripts/part_pickup.gd").new()
			pp.part = part
			get_parent().add_child(pp)
			pp.global_position = Vector3(z.global_position.x, z.global_position.y + 0.6, z.global_position.z)
			if hud:
				hud.announce("¡%s ha soltado algo!" % {"panzer": "EL PANZER", "npc": "EL COLEGA", "triger": "TRIGER"}.get(z.special, "ALGUIEN"))
		return
	alive = maxi(alive - 1, 0)
	var last := to_spawn == 0 and alive == 0
	if not last and drops_this_round < MAX_DROPS and randf() < 0.035:
		drops_this_round += 1
		var types := ["max_ammo", "insta_kill", "double_points", "nuke"]
		var pu := PowerUp.new()
		pu.kind = types[randi() % types.size()]
		pu.game = game
		get_parent().add_child(pu)
		pu.global_position = Vector3(z.global_position.x, 1.0, z.global_position.z)


## Zombies perdidos (muy lejos, atascados o caídos del mapa): desaparecen y
## vuelven a la cola de la ronda para salir otra vez cerca del jugador.
func _respawn_lost() -> void:
	if player.dead:
		return
	var pp: Vector3 = player.global_position
	for z in get_tree().get_nodes_in_group("zombies"):
		if z.dead or z.special != "" or z.state == z.State.RISING or z.state == z.State.CLIMBING:
			continue
		var d: float = z.global_position.distance_to(pp)
		var lost: bool = d > FAR_RESPAWN or z.global_position.y < -5.0 \
			or (z.stuck_t >= STUCK_RESPAWN and d > 8.0) or (z.stuck_t >= 14.0)
		if lost:
			z.despawn()
			alive = maxi(alive - 1, 0)
			to_spawn += 1


## Enemigos especiales (no cuentan en la ronda): "panzer" o "npc"
func spawn_special(kind: String, pos: Vector3):
	var z := ZombieScript.new()
	z.special = kind
	z.player = player
	z.manager = self
	if kind == "panzer" or kind == "triger":
		z.max_health = 6000.0 + 900.0 * round_num
		z.speed = 1.6 if kind == "panzer" else 2.2
		if kind == "triger":
			z.nametag = "TRIGER"
	elif kind == "rival":
		z.max_health = 5000.0
		z.speed = 3.6
		z.runner = true
	else:
		z.max_health = 2500.0
		z.speed = 3.4
		z.runner = true
	get_parent().add_child(z)
	z.global_position = pos
	if kind == "npc" or kind == "rival" or kind == "triger":
		z.skip_rise()
	return z


## Tras cruzar un portal: los zombies que se quedaron al otro lado reaparecen
## cerca del jugador (si no, la ronda se quedaría atascada).
func relocate_zombies() -> void:
	for z in get_tree().get_nodes_in_group("zombies"):
		if z.dead or z.special != "" or z.global_position.distance_to(player.global_position) < 150.0:
			continue
		var spot = _pick_spawn()
		if spot == null or spot["barricade"] != null:
			continue
		z.global_position = spot["pos"] + Vector3(randf_range(-0.6, 0.6), 0.0, randf_range(-0.6, 0.6))
		z.velocity = Vector3.ZERO
		z.window = null
		if z.state != z.State.RISING:
			z.state = z.State.CHASE


func kill_all() -> int:
	var n := 0
	for z in get_tree().get_nodes_in_group("zombies"):
		if not z.dead:
			z.take_hit(999999.0, z.global_position + Vector3(0, 1.0, 0), null)
			n += 1
	return n
