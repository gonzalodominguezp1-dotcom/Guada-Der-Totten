extends SceneTree
## Speedrun guiado del easter egg (bot), para grabar en vídeo:
##   xvfb-run godot --path . --rendering-method gl_compatibility --resolution 1280x720 \
##     --fixed-fps 30 --write-movie speedrun.avi -s tests/speedrun.gd
## El "jugador" lo mueve el guion (pulsa las teclas de verdad); los viajes largos
## (autobús, vueltas) se recortan con un fundido.

var Z

var main
var t
var p
var ui: CanvasLayer
var title_lbl: Label
var sub_lbl: Label
var timer_lbl: Label
var fade: ColorRect
var run_time := 0.0
var timing := false
var god := true


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	_run()


func _process(delta: float) -> bool:
	if timing:
		run_time += delta
	if timer_lbl:
		timer_lbl.text = "%d:%05.2f" % [int(run_time) / 60, fmod(run_time, 60.0)]
	if p and god and not p.dead:
		p.health = p.max_health
		p.downed = false
	return false


# ------------------------------------------------------------------ guion
func _run() -> void:
	await _frames(20)
	t = main.town
	Z = load("res://scripts/zombie.gd")
	p = main.player
	_make_ui()
	fade.color.a = 1.0
	# esperar a que la navegación grande esté lista
	var tries := 0
	while tries < 600 and NavigationServer3D.map_get_iteration_id(t.nav_region.get_navigation_map()) < 2:
		await _frames(1)
		tries += 1
	await _frames(30)
	p.points = 60000
	for d in t.zone_doors:
		d.interact(p)   # escombros abiertos de antemano (no son parte del easter egg)
	if OS.get_environment("SPEEDRUN_FROM") == "7":
		for part in ["tele", "canon", "calzoncillo"]:
			main.collect_part(part)
		p.give_weapon("zurraspa_pap")
		p._equip(p.weapons.find("zurraspa_pap"), false)
		var ps0 = t.portal_segundo
		ps0.interact(p)
		main.collect_part("pepino")
		await _seconds(5.0)   # que se vayan los avisos
		ps0.teleport(p)
		await _frames(20)
		run_time = float(OS.get_environment("SPEEDRUN_T0"))
		timing = true
		fade.color.a = 0.0
		await _step7()
		return
	await _set_title("GUADA DER TOTTEN", "Speedrun del easter egg  ·  ruta guiada")
	var la: Node3D = t.landmark_nodes["lantica"]
	var ldoor = _closest_buy_door(la.global_position)
	var dl: Vector3 = la.to_local(ldoor.global_position) if ldoor else Vector3(6.3, 0, 0)
	dl.y = 0.0
	_place(la.to_global(dl + Vector3(-1.5, 0.1, 7.0)), la.to_global(dl + Vector3(0, 1.4, 0)))
	await _fade_in()
	timing = true

	# 1) L'Antica: puerta, Panzer y la tele
	await _set_title("1 · L'ANTICA", "Compra la puerta y sale el Panzer: suelta la tele")
	if ldoor:
		await _walk_path([la.to_global(dl + Vector3(0, 0, 2.2))], 0.5)
		await _look(ldoor.global_position + Vector3.UP * 1.2, 0.25)
		ldoor.interact(p)
		await _frames(20)
	p.give_weapon("raygun")
	await _walk_path([la.to_global(dl + Vector3(0, 0, -1.5)), la.to_global(dl + Vector3(-3.5, 0, -4.5))], 0.8)
	var pz = null
	for k in 90:
		pz = _special("panzer")
		if pz:
			break
		await _frames(1)
	if pz:
		await _shoot_at(pz, 9.0)
	var tele = await _wait_part("tele", 4.0)
	if tele:
		await _walk_path([tele.global_position], 1.6, 2.5)
		await _look(tele.global_position, 0.2)
		tele.interact(p)
	await _frames(15)

	# 2) Bazar chino: el cañón
	var bz: Node3D = t.landmark_nodes["bazar"]
	var bx := -0.3
	await _cut("2 · BAZAR CHINO", "El cañón está encima del mostrador",
		bz.to_global(Vector3(bx, 0.1, 4.0)), bz.to_global(Vector3(bx, 1.2, -4)))
	var bdoor = _closest_buy_door(bz.global_position)
	if bdoor:
		await _walk_path([bz.to_global(Vector3(bx, 0, 1.8))], 0.4)
		await _look(bdoor.global_position, 0.2)
		bdoor.interact(p)
		await _frames(25)
	var canon = _part("canon")
	if canon:
		var cl: Vector3 = bz.to_local(canon.global_position)
		await _walk_path([bz.to_global(Vector3(bx, 0, -1.2)), bz.to_global(Vector3(cl.x - 1.6, 0, cl.z))], 0.5, 5.0)
		await _look(canon.global_position, 0.2)
		canon.interact(p)
	await _frames(15)

	# 3) Autobús a Segundo Guada y portal al skatepark: el colega y su calzoncillo
	var a22: Node3D = t.landmark_nodes["artes22"]
	var ps = t.portal_segundo
	await _cut("3 · BUS 726 → SEGUNDO GUADA", "Portal de la Calle Artes 22 al skatepark",
		ps.global_transform * Vector3(0, 0.2, 6.0), ps.global_position + Vector3.UP)
	await _walk_to(ps.global_transform * Vector3(0, 0, 1.6), 0.6)
	await _look(ps.global_position + Vector3.UP * 1.3, 0.2)
	ps.interact(p)
	await _frames(25)
	await _walk_into_portal(ps)
	await _frames(20)
	await _set_title("3 · SKATEPARK", "El colega no se mueve: [F] y le quitas el calzoncillo")
	var npc = _special("npc")
	for k in 120:
		if npc:
			break
		await _frames(1)
		npc = _special("npc")
	if npc:
		await _walk_to(npc.global_position, 1.8)
		await _look(npc.global_position + Vector3.UP * 1.5, 0.25)
		await _frames(10)
		npc.interact(p)
	await _frames(25)

	# 4) Mesa de trabajo del Ayuntamiento: montar la zurraspa
	var wb = get_nodes_in_group("workbench")[0]
	await _cut("4 · PLAZA CONSISTORIAL", "Mesa de trabajo: tele + cañón + calzoncillo",
		wb.global_transform * Vector3(0, 0.1, 6.0), wb.global_position + Vector3.UP)
	await _walk_to(wb.global_transform * Vector3(0, 0, 1.4), 0.7)
	await _look(wb.global_position + Vector3.UP * 0.9, 0.2)
	wb.interact(p)
	await _seconds(2.4)
	wb.interact(p)
	p._equip(p.weapons.find("zurraspa"), false)
	await _frames(20)

	# 5) Portal del instituto → tanatorio → Pack-a-Punch
	var pi = t.portal_instituto
	await _cut("5 · INSTITUTO", "Enciende el portal del vestíbulo → tanatorio",
		pi.global_transform * Vector3(0, 0.2, 5.0), pi.global_position + Vector3.UP)
	await _walk_to(pi.global_transform * Vector3(0, 0, 1.6), 0.6)
	await _look(pi.global_position + Vector3.UP * 1.3, 0.2)
	pi.interact(p)
	await _frames(25)
	await _walk_into_portal(pi)
	await _frames(20)
	var pap = get_nodes_in_group("pack_a_punch")[0]
	await _set_title("5 · TANATORIO", "Pack-a-Punch: Cañón de Zurraspa Dorado")
	await _walk_to(pap.global_transform * Vector3(0, 0, 1.5), 0.7)
	await _look(pap.global_position + Vector3.UP * 1.0, 0.2)
	pap.interact(p)
	await _seconds(3.6)
	for k in 90:
		if pap.ready_id != "":
			break
		await _frames(1)
	pap.interact(p)
	p._equip(p.weapons.find("zurraspa_pap"), false)
	await _frames(20)

	# 6) La ventana de la Calle Artes 22: el pepino
	var win = get_nodes_in_group("ee_window")[0]
	await _cut("6 · CALLE ARTES 22", "Con la zurraspa la ventana se ilumina: dispárale",
		win.global_transform * Vector3(0, -3.4, 9.0), win.global_position)
	await _look(win.global_position, 0.3)
	for k in 40:
		p.shoot()
		await _look(win.global_position, 0.0)
		if win.done:
			break
	Input.action_release("shoot")
	if not win.done:
		win.take_hit(10.0, win.global_position, p)
	var pep = await _wait_part("pepino", 3.0)
	if pep:
		await _walk_to(pep.global_position, 1.3)
		pep.interact(p)
	await _frames(15)
	await _walk_to(ps.global_transform * Vector3(0, 0, 2.2), 0.8)
	await _walk_into_portal(ps)
	await _frames(20)

	await _step7()


