extends SceneTree
## Escaparate: zombies de Mixamo, objetos de Blender y farolas (antes: vistazo al easter egg final) (cortes de cámara, los pasos se disparan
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


func _portal_front(pt: Node3D, d := 3.6) -> Vector3:
	return pt.global_transform * Vector3(0, 0.2, d)


func _through(pt: Node3D, label: String) -> void:
	# se acerca andando al portal y lo cruza
	var from := _portal_front(pt, 4.5)
	await _cut(label, "", from, pt.global_position + Vector3.UP * 1.4, main.current_level)
	await _secs(1.2)
	for i in 40:
		p.global_position = from.lerp(_portal_front(pt, 1.2), i / 40.0)
		await _frames(1)
	if not pt.active and pt.has_method("activate"):
		pt.activate()
	pt.cd = 0.0
	pt.teleport(p)
	await _secs(2.6)


func _pan(from: Vector3, to: Vector3, look_from: Vector3, look_to: Vector3, secs: float) -> void:
	var n := int(secs * 60.0)
	for i in n:
		var k := float(i) / float(n)
		_put(from.lerp(to, k), look_from.lerp(look_to, k))
		await _frames(1)


func _run() -> void:
	await _frames(20)
	t = main.town
	p = main.player
	p.tester = true
	p.max_health = 1e9
	p.health = 1e9
	q = main.quest
	main.rounds.set_process(false)
	p.hud.hint_label.visible = false
	_ui()
	for k in 25:
		await _frames(30)
		if t.get("_main_nav_ready") == null or t._main_nav_ready:
			break
	var b: Node3D = t.bar
	# 0 · comedor del Chiqui (mesas, sillas y taburetes de Blender)
	await _cut("BAR CHIQUI", "Mesas, sillas, taburetes y tinajas modelados en Blender",
		b.to_global(Vector3(1.5, 0.0, -6.0)), b.to_global(Vector3(5.0, 0.5, -10.5)))
	await _pan(b.to_global(Vector3(1.5, 0.0, -6.0)), b.to_global(Vector3(0.6, 0.0, -9.5)),
		b.to_global(Vector3(5.0, 0.5, -10.5)), b.to_global(Vector3(-2.4, 0.9, -9.0)), 5.0)
	# 1 · terraza delantera (sillas de aluminio)
	await _cut("TERRAZA", "Sillas de aluminio y manteles de cuadros", b.to_global(Vector3(3.5, 0.0, -0.6)),
		b.to_global(Vector3(-2.0, 0.4, -3.5)))
	await _pan(b.to_global(Vector3(3.5, 0.0, -0.6)), b.to_global(Vector3(-2.5, 0.0, -0.8)),
		b.to_global(Vector3(-2.0, 0.4, -3.5)), b.to_global(Vector3(-5.0, 0.6, -3.0)), 4.0)
	# 2 · zombies de Mixamo con las caras de los colegas
	var eye := b.to_global(Vector3(1.0, 0.0, -5.2))
	var fwd := b.to_global(Vector3(1.0, 0.0, -12.0))
	await _cut("ZOMBIES DE MIXAMO", "Animaciones reales y las caras de los colegas", eye, fwd + Vector3.UP * 1.2)
	var zs := []
	var faces := ["nandigi", "chaqueta", "jointas", "peralta"]
	for k in 4:
		var z = load("res://scripts/zombie.gd").new()
		z.player = p
		z.manager = main.rounds
		z.face = faces[k]
		main.add_child(z)
		main.rounds.alive += 1
		z.global_position = b.to_global(Vector3(-1.4 + k * 1.3, 0.2, -11.0 - (k % 2) * 0.8))
		zs.append(z)
	await _secs(4.5)
	for z in zs:
		if not is_instance_valid(z) or z.dead:
			continue
		var to: Vector3 = z.global_position + Vector3.UP * 1.4 - (p.global_position + Vector3.UP * 1.6)
		p.rotation.y = atan2(-to.x, -to.z)
		p.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
		await _secs(0.3)
		p.shoot()
		_kill(z)
		await _secs(0.5)
	await _secs(2.0)
	# 3 · farolas fernandinas de Blender
	var lamps: Array = []
	for L in t.lamps:
		var lp: Node3D = L["light"].get_parent()
		if is_instance_valid(lp) and L.get("mode", "ok") == "ok":
			lamps.append(lp)
	if lamps.size() > 3:
		for idx in [3, 9]:
			var lp: Node3D = lamps[idx % lamps.size()]
			await _cut("FAROLAS", "Farol fernandino, brazo de forja y columna (Blender)",
				lp.to_global(Vector3(1.5, 0.0, 6.5)), lp.to_global(Vector3(0.0, 3.4, 0.0)))
			await _pan(lp.to_global(Vector3(1.5, 0.0, 6.5)), lp.to_global(Vector3(-2.0, 0.0, 5.0)),
				lp.to_global(Vector3(0.0, 3.4, 0.0)), lp.to_global(Vector3(0.0, 3.0, 0.0)), 3.0)
	var tw: Tween = main.create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.6)
	await tw.finished
	quit()
