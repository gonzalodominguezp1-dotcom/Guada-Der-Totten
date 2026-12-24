extends Node3D
## Escena principal: ambiente nocturno, pueblo, jugador, HUD, rondas
## y power-ups.

const TownGenerator = preload("res://scripts/town_generator.gd")
const PlayerScript = preload("res://scripts/player.gd")
const RoundManagerScript = preload("res://scripts/round_manager.gd")
const HudScript = preload("res://scripts/hud.gd")
const QuestScript = preload("res://scripts/quest.gd")

const TOWN_JSON := "res://data/town.json"
const POWERUP_TIME := 30.0

var town: Node3D
var player: CharacterBody3D
var hud: CanvasLayer
var rounds: Node
var flicker_t := 0.0
var powerups := {}   # nombre -> segundos restantes
var parts := {}      # piezas del Cañón de Zurraspa conseguidas
var quest: Node      # easter egg final (Triger, Lito, la vaca y Salva)
var moab: Node       # easter egg secundario: Radio de las MOAB (tanatorio)
var chirigota: Node  # easter egg secundario: cubatas con leche y fiesta en el Chiqui
var env: Environment
var in_tanatorio := false
var current_level = null     # null = pueblo; si no, tanatorio o skatepark
var mood_tween: Tween
var base_mood := {}


func _ready() -> void:
	randomize()
	_setup_input()
	_setup_environment()

	town = TownGenerator.new()
	town.name = "Town"
	add_child(town)
	town.build(TOWN_JSON)
	for wb in get_tree().get_nodes_in_group("workbench"):
		wb.game = self
	for pt in get_tree().get_nodes_in_group("portals"):
		pt.game = self
	for b in get_tree().get_nodes_in_group("bus"):
		b.game = self
	if town.tanatorio:
		town.tanatorio.visible = false
	if town.skatepark:
		town.skatepark.visible = false

	hud = HudScript.new()
	hud.name = "HUD"
	add_child(hud)

	player = PlayerScript.new()
	player.name = "Player"
	player.hud = hud
	player.game = self
	add_child(player)
	player.global_position = town.player_start + Vector3.UP * 0.2
	player.rotation.y = town.player_start_yaw
	player.died.connect(_on_player_died)

	rounds = RoundManagerScript.new()
	rounds.name = "Rounds"
	add_child(rounds)
	rounds.setup(player, town, hud, self)
	quest = QuestScript.new()
	quest.name = "Quest"
	add_child(quest)
	quest.setup(self)
	moab = load("res://scripts/moab_challenge.gd").new()
	moab.name = "Moab"
	add_child(moab)
	moab.setup(self)
	chirigota = load("res://scripts/chirigota.gd").new()
	chirigota.name = "Chirigota"
	add_child(chirigota)
	chirigota.setup(self)
	var amb := Node3D.new()
	amb.set_script(load("res://scripts/ambience.gd"))
	amb.name = "Ambiente"
	add_child(amb)
	amb.setup(town)
	rounds.start()
	Sfx.loop_2d("wind_loop", -18.0)


## [F8]: muestra dónde estás (coordenadas y zona) y lo copia al portapapeles, para
## avisar de fallos del mapa con el sitio exacto
var where_label: Label

func _where_mode() -> void:
	if not player:
		return
	if Input.is_action_just_pressed("where"):
		if where_label == null:
			var cl := CanvasLayer.new()
			cl.layer = 21
			add_child(cl)
			where_label = Label.new()
			where_label.add_theme_font_size_override("font_size", 18)
			where_label.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6))
			where_label.add_theme_color_override("font_outline_color", Color.BLACK)
			where_label.add_theme_constant_override("outline_size", 6)
			where_label.position = Vector2(16, 90)
			cl.add_child(where_label)
			where_label.visible = false
		where_label.visible = not where_label.visible
		if where_label.visible:
			DisplayServer.clipboard_set(_where_text())
	if where_label and where_label.visible:
		where_label.text = _where_text() + "   (copiado con F8)"


func _where_text() -> String:
	var p3: Vector3 = player.global_position
	var lvl := "pueblo"
	if current_level:
		lvl = String(current_level.name)
	var yaw := int(round(rad_to_deg(player.rotation.y))) % 360
	return "x=%d z=%d y=%.1f mira=%d° nivel=%s" % [roundi(p3.x), roundi(p3.z), p3.y, yaw, lvl]


## Modo tester [F10]: dinero infinito e inmortal, para probar el easter egg
var tester_label: Label