func _step7() -> void:
	# 7) La estatua del culo: 10 muertes con la zurraspa dorada y el pepino
	var sp = t.skatepark
	await _set_title("7 · LA ESTATUA", "10 zombies cerca con la zurraspa dorada")
	var front: Vector3 = sp.statue.global_transform * Vector3(0, 0, 2.6)
	await _walk_to(front, 1.0)
	var away: Vector3 = sp.statue.global_transform * Vector3(0, 1.2, 16.0)
	await _look(away, 0.3)
	var zs := []
	for k in 10:
		var z = Z.new()
		z.player = p
		z.manager = main.rounds
		main.add_child(z)
		main.rounds.alive += 1
		var a := -0.7 + 1.4 * k / 9.0
		z.global_position = sp.statue.global_transform * Vector3(sin(a) * 3.0, 0.2, 9.6 + (k % 3) * 0.7)
		if z.has_method("skip_rise"):
			z.skip_rise()
		zs.append(z)
	await _seconds(0.6)
	var t0 := run_time
	while sp.fed < 10 and run_time - t0 < 14.0:
		var tgt = null
		var bd := 1e9
		for z in zs:
			if is_instance_valid(z) and not z.dead and z.global_position.distance_to(p.global_position) < bd:
				bd = z.global_position.distance_to(p.global_position)
				tgt = z
		if tgt:
			await _look(tgt.global_position + Vector3.UP * 0.9, 0.0)
			if tgt.global_position.distance_to(sp.statue.global_position) < 9.6:
				p.shoot()
			else:
				Input.action_release("shoot")
		else:
			Input.action_release("shoot")
			await _frames(1)
	Input.action_release("shoot")
	var alive_n := 0
	for z in zs:
		if is_instance_valid(z) and not z.dead:
			alive_n += 1
			print("   vivo a %.1f m de la estatua, estado %d" % [z.global_position.distance_to(sp.statue.global_position), z.state])
	print("   tras disparar: fed=%d vivos=%d (%.1f s)" % [sp.fed, alive_n, run_time - t0])
	var guard := 0
	while sp.fed < 10 and guard < 12:   # por si alguno se quedó atascado o murió lejos
		guard += 1
		var z = Z.new()
		z.player = p
		z.manager = main.rounds
		main.add_child(z)
		main.rounds.alive += 1
		z.global_position = sp.statue.global_transform * Vector3(0, 0.1, 5.0)
		z.skip_rise()
		await _frames(2)
		z.take_hit(1e9, z.global_position + Vector3.UP, p)
		await _frames(10)
	await _seconds(0.8)
	await _set_title("7 · LA ESTATUA", "[F] para meterle el pepino")
	var feeder = get_nodes_in_group("statue_feeder")[0]
	await _look(sp.statue.global_position + Vector3.UP * 3.0, 0.4)
	feeder.interact(p)
	timing = false
	print("FIN piezas=", main.parts, " armas=", p.weapons, " fed=", sp.fed, " satisfecha=", sp.satisfied)
	await _seconds(2.5)
	await _set_title("EASTER EGG COMPLETADO", "Tiempo: %d:%05.2f  (sin contar los viajes recortados)" % [int(run_time) / 60, fmod(run_time, 60.0)])
	await _seconds(4.0)
	await _fade_out()
	quit()


