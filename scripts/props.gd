class_name Props
## Mallas modeladas en Blender (tools/blender_props.py → assets/props/*.glb).
## `Props.mesh("silla_madera")` devuelve la malla (con sus materiales) o null si no está.

const DIR := "res://assets/props/"
static var _cache := {}


static func mesh(name: String) -> Mesh:
	if _cache.has(name):
		return _cache[name]
	var m: Mesh = null
	var path := DIR + name + ".glb"
	if ResourceLoader.exists(path):
		var scene = load(path)
		if scene is PackedScene:
			var inst: Node = scene.instantiate()
			var st: Array = [inst]
			while not st.is_empty():
				var n: Node = st.pop_back()
				if n is MeshInstance3D and n.mesh:
					m = n.mesh
					break
				st.append_array(n.get_children())
			inst.free()
	_cache[name] = m
	return m


static func instance(name: String, parent: Node3D, pos := Vector3.ZERO, yaw := 0.0) -> MeshInstance3D:
	var m := mesh(name)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation.y = yaw
	parent.add_child(mi)
	return mi