func _tester_mode() -> void:
	if not player:
		return
	if Input.is_action_just_pressed("tester"):
		player.tester = not player.tester
		if player.tester:
			player.points = 999999
		elif player.points > 50000:
			player.points = 50000
		if tester_label == null:
			var cl := CanvasLayer.new()
			cl.layer = 20
			add_child(cl)
			tester_label = Label.new()
			tester_label.text = "MODO TESTER · dinero infinito · inmortal  [F10]"
			tester_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
			tester_label.add_theme_font_size_override("font_size", 16)
			tester_label.position = Vector2(16, 64)
			cl.add_child(tester_label)
		tester_label.visible = player.tester
		if player.hud:
			player.hud.announce("Modo tester ACTIVADO" if player.tester else "Modo tester desactivado")
	if player.tester:
		player.points = 999999
		player.health = player.max_health
		if player.downed and player.has_method("_revive"):
			player._revive()


func _post_fx_follow() -> void:
	if ash and player:
		ash.global_position = player.global_position + Vector3.UP * 4.0
	_tester_mode()
	_where_mode()
	if Input.is_action_just_pressed("moab") and moab and player:
		moab.request_moab(player)
	if Input.is_action_just_pressed("toggle_fx") and post_fx:
		post_fx.visible = not post_fx.visible
		ash.emitting = post_fx.visible


func _process(delta: float) -> void:
	_post_fx_follow()
	flicker_t += delta
	if player:
		var lvl = null
		for l in [town.tanatorio, town.skatepark, quest.arena if quest else null]:
			if l and l.contains(player.global_position):
				lvl = l
		if lvl != current_level:
			_set_level(lvl)
	for l in town.lamps:
		var light: OmniLight3D = l["light"]
		match l["mode"]:
			"flicker":
				var v := sin(flicker_t * l["speed"]) + sin(flicker_t * l["speed"] * 2.7 + 1.3)
				light.light_energy = l["base"] * (0.15 if v > 1.3 else 1.0)
			"dying":
				light.light_energy = l["base"] * (0.0 if randf() < 0.08 else 0.55)
	if not powerups.is_empty():
		for k in powerups.keys():
			powerups[k] -= delta
			if powerups[k] <= 0.0:
				powerups.erase(k)
		hud.set_powerups(powerups)


## Cambio de nivel (portales): solo se dibuja el sitio donde estás
func _set_level(lvl) -> void:
	current_level = lvl
	for c in town.get_children():
		if c is Node3D:
			c.visible = (c == lvl) if lvl != null else not (c == town.tanatorio or c == town.skatepark or (quest and c == quest.arena))
	set_tanatorio_mood(lvl != null and (lvl == town.tanatorio or (quest and lvl == quest.arena)))
	if lvl != null and lvl == town.skatepark:
		lvl.on_enter()


## Al cruzar el portal: en el tanatorio, niebla espesa, colores apagados y
## solo se dibuja ese nivel (y al volver, al revés).
func set_tanatorio_mood(on: bool) -> void:
	in_tanatorio = on
	if mood_tween:
		mood_tween.kill()
	mood_tween = create_tween().set_parallel(true)
	var target := {"fog_density": 0.045, "fog_light_color": Color(0.06, 0.11, 0.08),
		"ambient_light_energy": base_mood["ambient_light_energy"] * 0.45, "adjustment_saturation": 0.5,
		"adjustment_brightness": 0.85} if on else base_mood
	for k in target:
		mood_tween.tween_property(env, k, target[k], 1.5)


## Niebla espesa durante los trayectos del autobús (tapa el pueblo de fondo)
func set_travel_fog(on: bool) -> void:
	if in_tanatorio:
		return
	if mood_tween:
		mood_tween.kill()
	mood_tween = create_tween().set_parallel(true)
	var dens: float = base_mood["fog_density"]
	mood_tween.tween_property(env, "fog_density", maxf(dens * 3.5, 0.05) if on else dens, 2.0)


# ---------------------------------------------------------------- power-ups

func collect_part(part: String) -> void:
	if quest and quest.handles(part):
		quest.give(part)
		return
	parts[part] = true
	var names := {"calzoncillo": "EL CALZONCILLO SUCIO", "tele": "LA TELE DE TUBO", "canon": "EL CAÑÓN", "pepino": "EL PEPINO"}
	hud.announce("¡Has encontrado %s!" % names.get(part, part))
	hud.set_parts(parts)


## Para el easter egg: cada zombie que muere (lo llama la ronda)
func on_zombie_killed(z) -> void:
	if town.skatepark:
		town.skatepark.on_zombie_killed(z, player)
	if quest:
		quest.on_zombie_killed(z)


func instakill_active() -> bool:
	return powerups.has("insta_kill")


func double_points_active() -> bool:
	return powerups.has("double_points")


func activate_powerup(kind: String) -> void:
	match kind:
		"max_ammo":
			player.refill_all_ammo()
			hud.announce("¡MUNICIÓN MÁXIMA!")
		"insta_kill":
			powerups["insta_kill"] = POWERUP_TIME
			hud.announce("¡MUERTE INSTANTÁNEA!")
		"double_points":
			powerups["double_points"] = POWERUP_TIME
			hud.announce("¡PUNTOS DOBLES!")
		"nuke":
			hud.flash()
			hud.announce("¡KABOOM!")
			rounds.kill_all()
			player.add_points(400)
	hud.set_powerups(powerups)


