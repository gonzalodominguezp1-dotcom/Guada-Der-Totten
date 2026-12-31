## Easter egg secundario: la Chirigota de los Cubatas con Leche (diseño de un colega).
##
## Hay 3 cubatas con leche escondidos (plaza junto a la máquina de Double Tap,
## Segundo Guada en casa de Mr Fran y el skatepark). Se cogen con [F] sin que salga
## ningún aviso. Con los tres, en la charanga de la terraza trasera del Chiqui se
## monta la fiesta: suena una charanga (música original), salen zombies músicos y
## todos los zombies dejan de atacar, van al Chiqui y bailan en corro cantando
## "lo-lo-lo" hasta que acaba la música. Solo pasa una vez por partida.
extends Node

const CHARANGA_POS := Vector3(-1.3, 0.0, -20.0)    # en coordenadas del bar
const MUSICIAN_SPOTS := [Vector3(-4.2, 0.0, -19.6), Vector3(1.6, 0.0, -20.1), Vector3(-2.4, 0.0, -20.5), Vector3(0.0, 0.0, -20.6)]

var game
var town
var found := {}                 # "plaza", "fran", "skate" -> true
var done := false
var playing := false
var party_center := Vector3.ZERO
var music: AudioStreamPlayer
var musicians: Array = []
var stand: Node3D


func setup(g) -> void:
	game = g
	town = g.town
	_place("plaza", _plaza_spot())
	_place("fran", _fran_spot())
	_place("skate", _skate_spot())
	if town.bar:
		stand = CharangaSpot.new()
		stand.chiri = self
		town.bar.add_child(stand)
		stand.position = CHARANGA_POS


func _plaza_spot() -> Variant:
	var ay: Node3D = town.landmark_nodes.get("ayuntamiento")
	if ay == null:
		return null
	# junto a la máquina de Double Tap, al pie, por detrás
	return ay.to_global(Vector3(-5.55, 0.0, 2.95))


## Casa de Mr Fran en Segundo Guada. Hasta saber cuál es: la de al lado de la de Wawa.
func _fran_spot() -> Variant:
	var w: Node3D = town.landmark_nodes.get("casa_wawa")
	if w == null:
		return null
	var p: Vector3 = w.to_global(Vector3(-11.5, 0.0, 1.2))
	p.y = town.gy(Vector2(p.x, p.z))
	return p


func _skate_spot() -> Variant:
	var sp = town.skatepark
	if sp == null:
		return null
	return sp.to_global(Vector3(5.0, 0.0, -15.0))


func _place(key: String, pos) -> void:
	if pos == null:
		return
	var c := Cubata.new()
	c.chiri = self
	c.key = key
	game.add_child(c)
	c.global_position = pos


func pick(key: String) -> void:
	found[key] = true
	Sfx.play("part_pickup", -6.0, 1.2)
	game.hud.flash(Color(0.95, 0.95, 0.9))


func has_all() -> bool:
	return found.size() >= 3


# ---------------------------------------------------------------- fiesta

func start_party() -> void:
	if done or not has_all():
		return
	done = true
	playing = true
	party_center = town.bar.to_global(Vector3(-1.0, 0.0, -17.0))
	music = AudioStreamPlayer.new()
	music.stream = Sfx.get_stream("charanga")
	music.volume_db = -3.0
	add_child(music)
	music.finished.connect(_end_party)
	music.play()
	game.hud.announce("¡LA CHIRIGOTA DE LOS CUBATAS CON LECHE!")
	game.hud.subtitle("", "¡Fiesta en el Chiqui! Los zombies se han venido arriba", 5.0)
	for p in MUSICIAN_SPOTS:
		var z = load("res://scripts/zombie.gd").new()
		z.player = game.player
		z.manager = game.rounds
		z.uncounted = true
		z.no_drop = true
		z.max_health = 99999.0
		game.rounds.get_parent().add_child(z)
		z.global_position = town.bar.to_global(p)
		z.skip_rise()
		z.hold()
		_give_instrument(z, musicians.size())
		musicians.append(z)


