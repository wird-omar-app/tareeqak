extends SceneTree
var uniq := {}
var inst_total := 0
var inst_count := 0

func _tris(m: Mesh) -> int:
	var t := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx != null:
			t += (idx as PackedInt32Array).size() / 3
		else:
			var v = arr[Mesh.ARRAY_VERTEX]
			if v != null:
				t += (v as PackedVector3Array).size() / 3
	return t

func _walk(n: Node) -> void:
	if n is MeshInstance3D:
		var m: Mesh = (n as MeshInstance3D).mesh
		if m != null:
			var t := _tris(m)
			inst_total += t
			inst_count += 1
			uniq[m.get_instance_id()] = t
	for c in n.get_children():
		_walk(c)

func _initialize() -> void:
	var ps: PackedScene = load("res://assets/buildings/apartment_4f.glb")
	var root := ps.instantiate()
	_walk(root)
	var u := 0
	for k in uniq:
		u += int(uniq[k])
	print("UNIQUE_MESHES: ", uniq.size())
	print("UNIQUE_TRIS: ", u)
	print("INSTANCES: ", inst_count)
	print("INSTANCE_TRIS: ", inst_total)
	root.free()
	quit(0)
