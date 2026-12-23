## Ambiente lúgubre: bidones ardiendo por las calles (luz naranja que parpadea y
## pavesas) y algún resplandor verde (perks y portal). Solo decorado, sin colisión.
extends Node3D

var lights: Array = []
var t := 0.0


func setup(town) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 726
	var picked: Array = []
	var zones := ["avenida", "lantica", "plaza", "instituto", "poli", "segundo"]
	var idx := range(town.spawn_points.size())
	idx.shuffle()
	for i in idx:
		if picked.size() >= 9:
			break
		if not (town.spawn_zones[i] in zones):
			continue
		var p: Vector3 = town.spawn_points[i]
		var ok := true
		for q in picked:
			if q.distance_to(p) < 45.0:
				ok = false
				break
		if ok:
			picked.append(p)
	for p in picked:
		_barrel(p + Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5)), rng)
	_accents(town)


## Luces de acento por zona (ambiente oscuro con pinceladas de color): focos fríos en el
## instituto, luz cálida en la fachada de la iglesia y en L'Antica, verde en Segundo Guada
## (farolas de urbanización) y relleno tenue para que nada quede en negro absoluto.
func _accents(town) -> void:
	var specs := {
		"lantica": [[Vector3(-4, 3.2, 4.5), Color(1.0, 0.55, 0.25), 3.0, 11.0], [Vector3(5, 3.2, 4.5), Color(1.0, 0.45, 0.2), 2.6, 10.0]],
		"instituto": [[Vector3(0, 6.0, 14.0), Color(0.55, 0.7, 1.0), 3.2, 22.0], [Vector3(-18, 5.0, 10.0), Color(0.5, 0.65, 1.0), 2.4, 18.0], [Vector3(18, 5.0, 10.0), Color(0.5, 0.65, 1.0), 2.4, 18.0]],
		"iglesia": [[Vector3(-6, 1.0, 4.0), Color(1.0, 0.62, 0.3), 3.5, 16.0], [Vector3(0, 9.0, -6.0), Color(0.6, 0.75, 1.0), 1.6, 20.0]],
		"colegio": [[Vector3(0, 5.0, 12.0), Color(0.55, 0.7, 1.0), 2.4, 18.0]],
		"polideportivo": [[Vector3(0, 6.0, 15.0), Color(0.6, 0.95, 0.7), 2.6, 20.0]],
		"casa_wawa": [[Vector3(0, 3.5, 5.0), Color(0.6, 1.0, 0.7), 1.8, 12.0]],
		"sala_groove": [[Vector3(-1, 3.0, 3.0), Color(0.55, 0.3, 1.0), 2.2, 10.0]],
	}
	for key in specs:
		var lm: Node3D = town.landmark_nodes.get(key)
		if lm == null:
			continue
		for sp in specs[key]:
			var l := OmniLight3D.new()
			l.light_color = sp[1]
			l.light_energy = sp[2]
			l.omni_range = sp[3]
			l.omni_attenuation = 1.4
			l.shadow_enabled = false
			l.distance_fade_enabled = true
			l.distance_fade_begin = 90.0
			l.distance_fade_length = 20.0
			lm.add_child(l)
			l.position = sp[0]


func _barrel(p: Vector3, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	add_child(n)
	n.global_position = p
	var rust := StandardMaterial3D.new()
	rust.albedo_color = Color(0.28, 0.13, 0.07)
	rust.roughness = 0.9
	rust.metallic = 0.4
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 0.3
	cm.height = 0.9
	body.mesh = cm
	body.material_override = rust
	body.position.y = 0.45
	n.add_child(body)
	# llamas: conos de luz aditivos que bailan
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire.albedo_color = Color(1.6, 0.6, 0.15, 0.7)
	for k in 3:
		var f := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = 0.0
		fm.bottom_radius = 0.22 - k * 0.05
		fm.height = 0.6 + k * 0.15
		f.mesh = fm
		f.material_override = fire
		f.position = Vector3(rng.randf_range(-0.06, 0.06), 1.15 + k * 0.05, rng.randf_range(-0.06, 0.06))
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.set_meta("flame", k)
		n.add_child(f)
	# pavesas
	var em := CPUParticles3D.new()
	em.amount = 24
	em.lifetime = 2.2
	em.position.y = 1.2
	em.direction = Vector3.UP
	em.spread = 25.0
	em.initial_velocity_min = 0.6
	em.initial_velocity_max = 1.4
	em.gravity = Vector3(0.15, 0.3, 0)
	em.scale_amount_min = 0.02
	em.scale_amount_max = 0.045
	var em_mesh := QuadMesh.new()
	em_mesh.size = Vector2(1, 1)
	var em_mat := StandardMaterial3D.new()
	em_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	em_mat.albedo_color = Color(2.0, 0.8, 0.2)
	em_mesh.material = em_mat
	em.mesh = em_mesh
	n.add_child(em)
	# columna de humo negro que sube y se deshace
	var sm := CPUParticles3D.new()
	sm.amount = 14
	sm.lifetime = 6.0
	sm.preprocess = 6.0
	sm.position.y = 1.6
	sm.direction = Vector3.UP
	sm.spread = 12.0
	sm.initial_velocity_min = 0.7
	sm.initial_velocity_max = 1.2
	sm.gravity = Vector3(0.25, 0.15, 0.1)
	sm.scale_amount_min = 0.8
	sm.scale_amount_max = 2.4
	var sg := Gradient.new()
	sg.set_color(0, Color(1, 1, 1, 1))
	sg.set_color(1, Color(1, 1, 1, 0))
	var st := GradientTexture2D.new()
	st.gradient = sg
	st.fill = GradientTexture2D.FILL_RADIAL
	st.fill_from = Vector2(0.5, 0.5)
	st.fill_to = Vector2(0.5, 0.0)
	var smm := StandardMaterial3D.new()
	smm.albedo_texture = st
	smm.albedo_color = Color(0.08, 0.075, 0.07, 0.35)
	smm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sq := QuadMesh.new()
	sq.size = Vector2(1, 1)
	sq.material = smm
	sm.mesh = sq
	n.add_child(sm)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.18)
	l.light_energy = 2.4
	l.omni_range = 9.0
	l.omni_attenuation = 1.3
	l.position.y = 1.5
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	l.distance_fade_length = 15.0
	n.add_child(l)
	lights.append([l, n, rng.randf() * 10.0])


func _process(delta: float) -> void:
	t += delta
	for e in lights:
		var l: OmniLight3D = e[0]
		var ph: float = e[2]
		l.light_energy = 2.0 + 0.6 * sin(t * 13.0 + ph) * sin(t * 7.3 + ph * 2.0) + 0.3 * sin(t * 29.0 + ph)
		for f in (e[1] as Node3D).get_children():
			if f.has_meta("flame"):
				var k: int = f.get_meta("flame")
				f.scale = Vector3(1.0, 0.85 + 0.3 * absf(sin(t * (9.0 + k * 3.0) + ph + k)), 1.0)
