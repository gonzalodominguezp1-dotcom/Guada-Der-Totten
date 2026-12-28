extends SceneTree
## Recorrido por los edificios modelados en Blender (tools/blender_buildings.py) (cortes de cámara, los pasos se disparan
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


func _lm(name: String) -> Node3D:
	return t.landmark_nodes.get(name)


func _shot(title_txt: String, sub_txt: String, ref: Node3D, e0: Vector3, e1: Vector3, l0: Vector3, l1: Vector3, secs: float, lvl = null) -> void:
	var g0: Vector3 = ref.to_global(e0) if ref else e0
	var g1: Vector3 = ref.to_global(e1) if ref else e1
	var h0: Vector3 = ref.to_global(l0) if ref else l0
	var h1: Vector3 = ref.to_global(l1) if ref else l1
	await _cut(title_txt, sub_txt, g0, h0, lvl)
	await _pan(g0, g1, h0, h1, secs)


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
	var ay := _lm("ayuntamiento")
	if ay:
		await _shot("AYUNTAMIENTO", "Sillería, balcón corrido de forja y espadaña con reloj", ay,
			Vector3(9.0, 0, 18.0), Vector3(-6.0, 0, 15.0), Vector3(0, 5.5, -4), Vector3(0, 6.0, -4), 5.0)
	var ig := _lm("iglesia")
	if ig:
		await _shot("IGLESIA DE SAN JUAN BAUTISTA", "Torre de tres cuerpos con pináculos y puerta de arquivoltas", ig,
			Vector3(5.0, 0, 15.0), Vector3(-1.0, 0, 11.0), Vector3(-4.5, 12.0, -3.0), Vector3(-4.5, 18.0, -3.0), 5.0)
		await _shot("", "Nave encalada con contrafuertes de granito", ig,
			Vector3(15.0, 0, 3.0), Vector3(15.0, 0, -12.0), Vector3(-2.0, 9.0, -14.0), Vector3(0.0, 7.0, -30.0), 4.0)
	var po := _lm("polideportivo")
	if po:
		await _shot("POLIDEPORTIVO MUNICIPAL", "Bloque de hormigón, franja de ventanas amarillas y puertas rojas", po,
			Vector3(-30.0, 0, 20.0), Vector3(-12.0, 0, 18.0), Vector3(-6.0, 4.0, -12.0), Vector3(6.0, 4.0, -12.0), 5.0)
	await _shot("CASA DE LA JUVENTUD", "Revoco ocre, faldón de chapa roja y entrada acristalada", null,
		Vector3(-74.0, t.gy(Vector2(-74, -180)), -181.0), Vector3(-58.0, t.gy(Vector2(-58, -180)), -181.0),
		Vector3(-60.0, 3.5, -160.0), Vector3(-66.0, 3.5, -160.0), 5.0)
	var la := _lm("lantica")
	if la:
		await _shot("L'ANTICA", "Ladrillo ocre, paños de piedra, alero de madera y balcón de la esquina", la,
			Vector3(15.0, 0, 11.0), Vector3(4.0, 0, 13.0), Vector3(2.0, 3.2, -4.0), Vector3(4.0, 3.5, -4.0), 5.0)
	var tn = t.tanatorio
	if tn:
		var ed: Node3D = tn.find_child("Edificio", true, false)
		await _shot("TANATORIO", "Aplacado beige, carpintería bronce y porche de columnas", ed,
			Vector3(-24.0, 0, 8.0), Vector3(-18.0, 0, -3.0), Vector3(-8.0, 2.2, 0.0), Vector3(-9.0, 2.2, 0.0), 5.0, tn)
	var tw: Tween = main.create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.6)
	await tw.finished
	quit()
