extends Node3D
## Pedestal donde se coloca la vaca y se carga con almas de zombies que mueren
## cerca (cualquier arma). Al llenarse, la vaca evoluciona y se puede coger.
## Se usa dos veces: pista del Tuto (juguete → patética) e iglesia (patética → sagrada).

const QuestItems = preload("res://scripts/quest_items.gd")

enum State { EMPTY, CHARGING, READY, DONE }

var accepts := "vaca_juguete"
var gives := "vaca_patetica"
var needed := 12
var radius := 10.0
var place_name := "la pista del Tuto"
var quest
var state := State.EMPTY
var count := 0
var shown: Node3D
var glow: OmniLight3D
var ring_mat: StandardMaterial3D
var t := 0.0


func _ready() -> void:
	add_to_group("interactables")
	add_to_group("soul_altar")
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.48, 0.45)
	stone.roughness = 0.95
	_part(Vector3(1.4, 0.5, 1.4), Vector3(0, 0.25, 0), stone)
	_part(Vector3(1.1, 0.2, 1.1), Vector3(0, 0.6, 0), stone)
	ring_mat = StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.7, 0.3)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.6, 0.2)
	ring_mat.emission_energy_multiplier = 0.3
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.15
	tm.outer_radius = radius
	tm.rings = 48
	ring.mesh = tm
	ring.material_override = ring_mat
	ring.position.y = 0.05
	ring.scale = Vector3(1, 0.02, 1)
	ring.visible = false
	ring.name = "Radio"
	add_child(ring)
	glow = OmniLight3D.new()
	glow.light_color = Color(1.0, 0.7, 0.35)
	glow.light_energy = 0.0
	glow.omni_range = 6.0
	glow.position.y = 1.8
	add_child(glow)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.4, 0.7, 1.4)
	cs.shape = bs
	cs.position.y = 0.35
	sb.add_child(cs)
	add_child(sb)


func _part(s: Vector3, pos: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	add_child(mi)


func _process(delta: float) -> void:
	t += delta
	if shown:
		shown.rotation.y += delta * (0.3 if state == State.CHARGING else 0.8)
		if state == State.READY:
			shown.position.y = 0.72 + sin(t * 2.0) * 0.08


func _show(id: String) -> void:
	if shown:
		shown.queue_free()
	shown = QuestItems.model(id)
	var s := 3.0 if id == "vaca_juguete" else 1.0
	shown.scale = Vector3(s, s, s)
	shown.position.y = 0.72
	add_child(shown)


func can_interact(player) -> bool:
	if state == State.CHARGING or state == State.DONE:
		return false
	if player.global_position.distance_to(global_position) > 2.6:
		return false
	return state == State.READY or (quest and quest.has(accepts))


func get_prompt(_p) -> String:
	if state == State.READY:
		return "Mantén [F] para coger " + QuestItems.NAMES[gives].to_lower()
	return "Mantén [F] para colocar " + QuestItems.NAMES[accepts].to_lower()


func is_hold() -> bool:
	return false


func interact(player) -> void:
	if state == State.READY:
		state = State.DONE
		if shown:
			shown.queue_free()
			shown = null
		glow.light_energy = 0.0
		get_node("Radio").visible = false
		quest.give(gives)
		return
	if state != State.EMPTY or not quest.has(accepts):
		return
	quest.take(accepts)
	_show(accepts)
	state = State.CHARGING
	count = 0
	get_node("Radio").visible = true
	Sfx.play3d("part_pickup", global_position, 0.0, 0.8)
	if player.hud:
		player.hud.announce("Mata zombies cerca para cargar la vaca (0/%d)" % needed)


## Lo llama quest.gd cada vez que muere un zombie
func on_kill(z, player) -> void:
	if state != State.CHARGING or z.special != "":
		return
	if z.global_position.distance_to(global_position) > radius:
		return
	count += 1
	_soul(z.global_position)
	ring_mat.emission_energy_multiplier = 0.3 + 3.0 * float(count) / needed
	glow.light_energy = 3.0 * float(count) / needed
	if count < needed:
		if player and player.hud:
			player.hud.announce("La vaca absorbe almas... (%d/%d)" % [count, needed])
		return
	# evolución
	state = State.READY
	_show(gives)
	Sfx.play3d("nuclear", global_position, -4.0, 1.5)
	if player and player.hud:
		player.hud.flash(Color(1.0, 0.85, 0.5))
		player.hud.announce("¡La vaca ha evolucionado: %s!" % QuestItems.NAMES[gives])


func _soul(from: Vector3) -> void:
	var s := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	s.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.85, 0.5)
	s.material_override = m
	get_tree().current_scene.add_child(s)
	s.global_position = from + Vector3.UP * 1.0
	var tw := s.create_tween()
	tw.tween_property(s, "global_position", global_position + Vector3.UP * 1.0, 0.6)
	tw.tween_callback(s.queue_free)
