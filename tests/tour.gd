extends SceneTree
## Vistazo rápido al easter egg final (cortes de cámara, los pasos se disparan
## por código). Para grabar:
##   xvfb-run godot --path . --rendering-method gl_compatibility --resolution 960x540 \
##     --fixed-fps 30 --write-movie tour.avi -s tests/tour.gd

var main
var t
var p
var q
var title: Label
var sub: Label
var fade: ColorRect


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	_run()


func _process(_d: float) -> bool:
	if p and not p.dead:
		p.health = p.max_health
	return false


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _secs(s: float) -> void:
	await _frames(int(s * 60.0))


func _put(pos: Vector3, look: Vector3) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	var d := look - (pos + Vector3.UP * 1.6)
	p.rotation.y = atan2(-d.x, -d.z)
	p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _ui() -> void:
	var c := CanvasLayer.new()
	c.layer = 50
	main.add_child(c)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 1)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(fade)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.position.y = 60
	c.add_child(title)
	sub = Label.new()
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_constant_override("outline_size", 8)
	sub.add_theme_color_override("font_outline_color", Color.BLACK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.set_anchors_preset(Control.PRESET_TOP_WIDE)
	sub.position.y = 108
	c.add_child(sub)


## Corte: negro, se coloca la cámara, rótulo y vuelve la imagen
func _cut(a: String, b: String, pos: Vector3, look: Vector3, lvl = null) -> void:
	var tw: Tween = main.create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.25)
	await tw.finished
	if main.current_level != lvl:
		main._set_level(lvl)
	_put(pos, look)
	title.text = a
	sub.text = b
	await _frames(6)
	tw = main.create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.25)


func _kill(z) -> void:
	if is_instance_valid(z) and not z.dead:
		z.take_hit(1e9, z.global_position + Vector3.UP, p)


func _crowd(center: Vector3, n: int, r: float) -> Array:
	var zs := []
	for k in n:
		var a := k * TAU / n
		var z = q.spawn_zombie(center + Vector3(cos(a) * r, 0.2, sin(a) * r))
		z.skip_rise()
		zs.append(z)
	return zs


