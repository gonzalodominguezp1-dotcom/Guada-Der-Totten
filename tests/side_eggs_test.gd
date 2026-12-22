extends SceneTree
## Easter eggs secundarios (Radio de las MOAB y chirigota de los cubatas) y arsenal:
##   godot --headless --path . -s tests/side_eggs_test.gd --fixed-fps 60
var main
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


func _kill_uncounted() -> void:
	for z in get_nodes_in_group("zombies"):
		if not z.dead and z.uncounted:
			z.take_hit(1e9, z.global_position + Vector3.UP, p)


func _run() -> void:
	await _frames(10)
	p = main.player
	p.tester = true
	var W = load("res://scripts/weapons.gd")
	# arsenal
	var n := 0
	for id in W.DATA:
		if str(id).begins_with("a_"):
			n += 1
			var m: Node3D = W.build_model(id)
			if m.get_child_count() == 0:
				check(false, "modelo de " + id)
			m.free()
	check(n == 49, "arsenal con 49 armas (%d)" % n)
	check(W.box_pool().has("a_rpg7"), "el RPG-7 sale en la caja")
	check(W.data("a_m4a1_pap")["damage"] > W.data("a_m4a1")["damage"], "Pack-a-Punch del M4A1")
	# explosión
	var Z = load("res://scripts/zombie.gd")
	var t: Node3D = main.town.tanatorio
	var z = Z.new()
	z.player = p
	z.manager = main.rounds
	main.add_child(z)
	main.rounds.alive += 1
	z.global_position = t.to_global(Vector3(-6, 0.3, 20))
	z.skip_rise()
	await _frames(5)
	p.explode(z.global_position, 6.0, 1e6)
	await _frames(5)
	check(z.dead, "el cohete mata en el radio de la explosión")

	# ---- desafío del tanatorio
	var mo = main.moab
	p.global_position = t.to_global(Vector3(-9.0, 0.3, 30.5))
	main.rounds.between = true
	await _frames(30)
	check(mo.button.can_interact(p), "botón del desafío al alcance")
	mo.button.interact(p)
	check(main.rounds.paused, "la ronda normal se para")
	check(not t.portal.active, "el portal del tanatorio se apaga")
	var guard := 0
	while mo.stage == mo.Stage.WAVE1 and guard < 4000:
		_kill_uncounted()
		await _frames(10)
		guard += 10
	check(mo.stage == mo.Stage.PAUSE, "fase 1 superada")
	await _frames(int(60 * (mo.PAUSE + 1)))
	check(mo.stage == mo.Stage.WAVE2, "fase 2 (Panzers)")
	var panz := 0
	guard = 0
	while mo.stage == mo.Stage.WAVE2 and guard < 6000:
		for zz in get_nodes_in_group("zombies"):
			if not zz.dead and zz.uncounted:
				if zz.special == "panzer":
					panz += 1
				zz.take_hit(1e9, zz.global_position + Vector3.UP, p)
		await _frames(10)
		guard += 10
	check(panz == mo.WAVE2, "salen %d Panzers (%d)" % [mo.WAVE2, panz])
	check(mo.stage == mo.Stage.RADIO_DROPPED, "el último Panzer suelta la radio")
	check(not main.rounds.paused, "la ronda vuelve a seguir")
	var radios := get_nodes_in_group("moab_radio")
	var radio = radios[0] if radios.size() > 0 else null
	check(radio != null, "radio en el suelo")
	if radio:
		radio.interact(p)
	await _frames(2)
	p.global_position = mo.bench.global_position + Vector3(0, 0.3, 1.2)
	await _frames(2)
	check(mo.bench.can_interact(p), "mesa de trabajo lista para instalar")
	mo.bench.interact(p)
	check(mo.stage == mo.Stage.INSTALLED, "radio instalada")
	mo.bench.interact(p)
	check(mo.has_radio(p), "radio personal")
	# MOAB
	main.rounds.paused = true
	for k in 5:
		var zz = Z.new()
		zz.player = p
		zz.manager = main.rounds
		main.add_child(zz)
		main.rounds.alive += 1
		zz.global_position = t.to_global(Vector3(-4 + k, 0.3, 18))
	main.rounds.to_spawn = 7
	main.rounds.between = false
	var r0: int = main.rounds.round_num
	check(mo.request_moab(p) == "ok", "MOAB pedida")
	check(mo.request_moab(p) == "busy", "solo una MOAB a la vez")
	await _frames(60 * 11)
	var alive := 0
	for zz in get_nodes_in_group("zombies"):
		if not zz.dead and zz.special == "":
			alive += 1
	check(alive == 0, "la MOAB mata a todos los zombies (%d vivos)" % alive)
	main.rounds.paused = false
	await _frames(60 * 13)
	check(main.rounds.round_num == r0 + 1, "se pasa a la siguiente ronda")
	check(not mo.moab_busy, "bloqueo global liberado")
	check(mo.request_moab(p) == "cooldown", "recarga de 20 minutos")

	# ---- chirigota
	var ch = main.chirigota
	var cubs := get_nodes_in_group("cubata")
	check(cubs.size() == 3, "3 cubatas en el mapa (%d)" % cubs.size())
	check(cubs.size() > 0 and cubs[0].get_prompt(p) == "", "sin aviso al cogerlos")
	for c in cubs:
		c.interact(p)
	check(ch.has_all(), "los tres cubatas recogidos")
	p.global_position = ch.stand.global_position + Vector3(0, 0.3, 1.0)
	await _frames(2)
	check(ch.stand.can_interact(p), "la charanga acepta los cubatas")
	var zz = Z.new()
	zz.player = p
	zz.manager = main.rounds
	main.add_child(zz)
	main.rounds.alive += 1
	zz.global_position = main.town.bar.to_global(Vector3(0, 0.3, 4.0))
	ch.stand.interact(p)
	await _frames(30)
	check(ch.playing and ch.musicians.size() == 4, "fiesta con 4 músicos")
	check(zz.party_center != null, "los zombies se van de fiesta")
	ch.music.stop()
	ch._end_party()
	await _frames(5)
	check(zz.dead or zz.party_center == null, "al acabar vuelven a atacar")
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit()