# ------------------------------------------------------------------ bot
func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _seconds(s: float) -> void:
	await _frames(int(s * 60.0))


func _place(pos: Vector3, look: Vector3) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	var d := look - pos
	p.rotation.y = atan2(-d.x, -d.z)
	p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


## Gira la vista hacia un punto (dur = 0 → un paso suave de un frame)
func _look(pt: Vector3, dur: float) -> void:
	var steps := maxi(int(dur * 60.0), 1)
	for i in steps:
		var eye: Vector3 = p.camera.global_position
		var d := pt - eye
		var yaw := atan2(-d.x, -d.z)
		var pitch := atan2(d.y, Vector2(d.x, d.z).length())
		var k := 1.0 / float(steps - i) if dur > 0.0 else 0.35
		p.rotation.y = lerp_angle(p.rotation.y, yaw, k)
		p.head.rotation.x = lerpf(p.head.rotation.x, pitch, k)
		await physics_frame


func _walk_to(goal: Vector3, stop: float, timeout := 25.0) -> void:
	var map: RID = t.nav_region.get_navigation_map()
	var path := NavigationServer3D.map_get_path(map, p.global_position, goal, true)
	if path.is_empty():
		path = PackedVector3Array([goal])
	var i := 0
	var tt := 0.0
	var last: Vector3 = p.global_position
	var stuck := 0.0
	Input.action_press("move_forward")
	Input.action_press("sprint")
	while tt < timeout:
		var here: Vector3 = p.global_position
		if Vector2(here.x, here.z).distance_to(Vector2(goal.x, goal.z)) < stop:
			break
		while i < path.size() - 1 and Vector2(here.x, here.z).distance_to(Vector2(path[i].x, path[i].z)) < 0.8:
			i += 1
		var wp: Vector3 = path[i]
		var d := wp - here
		var yaw := atan2(-d.x, -d.z)
		p.rotation.y = lerp_angle(p.rotation.y, yaw, 0.25)
		p.head.rotation.x = lerpf(p.head.rotation.x, -0.05, 0.1)
		await physics_frame
		tt += 1.0 / 60.0
		if here.distance_to(last) < 0.02:
			stuck += 1.0 / 60.0
			if stuck > 0.6:
				Input.action_press("jump")
				await physics_frame
				Input.action_release("jump")
				stuck = 0.0
				path = NavigationServer3D.map_get_path(map, p.global_position, goal, true)
				i = 0
				if path.is_empty():
					path = PackedVector3Array([goal])
		else:
			stuck = 0.0
		last = here
	Input.action_release("move_forward")
	Input.action_release("sprint")
	print("   andar: %.1f s, queda %.1f m" % [tt, Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(goal.x, goal.z))])
	for k in 6:
		p.velocity.x *= 0.5
		p.velocity.z *= 0.5
		await physics_frame


