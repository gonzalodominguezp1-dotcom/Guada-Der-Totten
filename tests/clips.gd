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


func _run() -> void:
	await _frames(20)
	t = main.town
	p = main.player
	p.tester = true
	q = main.quest
	main.rounds.set_process(false)
	_ui()
	for k in 25:
		await _frames(30)
		if t.get("_main_nav_ready") == null or t._main_nav_ready:
			break
	# 0 · Bar Chiqui: empieza la ronda
	var b: Node3D = t.bar
	await _cut("GUADA DER TOTTEN", "Bar Chiqui · ronda 1", b.to_global(Vector3(0.0, 0.2, -6.0)), b.to_global(Vector3(0.0, 1.5, 4.0)))
	var zs := _crowd(b.to_global(Vector3(0.0, 0.0, 6.0)), 4, 2.5)
	await _secs(1.5)
	for z in zs:
		var to: Vector3 = z.global_position + Vector3.UP * 1.5 - (p.global_position + Vector3.UP * 1.6)
		p.rotation.y = atan2(-to.x, -to.z)
		await _secs(0.35)
		p.shoot()
		_kill(z)
		await _secs(0.35)
	await _secs(0.8)
	# 1 · Poli -> Segundo Guada
	if t.portal_poli:
		await _through(t.portal_poli, "PORTAL DEL POLIDEPORTIVO → SEGUNDO GUADA")
		sub.text = "Llegada a Segundo Guada"
		for i in 90:
			p.rotation.y += 0.025
			await _frames(1)
	# 2 · Segundo Guada -> skatepark
	if t.portal_segundo:
		await _through(t.portal_segundo, "CALLE ARTES 22 → SKATEPARK")
		sub.text = "Skatepark"
		for i in 90:
			p.rotation.y -= 0.025
			await _frames(1)
	# 3 · Instituto -> tanatorio
	if t.portal_instituto:
		main._set_level(null)
		await _through(t.portal_instituto, "INSTITUTO → TANATORIO")
		sub.text = "Tanatorio · al oeste, las luces del pueblo"
		var tn: Node3D = t.tanatorio
		_put(tn.to_global(Vector3(-28, 0.2, 25)), tn.to_global(Vector3(-80, -15, 35)))
		await _secs(3.0)
	var tw: Tween = main.create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.6)
	await tw.finished
	quit()
