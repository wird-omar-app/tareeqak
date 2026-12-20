extends SceneTree
# حدود كل ميش في ملف الكوليزر: الشل والبرامب — عشان نعرف السلم فين وماشي في أي اتجاه.
func _initialize() -> void:
	var ps: PackedScene = load("res://assets/buildings/apartment_4f_collision.glb")
	if ps == null:
		print("LOAD FAILED")
		quit(1)
		return
	var root := ps.instantiate()
	var stack: Array = [root]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D and (nd as MeshInstance3D).mesh != null:
			var mi := nd as MeshInstance3D
			var m: Mesh = mi.mesh
			var aabb: AABB = mi.global_transform * mi.get_aabb()
			var tris := 0
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				if idx != null:
					tris += (idx as PackedInt32Array).size() / 3
			print("MESH ", nd.name, " tris=", tris)
			print("   min=(%.2f,%.2f,%.2f) max=(%.2f,%.2f,%.2f)" % [aabb.position.x, aabb.position.y, aabb.position.z, aabb.end.x, aabb.end.y, aabb.end.z])
	root.free()
	quit(0)
