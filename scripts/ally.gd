extends CharacterBody3D
## Lito: aliado en la pelea de la plaza (dispara a los zombies que tenga cerca)
## y, al acabar, se marcha con la botella de vino.

const QuestItems = preload("res://scripts/quest_items.gd")

var player
var who := "LITO"
var fighting := true
var leaving := false
var leave_dir := Vector3.FORWARD
var leave_t := 0.0
var shoot_cd := 0.8
var walk_t := 0.0
var legs: Array = []
var bottle: Node3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	_build()


func _m(c: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _box(p: Node3D, s: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	p.add_child(mi)
	return mi


## Chaval de barrio: chándal, gorra y la botella en la mano
func _build() -> void:
	var skin := _m(Color(0.86, 0.66, 0.52))
	var jacket := _m(Color(0.1, 0.35, 0.2))
	var pants := _m(Color(0.12, 0.12, 0.15))
	var capm := _m(Color(0.85, 0.85, 0.85))
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.12, 0.9, 0)
		add_child(leg)
		_box(leg, Vector3(0.17, 0.88, 0.2), Vector3(0, -0.45, 0), pants)
		_box(leg, Vector3(0.18, 0.1, 0.3), Vector3(0, -0.88, -0.04), _m(Color(0.95, 0.95, 0.95)))
		legs.append(leg)
	_box(self, Vector3(0.46, 0.62, 0.26), Vector3(0, 1.22, 0), jacket)
	for side in [-1.0, 1.0]:
		_box(self, Vector3(0.12, 0.6, 0.14), Vector3(side * 0.3, 1.2, 0), jacket)
	_box(self, Vector3(0.24, 0.26, 0.24), Vector3(0, 1.68, 0), skin)
	_box(self, Vector3(0.26, 0.08, 0.28), Vector3(0, 1.84, 0.0), capm)
	_box(self, Vector3(0.24, 0.03, 0.14), Vector3(0, 1.81, -0.18), capm)
	if load("res://scripts/zombie.gd").add_face(self, "lito", Vector3(0, 1.68, -0.125), Vector2(0.23, 0.27), false) == null:
		for x in [-0.06, 0.06]:
			_box(self, Vector3(0.04, 0.03, 0.02), Vector3(x, 1.7, -0.125), _m(Color(0.05, 0.05, 0.05)))
	bottle = QuestItems.model("vino")
	bottle.position = Vector3(0.32, 0.8, -0.1)
	add_child(bottle)
	var tag := Label3D.new()
	tag.text = who
	tag.font_size = 44
	tag.pixel_size = 0.005
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color(0.6, 1.0, 0.6)
	tag.outline_size = 8
	tag.outline_modulate = Color.BLACK
	tag.position.y = 2.2
	add_child(tag)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0
	var move := Vector3.ZERO
	if leaving:
		leave_t += delta
		move = leave_dir * 3.0
		if leave_t > 7.0:
			queue_free()
			return
	elif player and fighting:
		var to: Vector3 = player.global_position - global_position
		to.y = 0
		if to.length() > 4.0:
			move = to.normalized() * 4.5
		shoot_cd -= delta
		if shoot_cd <= 0.0:
			shoot_cd = 0.55
			_shoot()
	velocity.x = move.x
	velocity.z = move.z
	move_and_slide()
	if move.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-move.x, -move.z), 0.15)
		walk_t += delta * 9.0
	for i in legs.size():
		legs[i].rotation.x = sin(walk_t + i * PI) * 0.5 if move.length() > 0.1 else 0.0


func _shoot() -> void:
	var best = null
	var bd := 22.0
	for z in get_tree().get_nodes_in_group("zombies"):
		if z.dead or z.special == "npc":
			continue
		var d: float = z.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = z
	if best == null:
		return
	var from := global_position + Vector3.UP * 1.4
	var to: Vector3 = best.global_position + Vector3.UP * 1.3
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return
	var d := to - from
	rotation.y = atan2(-d.x, -d.z)
	best.take_hit(90.0, to, null)
	Sfx.play3d("pistol_shot", from, -6.0, 1.15)
	_tracer(from, to)


func _tracer(a: Vector3, b: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.9, 0.5)
	im.surface_begin(Mesh.PRIMITIVE_LINES, m)
	im.surface_add_vertex(a)
	im.surface_add_vertex(b)
	im.surface_end()
	mi.mesh = im
	get_tree().current_scene.add_child(mi)
	get_tree().create_timer(0.06).timeout.connect(mi.queue_free)


## Se va andando con la botella
func leave(dir: Vector3) -> void:
	fighting = false
	leaving = true
	leave_dir = Vector3(dir.x, 0, dir.z).normalized()