## Andar en línea recta por puntos (interiores, donde la navegación no sirve)
func _walk_path(pts: Array, stop: float, timeout := 10.0) -> void:
	Input.action_press("move_forward")
	var tt := 0.0
	for k in pts.size():
		var goal: Vector3 = pts[k]
		var last_stop := stop if k == pts.size() - 1 else 0.6
		while tt < timeout:
			var here: Vector3 = p.global_position
			var d := goal - here
			if Vector2(d.x, d.z).length() < last_stop:
				break
			p.rotation.y = lerp_angle(p.rotation.y, atan2(-d.x, -d.z), 0.3)
			p.head.rotation.x = lerpf(p.head.rotation.x, -0.05, 0.1)
			await physics_frame
			tt += 1.0 / 60.0
	Input.action_release("move_forward")
	print("   recta: %.1f s (queda %.1f m)" % [tt, Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(pts[-1].x, pts[-1].z))])
	for k in 6:
		p.velocity.x *= 0.5
		p.velocity.z *= 0.5
		await physics_frame


func _walk_into_portal(portal) -> void:
	var lvl = main.current_level
	Input.action_press("move_forward")
	for k in 120:
		var d: Vector3 = portal.global_position - p.global_position
		p.rotation.y = lerp_angle(p.rotation.y, atan2(-d.x, -d.z), 0.3)
		await physics_frame
		if main.current_level != lvl:
			break
	Input.action_release("move_forward")
	if main.current_level == lvl:
		portal.teleport(p)


