extends SceneTree
var tris := 0
var meshes := 0
var tex := {}

func _walk(n: Node) -> void:
	if n is MeshInstance3D:
		meshes += 1
		var m: Mesh = (n as MeshInstance3D).mesh
		if m != null:
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				if idx != null:
					tris += (idx as PackedInt32Array).size() / 3
				var mat := m.surface_get_material(s)
				if mat is StandardMaterial3D:
					var sm := mat as StandardMaterial3D
					if sm.albedo_texture != null:
						tex[sm.albedo_texture.resource_path] = true
	for c in n.get_children():
		_walk(c)

func _initialize() -> void:
	var ps: PackedScene = load("res://assets/buildings/apartment_4f.glb")
	if ps == null:
		print("LOAD FAILED")
		quit(1)
		return
	var root := ps.instantiate()
	_walk(root)
	print("MESHES: ", meshes)
	print("TRIS: ", tris)
	print("TEXTURES: ", tex.size())
	var keys := tex.keys()
	keys.sort()
	for k in keys:
		print("  tex ", k)
	root.free()
	quit(0)
