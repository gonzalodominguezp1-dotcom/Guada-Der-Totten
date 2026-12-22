## Bola de fuego + humo + luz que dura un momento (lanzadores y MOAB)
extends Node3D

var radius := 5.0
var t := 0.0
var life := 1.2
var ball: MeshInstance3D
var smoke: MeshInstance3D
var light: OmniLight3D
var fire_m: StandardMaterial3D
var smoke_m: StandardMaterial3D


func _ready() -> void:
	fire_m = StandardMaterial3D.new()
	fire_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire_m.albedo_color = Color(2.4, 1.2, 0.35, 1.0)
	ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	ball.mesh = sm
	ball.material_override = fire_m
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	smoke_m = StandardMaterial3D.new()
	smoke_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_m.albedo_color = Color(0.12, 0.11, 0.1, 0.7)
	smoke = MeshInstance3D.new()
	smoke.mesh = sm
	smoke.material_override = smoke_m
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smoke)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.light_energy = 8.0
	light.omni_range = radius * 3.0
	add_child(light)
	life = 1.2 + radius * 0.05


func _process(delta: float) -> void:
	t += delta
	var k := t / life
	var r := radius * (0.3 + 0.7 * minf(k * 4.0, 1.0))
	ball.scale = Vector3.ONE * r * 0.7
	fire_m.albedo_color.a = clampf(1.0 - k * 2.5, 0.0, 1.0)
	smoke.scale = Vector3.ONE * r * (0.6 + k * 0.8)
	smoke.position.y = k * radius * 0.5
	smoke_m.albedo_color.a = 0.7 * clampf(1.0 - k, 0.0, 1.0) * clampf(k * 4.0, 0.0, 1.0)
	light.light_energy = 8.0 * clampf(1.0 - k * 2.0, 0.0, 1.0)
	if t >= life:
		queue_free()