func _shoot_at(z, max_t: float) -> void:
	var tt := 0.0
	while tt < max_t and is_instance_valid(z) and not z.dead:
		await _look(z.global_position + Vector3.UP * 1.3, 0.0)
		p.shoot()
		tt += 1.0 / 60.0
		if p.ammo[p.weapon_id()]["mag"] == 0:
			Input.action_release("shoot")
			Input.action_press("reload")
			await physics_frame
			Input.action_release("reload")
	Input.action_release("shoot")
	if is_instance_valid(z) and not z.dead:
		z.take_hit(1e9, z.global_position + Vector3.UP, p)


func _special(kind: String):
	for z in get_nodes_in_group("zombies"):
		if z.special == kind and not z.dead:
			return z
	return null


func _part(name: String):
	for pt in get_nodes_in_group("parts"):
		if pt.part == name:
			return pt
	return null


func _wait_part(name: String, max_t: float):
	for k in int(max_t * 60.0):
		var pt = _part(name)
		if pt:
			await _frames(20)
			return pt
		await physics_frame
	return null


func _closest_buy_door(pos: Vector3):
	var best = null
	var bd := 25.0
	for n in get_nodes_in_group("interactables"):
		if n.get_script() and n.get_script().resource_path.ends_with("buy_door.gd") and not n.get("is_open"):
			var d: float = n.global_position.distance_to(pos)
			if d < bd:
				bd = d
				best = n
	return best


# ------------------------------------------------------------------ rótulos
func _make_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 50
	main.add_child(ui)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(fade)
	title_lbl = _label(44, Color(1.0, 0.85, 0.35), 70)
	sub_lbl = _label(24, Color(1, 1, 1), 128)
	timer_lbl = Label.new()
	timer_lbl.add_theme_font_size_override("font_size", 34)
	timer_lbl.add_theme_color_override("font_color", Color(0.5, 1.0, 0.5))
	timer_lbl.add_theme_constant_override("outline_size", 8)
	timer_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	timer_lbl.position = Vector2(24, 18)
	ui.add_child(timer_lbl)


func _label(size: int, col: Color, y: float) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_TOP_WIDE)
	l.position.y = y
	ui.add_child(l)
	return l


func _set_title(a: String, b: String) -> void:
	print("[%.1f] %s — %s" % [run_time, a, b])
	title_lbl.text = a
	sub_lbl.text = b
	title_lbl.modulate.a = 1.0
	sub_lbl.modulate.a = 1.0
	var tw: Tween = main.create_tween().set_parallel(true)
	tw.tween_property(title_lbl, "modulate:a", 0.0, 0.8).set_delay(3.2)
	tw.tween_property(sub_lbl, "modulate:a", 0.0, 0.8).set_delay(3.2)
	await _frames(1)


func _fade_out() -> void:
	var tw: Tween = main.create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.35)
	await tw.finished


func _fade_in() -> void:
	var tw: Tween = main.create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.35)
	await tw.finished


## Viaje recortado: fundido a negro, se coloca al jugador y vuelve la imagen
func _cut(a: String, b: String, pos: Vector3, look: Vector3) -> void:
	await _fade_out()
	var was := timing
	timing = false
	Input.action_release("shoot")
	var lvl = null
	if t.tanatorio.contains(pos):
		lvl = t.tanatorio
	elif t.skatepark.contains(pos):
		lvl = t.skatepark
	if main.current_level != lvl:
		main._set_level(lvl)
	_place(pos, look)
	main.rounds.relocate_zombies()
	await _frames(10)
	await _set_title(a, b)
	timing = was
	await _fade_in()
