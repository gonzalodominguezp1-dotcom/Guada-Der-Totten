extends SceneTree
## Easter egg final completo (Triger, Lito, la vaca, puerta y Salva):
##   godot --headless --path . -s tests/quest_test.gd --fixed-fps 60
var main
var q
var p
var fails := 0


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	_run()


func check(ok: bool, what: String) -> void:
	print(("OK    " if ok else "FALLO ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _put(pos: Vector3, look: Vector3) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	var d := look - pos
	p.rotation.y = atan2(-d.x, -d.z)
	p.head.rotation.x = atan2(d.y - 1.6, Vector2(d.x, d.z).length())


func _kill_near(center: Vector3, n: int, r := 4.0) -> void:
	var Z = load("res://scripts/zombie.gd")
	for k in n:
		var z = Z.new()
		z.player = p
		z.manager = main.rounds
		main.add_child(z)
		main.rounds.alive += 1
		var a := k * 0.7
		z.global_position = center + Vector3(cos(a) * r, 0.3, sin(a) * r)
		z.skip_rise()
		await _frames(2)
		z.take_hit(1e9, z.global_position + Vector3.UP, p)
		await _frames(2)


func _run() -> void:
	await _frames(10)
	q = main.quest
	p = main.player
	main.rounds.set_process(false)
	p.max_health = 1e9
	p.health = 1e9
	# --- 1. Triger
	q.give("leche")
	check(q.has("leche"), "Leche de Salva en el inventario")
	var car: Node3D = q.triger_car
	_put(car.global_transform * Vector3(0, 0.2, 9.0), car.global_position)
	await _frames(5)
	# lanzarla de verdad (física) hacia el coche
	var cam: Camera3D = p.camera
	p.head.rotation.x = -0.12
	q.throw_grenade()
	check(not q.has("leche"), "la leche se lanza")
	await _frames(150)
	check(q.triger_awake, "la leche da en el coche y despierta a Triger")
	var tr = null
	for z in get_nodes_in_group("zombies"):
		if z.special == "triger":
			tr = z
	check(tr != null, "Triger convertido en Panzer")
	if tr:
		tr.take_hit(1e9, tr.global_position + Vector3.UP, p)
	await _frames(30)
	var ojo = null
	for pt in get_nodes_in_group("parts"):
		if pt.part == "ojo":
			ojo = pt
	check(ojo != null, "Triger suelta el ojo loco")
	if ojo:
		ojo.interact(p)
	check(q.has("ojo"), "ojo loco recogido")
	# --- 2. Lito
	check(q.phone.ringing, "el teléfono suena")
	q.phone.interact(p)
	check(q.lito_stage == 1, "Lito pide vino")
	q.wine_pickup.interact(p)
	check(q.has("vino") and q.lito_stage == 2 and q.phone.ringing, "vino recogido y el teléfono vuelve a sonar")
	q.phone.interact(p)
	check(q.lito_stage == 3, "Lito pide ayuda en la pelea")
	_put(q.fight_center + Vector3(0, 0.3, 2), q.fight_center)
	await _frames(5)
	check(q.lito_stage == 4, "empieza la pelea")
	check(p.character_name == "Lito", "Duyu sustituido por Lito en la pelea")
	await _frames(20)
	for z in get_nodes_in_group("zombies"):
		if z.get_meta("lito_fight", false) and not z.dead:
			z.skip_rise()
			z.take_hit(1e9, z.global_position + Vector3.UP, p)
			await _frames(2)
	await _frames(30)
	check(q.lito_stage == 5, "pelea ganada")
	check(p.character_name == "Duyu", "vuelves a ser Duyu")
	await _frames(30)
	check(q.has("bandera") and not q.has("vino"), "Lito se lleva el vino y te da la bandera")
	# --- 3. La vaca
	q.toy_pickup.interact(p)
	check(q.has("vaca_juguete"), "vaca de juguete de casa de Wawa")
	var a1 = q.altars[0]
	_put(a1.global_position + Vector3(0, 0.3, 2), a1.global_position)
	a1.interact(p)
	check(a1.state == a1.State.CHARGING, "vaca colocada en la pista del Tuto")
	await _kill_near(a1.global_position, a1.needed)
	check(a1.state == a1.State.READY, "la vaca se carga de almas")
	a1.interact(p)
	check(q.has("vaca_patetica"), "vaca patética")
	var a2 = q.altars[1]
	_put(a2.global_position + Vector3(0, 0.3, 2), a2.global_position)
	await _frames(5)
	a2.interact(p)
	check(a2.state == a2.State.CHARGING, "vaca colocada en la iglesia")
	await _kill_near(a2.global_position, a2.needed)
	a2.interact(p)
	check(q.has("vaca_sagrada"), "vaca sagrada")
	# --- 4. Puerta y Salva
	q.take("ojo")
	q.door.interact(p)
	check(not q.door_open, "la puerta no se abre si falta algo")
	q.items["ojo"] = true
	q.door.interact(p)
	check(q.door_open, "la puerta se abre con los tres objetos")
	_put(q.door.global_transform * Vector3(0, 0.3, 1.5), q.door.global_position)
	await _frames(5)
	_put(q.door.global_transform * Vector3(0, 0.3, -0.4), q.door.global_position)
	await _frames(20)
	check(q.boss != null and q.arena.contains(p.global_position), "entras al patio y aparece Salva")
	await _frames(60 * 5)
	var b = q.boss
	check(b.state != b.State.INTRO, "Salva ha caído del cielo")
	var h0: float = b.health
	b.take_hit(5000.0, b.global_position + Vector3.UP * 2.0, p)
	check(b.health == h0, "fuera del ombligo no le hace daño")
	b.take_hit(5000.0, b.navel_world(), p)
	check(b.health < h0, "en el ombligo sí")
	await _frames(30)
	b.take_hit(1e9, b.navel_world(), p)
	await _frames(30)
	check(q.boss_dead and q.arena.exit_portal != null, "Salva derrotado y salida al pueblo")
	print("RESULTADO: " + ("OK" if fails == 0 else "%d FALLOS" % fails))
	quit()