# ---------------------------------------------------------------- partida

func _unhandled_input(event: InputEvent) -> void:
	if player and player.dead:
		if event is InputEventKey and event.pressed and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
			get_tree().reload_current_scene()


func _on_player_died() -> void:
	hud.show_game_over(rounds.round_num)


func _setup_input() -> void:
	_add_key("move_forward", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("jump", KEY_SPACE)
	_add_key("sprint", KEY_SHIFT)
	_add_key("reload", KEY_R)
	_add_key("interact", KEY_F)
	_add_key("melee", KEY_V)
	_add_key("zurraspa_special", KEY_G)
	_add_key("throw_grenade", KEY_Q)
	_add_key("toggle_fx", KEY_F9)
	_add_key("tester", KEY_F10)
	_add_key("moab", KEY_B)
	_add_key("where", KEY_F8)
	_add_key("weapon_1", KEY_1)
	_add_key("weapon_2", KEY_2)
	_add_mouse("shoot", MOUSE_BUTTON_LEFT)
	_add_mouse("aim", MOUSE_BUTTON_RIGHT)
	_add_mouse("melee", MOUSE_BUTTON_MIDDLE)


func _add_key(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)


func _add_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


## Pasada final de color (viñeta, grano, gradación) y ceniza flotando alrededor
## del jugador. Se quita con [F9] si el PC va justo.
var post_fx: CanvasLayer
var ash: CPUParticles3D


func _setup_post_fx() -> void:
	post_fx = CanvasLayer.new()
	post_fx.name = "PostFX"
	post_fx.layer = -1
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/post_fx.gdshader")
	rect.material = sm
	post_fx.add_child(rect)
	add_child(post_fx)
	ash = CPUParticles3D.new()
	ash.name = "Ceniza"
	ash.amount = 220
	ash.lifetime = 9.0
	ash.preprocess = 9.0
	ash.local_coords = false
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ash.emission_box_extents = Vector3(22, 6, 22)
	ash.direction = Vector3(0.3, -1, 0.2)
	ash.spread = 25.0
	ash.gravity = Vector3(0.15, -0.25, 0.05)
	ash.initial_velocity_min = 0.1
	ash.initial_velocity_max = 0.5
	ash.scale_amount_min = 0.5
	ash.scale_amount_max = 1.2
	var qm := QuadMesh.new()
	qm.size = Vector2(0.05, 0.05)
	var am := StandardMaterial3D.new()
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	am.albedo_color = Color(1.0, 0.55, 0.25)
	am.emission_enabled = true
	am.emission = Color(1.0, 0.45, 0.15)
	am.emission_energy_multiplier = 2.0
	qm.material = am
	ash.mesh = qm
	add_child(ash)


func _setup_environment() -> void:
	env = Environment.new()
	var compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.015, 0.025, 0.055)
	sky_mat.sky_horizon_color = Color(0.07, 0.10, 0.15)
	sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.02)
	sky_mat.ground_horizon_color = Color(0.09, 0.1, 0.12)
	sky_mat.sun_angle_max = 2.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.04
	env.fog_enabled = true
	env.fog_light_color = Color(0.07, 0.10, 0.15)
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.78
	env.adjustment_contrast = 1.08

	if compat:
		# OpenGL: sin iluminación global ni niebla volumétrica → más luz ambiente
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.30, 0.38, 0.58)
		env.ambient_light_energy = 0.68
		env.tonemap_exposure = 1.45
		env.fog_density = 0.016
		env.adjustment_brightness = 1.05
	else:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 1.4
		env.tonemap_exposure = 1.3
		env.ssao_enabled = true
		env.ssr_enabled = true
		env.sdfgi_enabled = true
		env.fog_density = 0.012
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.02
		env.volumetric_fog_albedo = Color(0.75, 0.77, 0.8)
		env.volumetric_fog_length = 70.0

	base_mood = {"fog_density": env.fog_density, "fog_light_color": env.fog_light_color,
		"ambient_light_energy": env.ambient_light_energy, "adjustment_saturation": env.adjustment_saturation,
		"adjustment_brightness": env.adjustment_brightness}
	# más cine, estilo WaW/BO3: tonemap ACES, bloom de las luces fuertes (ojos, farolas)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure *= 1.1
	env.glow_intensity = 0.9
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_setup_post_fx()

	var moon := DirectionalLight3D.new()
	moon.name = "Luna"
	moon.light_color = Color(0.52, 0.64, 1.0)
	moon.light_energy = 0.7
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 80.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	moon.directional_shadow_blend_splits = true
	moon.shadow_blur = 1.4
	moon.shadow_bias = 0.04
	moon.shadow_normal_bias = 1.2
	moon.rotation_degrees = Vector3(-50, 35, 0)
	add_child(moon)
