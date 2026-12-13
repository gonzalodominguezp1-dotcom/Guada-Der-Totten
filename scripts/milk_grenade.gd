extends RigidBody3D
## La Leche de Salva: granada de cartón. Si da contra el coche de Triger lo
## despierta; si no, revienta a los 1,6 s, mancha y tumba a los zombies de alrededor.

const QuestItems = preload("res://scripts/quest_items.gd")
const RADIUS := 5.0
const DAMAGE := 600.0

var quest
var thrower
var fuse := 1.6
var done := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 4
	mass = 0.4
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.1, 0.2, 0.07)
	cs.shape = bs
	add_child(cs)
	var m := QuestItems.model("leche")
	m.position.y = -0.1
	add_child(m)
	body_entered.connect(_on_body)
	angular_velocity = Vector3(randf_range(-6, 6), randf_range(-3, 3), randf_range(-6, 6))


func _physics_process(delta: float) -> void:
	fuse -= delta
	if fuse <= 0.0 and not done:
		_burst(false)


func _on_body(body: Node) -> void:
	if done:
		return
	var n: Node = body
	while n and not n.is_in_group("triger_car"):
		n = n.get_parent()
	if n:
		_burst(true)


func _burst(hit_car: bool) -> void:
	done = true
	var pos := global_position
	# cerca del coche también cuenta (salpica entero)
	if not hit_car and quest and quest.triger_car and pos.distance_to(quest.triger_car.global_position + Vector3.UP * 0.7) < 3.5:
		hit_car = true
	Sfx.play3d("splash", pos, 2.0)
	_splash_fx(pos)
	for z in get_tree().get_nodes_in_group("zombies"):
		if z.dead or z.special == "npc":
			continue
		var d: float = z.global_position.distance_to(pos)
		if d < RADIUS:
			z.apply_slip(2.0)
			z.take_hit(DAMAGE * (1.0 - d / RADIUS * 0.5), z.global_position + Vector3.UP, thrower)
	if quest:
		quest.on_grenade_burst(pos, hit_car)
	queue_free()


func _splash_fx(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 60
	p.lifetime = 0.9
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -14, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.98, 0.98, 0.96)
	mat.roughness = 0.2
	sm.material = mat
	p.mesh = sm
	get_tree().current_scene.add_child(p)
	p.global_position = pos
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)
	# charco blanco en el suelo
	var puddle := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6
	cm.bottom_radius = 1.6
	cm.height = 0.02
	puddle.mesh = cm
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.95, 0.95, 0.93)
	pm.roughness = 0.1
	puddle.material_override = pm
	get_tree().current_scene.add_child(puddle)
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 4.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	puddle.global_position = (hit["position"] if hit else pos) + Vector3.UP * 0.03
	var tw := puddle.create_tween()
	tw.tween_interval(12.0)
	tw.tween_property(puddle, "scale", Vector3(0.01, 1, 0.01), 2.0)
	tw.tween_callback(puddle.queue_free)
