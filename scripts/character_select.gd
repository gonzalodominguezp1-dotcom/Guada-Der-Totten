extends CanvasLayer
## Elegir protagonista al empezar (Duyu, Yuintas, Señor Peralta o Diablo).
## Pausa el juego hasta elegir.

var quest


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.02, 0.92)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 18)
	add_child(box)
	var title := Label.new()
	title.text = "GUADA DER TOTTEN"
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", Color(0.75, 0.06, 0.03))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Elige tu personaje"
	sub.add_theme_font_size_override("font_size", 30)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var colors := [Color(0.25, 0.45, 0.8), Color(0.3, 0.65, 0.3), Color(0.6, 0.45, 0.2), Color(0.7, 0.12, 0.1)]
	for i in quest.CHARACTERS.size():
		var n: String = quest.CHARACTERS[i]
		var b := Button.new()
		b.text = n.to_upper()
		b.custom_minimum_size = Vector2(240, 120)
		b.add_theme_font_size_override("font_size", 30)
		var sb := StyleBoxFlat.new()
		sb.bg_color = colors[i].darkened(0.35)
		sb.set_border_width_all(3)
		sb.border_color = colors[i]
		sb.set_corner_radius_all(8)
		b.add_theme_stylebox_override("normal", sb)
		var sh := sb.duplicate() as StyleBoxFlat
		sh.bg_color = colors[i]
		b.add_theme_stylebox_override("hover", sh)
		b.pressed.connect(_pick.bind(n))
		row.add_child(b)
	var hint := Label.new()
	hint.text = "(o pulsa 1, 2, 3 o 4)"
	hint.add_theme_font_size_override("font_size", 20)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		var k: int = event.keycode - KEY_1
		if k >= 0 and k < quest.CHARACTERS.size():
			_pick(quest.CHARACTERS[k])


func _pick(n: String) -> void:
	quest.set_character(n)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()