func _give_instrument(z, k: int) -> void:
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.95, 0.75, 0.25)
	brass.metallic = 0.9
	brass.roughness = 0.25
	var inst := Node3D.new()
	z.add_child(inst)
	inst.position = Vector3(0.0, 1.35, -0.35)
	if k % 2 == 0:
		# trompeta
		var tube := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.02
		cm.height = 0.45
		tube.mesh = cm
		tube.material_override = brass
		tube.rotation.x = PI * 0.5
		inst.add_child(tube)
		var bell := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.09
		bm.bottom_radius = 0.02
		bm.height = 0.14
		bell.mesh = bm
		bell.material_override = brass
		bell.rotation.x = -PI * 0.5
		bell.position = Vector3(0, 0, -0.28)
		inst.add_child(bell)
	else:
		# bombo con maza
		var drum := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = 0.28
		dm.bottom_radius = 0.28
		dm.height = 0.22
		drum.mesh = dm
		var red := StandardMaterial3D.new()
		red.albedo_color = Color(0.75, 0.08, 0.06)
		drum.material_override = red
		drum.rotation.x = PI * 0.5
		drum.position = Vector3(0, -0.35, 0.05)
		inst.add_child(drum)


func _process(delta: float) -> void:
	if not playing:
		return
	for z in get_tree().get_nodes_in_group("zombies"):
		if z.dead or z in musicians or z.special != "":
			continue
		z.party_center = party_center
	# los músicos se mueven al ritmo
	var t := Time.get_ticks_msec() / 1000.0
	for i in musicians.size():
		var m = musicians[i]
		if is_instance_valid(m) and not m.dead:
			m.visual.position.y = absf(sin(t * 2.2 * PI + i)) * 0.08


func _end_party() -> void:
	playing = false
	for z in get_tree().get_nodes_in_group("zombies"):
		if not z.dead:
			z.party_center = null
	for m in musicians:
		if is_instance_valid(m):
			m.queue_free()
	musicians.clear()
	game.hud.announce("Se acabó la fiesta...")


# ---------------------------------------------------------------- objetos

## Cubata con leche: vaso alto, líquido blanco, hielo y pajita. Sin aviso en pantalla.
class Cubata extends StaticBody3D:
	var chiri
	var key := ""

	func _ready() -> void:
		add_to_group("interactables")
		add_to_group("cubata")
		collision_layer = 0
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.85, 0.92, 0.95, 0.3)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.roughness = 0.05
		var milk := StandardMaterial3D.new()
		milk.albedo_color = Color(0.95, 0.93, 0.86)
		milk.roughness = 0.3
		var straw := StandardMaterial3D.new()
		straw.albedo_color = Color(0.9, 0.15, 0.2)
		var ice := StandardMaterial3D.new()
		ice.albedo_color = Color(0.9, 0.97, 1.0, 0.6)
		ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var g := MeshInstance3D.new()
		var gm := CylinderMesh.new()
		gm.top_radius = 0.045
		gm.bottom_radius = 0.04
		gm.height = 0.16
		g.mesh = gm
		g.material_override = glass
		g.position.y = 0.08
		add_child(g)
		var m := MeshInstance3D.new()
		var mm := CylinderMesh.new()
		mm.top_radius = 0.04
		mm.bottom_radius = 0.036
		mm.height = 0.12
		m.mesh = mm
		m.material_override = milk
		m.position.y = 0.065
		add_child(m)
		for k in 2:
			var c := MeshInstance3D.new()
			var cb := BoxMesh.new()
			cb.size = Vector3(0.025, 0.025, 0.025)
			c.mesh = cb
			c.material_override = ice
			c.position = Vector3(-0.012 + k * 0.024, 0.13, 0.005 * k)
			c.rotation.y = 0.4 * k
			add_child(c)
		var s := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.004
		sm.bottom_radius = 0.004
		sm.height = 0.2
		s.mesh = sm
		s.material_override = straw
		s.position = Vector3(0.015, 0.16, 0)
		s.rotation.z = -0.25
		add_child(s)
		# cubata de Blender (tools/blender_items.py)
		if Props.mesh("item_cubata"):
			for c in get_children():
				if c is MeshInstance3D:
					c.visible = false
			Props.instance("item_cubata", self)

	func can_interact(player) -> bool:
		return player.global_position.distance_to(global_position) < 1.6

	func get_prompt(_p) -> String:
		return ""        # secreto: sin aviso

	func is_hold() -> bool:
		return false

	func interact(_p) -> void:
		chiri.pick(key)
		queue_free()


## La charanga del Chiqui: con los tres cubatas empieza la fiesta
class CharangaSpot extends Area3D:
	var chiri

	func _ready() -> void:
		add_to_group("interactables")
		collision_layer = 0
		collision_mask = 0

	func can_interact(player) -> bool:
		return chiri.has_all() and not chiri.done and player.global_position.distance_to(global_position) < 3.0

	func get_prompt(_p) -> String:
		return "Pulsa [F] para dejar los tres cubatas en la charanga"

	func is_hold() -> bool:
		return false

	func interact(_p) -> void:
		chiri.start_party()