func _run() -> void:
	await _frames(20)
	t = main.town
	p = main.player
	p.max_health = 1e9
	p.health = 1e9
	q = main.quest
	main.rounds.set_process(false)
	_ui()
	await _secs(3.0)
	p.points = 50000
	for d in t.zone_doors:
		d.interact(p)

	# 0 · los zombies con caras
	var bar_front: Vector3 = t.bar.to_global(Vector3(0, 0.2, 8.0))
	await _cut("GUADA DER TOTTEN", "Easter egg final · vista rápida", bar_front, bar_front + t.bar.global_transform.basis.z * 6.0)
	var zs := []
	for k in 4:
		var z = load("res://scripts/zombie.gd").new()
		z.face = ["nandigi", "chaqueta", "jointas", "peralta"][k]
		z.player = p
		z.manager = main.rounds
		main.add_child(z)
		z.global_position = bar_front + t.bar.global_transform.basis.z * (4.5 + k * 0.8) + t.bar.global_transform.basis.x * (k - 1.5) * 1.2
		z.skip_rise()
		zs.append(z)
	await _frames(2)
	for z in zs:
		z.set_physics_process(false)
		var d: Vector3 = p.global_position - z.global_position
		z.rotation.y = atan2(-d.x, -d.z)
	await _secs(4.0)
	for z in zs:
		z.queue_free()

	# 0a · Cañón de Zurraspa y ventana de la Calle Artes 22 → pepino
	title.text = "PREPARATIVOS"
	sub.text = "El Cañón de Zurraspa (arma maravilla de la caja)"
	p.give_weapon("zurraspa")
	p._equip(p.weapons.find("zurraspa"), false)
	await _secs(2.0)
	var win = get_first_node_in_group("ee_window")
	if win:
		var wn: Vector3 = win.global_transform.basis.z
		await _cut("EL PEPINO", "Calle Artes 22: con la Zurraspa la ventana brilla... dale un chorro",
			win.global_position + wn * 6.0 - Vector3.UP * 1.4, win.global_position)
		await _secs(2.0)
		p.shoot()
		await _secs(0.3)
		win.take_hit(10.0, win.global_position, p)
		await _secs(2.5)
		for pk in get_nodes_in_group("parts"):
			if is_instance_valid(pk) and pk.global_position.distance_to(win.global_position) < 12.0:
				_put(pk.global_position + wn * 1.5 - Vector3.UP * 0.2, pk.global_position)
				await _secs(1.0)
		main.parts["pepino"] = true
		sub.text = "¡Pepino conseguido!"
		await _secs(1.5)
	# 0b · portal del instituto → Pack-a-Punch del tanatorio → Zurraspa Dorada
	var pin = t.portal_instituto
	if pin:
		await _cut("EL PORTAL", "Vestíbulo del instituto: se enciende pagando y lleva al tanatorio",
			pin.global_transform * Vector3(0, 0.2, 4.0), pin.global_position + Vector3.UP * 1.5)
		await _secs(3.0)
	var pap = null
	for n in get_nodes_in_group("interactables"):
		if n.get_script() == load("res://scripts/pack_a_punch.gd"):
			pap = n
	if pap:
		await _cut("PACK-A-PUNCH", "En el tanatorio: mejora la Zurraspa", pap.global_transform * Vector3(0, 0.2, 3.0),
			pap.global_position + Vector3.UP * 1.1, t.tanatorio)
		await _secs(1.5)
		p.points = 50000
		pap.interact(p)
		await _secs(4.0)
		pap.interact(p)
		sub.text = "Zurraspa Dorada (zurraspa_pap)"
		await _secs(2.5)

	# 0b · Skatepark: calzoncillo del colega, estatua del culo y pepino
	var sp = t.skatepark
	await _cut("SKATEPARK", "[F] al colega: fuera calzoncillo", sp.to_global(Vector3(-6, 0.2, -6.0)), sp.to_global(Vector3(-6, 1.4, -10)), sp)
	await _secs(1.5)
	var npc = null
	for z in get_nodes_in_group("zombies"):
		if z.special == "npc":
			npc = z
	if npc:
		_put(npc.global_position + npc.global_transform.basis.z * 1.8 + Vector3.UP * 0.1, npc.global_position + Vector3.UP * 1.5)
		await _secs(1.0)
		npc.interact(p)
		await _secs(2.0)
	main.parts["pepino"] = true
	if not p.has_weapon("zurraspa_pap"):
		p.give_weapon("zurraspa_pap")
	p._equip(p.weapons.find("zurraspa_pap"), false)
	await _secs(0.5)
	var front: Vector3 = sp.statue.global_transform * Vector3(0, 0.2, 3.0)
	await _cut("LA ESTATUA DEL CULO", "10 muertes cerca con la Zurraspa Dorada", front, sp.statue.global_transform * Vector3(0, 1.2, 14.0), sp)
	var sz := []
	for k in 10:
		var z = load("res://scripts/zombie.gd").new()
		z.player = p
		z.manager = main.rounds
		main.add_child(z)
		var ang := -0.7 + 1.4 * k / 9.0
		z.global_position = sp.statue.global_transform * Vector3(sin(ang) * 3.0, 0.2, 8.0 + (k % 3) * 0.7)
		z.skip_rise()
		sz.append(z)
	await _secs(1.2)
	for k in 10:
		p.shoot()
		_kill(sz[k])
		await _secs(0.25)
	await _secs(0.8)
	var feeder = get_nodes_in_group("statue_feeder")[0]
	_put(front, sp.statue.global_position + Vector3.UP * 2.5)
	sub.text = "[F] para meterle el pepino → la Leche de Salva"
	await _secs(0.8)
	feeder.interact(p)
	await _secs(3.5)

	# 1 · Triger
	var car: Node3D = q.triger_car
	if not q.has("leche"):
		q.give("leche")
	await _cut("1 · TRIGER", "Triger espera junto a su Clio negro", car.global_transform * Vector3(-3.0, 0.2, 8.0), car.global_position + Vector3.UP * 0.9)
	await _secs(2.5)
	var tr = q.triger_npc
	sub.text = "Dale a su coche..."
	_put(car.global_transform * Vector3(-1.2, 0.2, 5.0), car.global_position + Vector3.UP * 0.6)
	await _secs(0.6)
	p.shoot()
	q.car_hit()
	await _secs(2.5)
	if tr == null or not is_instance_valid(tr):
		for z in get_nodes_in_group("zombies"):
			if z.special == "triger":
				tr = z
	if tr:
		_put(tr.global_position + (p.global_position - tr.global_position).normalized() * 5.0, tr.global_position + Vector3.UP * 2.2)
		await _secs(3.0)
		_kill(tr)
	await _secs(1.5)
	for pt in get_nodes_in_group("parts"):
		if pt.part == "ojo":
			pt.interact(p)
	await _secs(1.5)

	# 2 · Lito
	var ay: Node3D = t.landmark_nodes["ayuntamiento"]
	await _cut("2 · LITO", "El teléfono de la plaza", q.phone.global_transform * Vector3(0, 0.2, 2.6), q.phone.global_position + Vector3.UP * 1.3)
	await _secs(1.0)
	q.phone.interact(p)
	await _secs(3.5)
	await _cut("2 · LITO", "La botella de vino", q.wine_pickup.global_position + Vector3(1.5, -0.6, 1.5), q.wine_pickup.global_position)
	await _secs(1.0)
	q.wine_pickup.interact(p)
	await _secs(1.0)
	q.phone.interact(p)
	await _cut("2 · LITO", "Pelea en la plaza: Duyu no le traga, juegas como Lito", q.fight_center + Vector3(0, 0.2, 7.0), q.fight_center)
	await _secs(2.5)
	await _secs(3.0)
	for z in get_nodes_in_group("zombies"):
		if z.get_meta("lito_fight", false):
			_kill(z)
			await _frames(6)
	await _secs(3.0)

	# 3 · la vaca
	var ww: Node3D = t.landmark_nodes["casa_wawa"]
	await _cut("3 · LA VACA", "Casa de Wawa (Segundo Guada)", ww.to_global(Vector3(-1.5, 0.1, -4.6)), ww.to_global(Vector3(3.5, 1.1, -7.7)))
	await _secs(2.0)
	q.toy_pickup.interact(p)
	await _secs(1.0)
	for k in 2:
		var al = q.altars[k]
		await _cut("3 · LA VACA", "Pista del Tuto: almas para la vaca" if k == 0 else "La iglesia: la vaca sagrada", al.global_position + Vector3(4.5, 0.1, 4.5), al.global_position + Vector3.UP * 0.8)
		al.interact(p)
		await _secs(1.0)
		var crowd := _crowd(al.global_position, al.needed, 5.0)
		await _secs(1.0)
		for z in crowd:
			_kill(z)
			await _frames(5)
		await _secs(2.0)
		al.interact(p)
		await _secs(1.0)

	# 4 · puerta del Ayuntamiento
	await _cut("4 · AYUNTAMIENTO", "Ojo loco + bandera + vaca sagrada", q.door.global_transform * Vector3(0, 0.2, 6.0), q.door.global_position + Vector3.UP * 2.5)
	await _secs(1.0)
	q.door.interact(p)
	await _secs(3.0)
	q.enter_arena()
	await _frames(2)

	# 5 · Salva
	title.text = "5 · SALVA"
	sub.text = "Solo le hace daño lo que da en el ombligo"
	var b = q.boss
	for k in 300:
		var d: Vector3 = b.global_position + Vector3.UP * 5.0 - p.camera.global_position
		p.rotation.y = atan2(-d.x, -d.z)
		p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
		await physics_frame
	p.give_weapon("mg42_pap")
	for k in 360:
		var nv: Vector3 = b.navel_world()
		var d: Vector3 = nv - p.camera.global_position
		p.rotation.y = lerp_angle(p.rotation.y, atan2(-d.x, -d.z), 0.3)
		p.head.rotation.x = lerpf(p.head.rotation.x, atan2(d.y, Vector2(d.x, d.z).length()), 0.3)
		if k % 4 == 0:
			p.shoot()
			b.take_hit(260.0, nv, p)
		await physics_frame
	b.take_hit(1e9, b.navel_world(), p)
	print("TOUR ojo=", q.has("ojo"), " bandera_dada=", q.lito_stage, " altares=", q.altars.map(func(a): return a.state), " jefe_muerto=", q.boss_dead)
	await _secs(6.0)
	var tw: Tween = main.create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.5)
	await tw.finished
	quit()
