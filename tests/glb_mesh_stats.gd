extends SceneTree
func _initialize() -> void:
	var p := OS.get_environment("GLB")
	var ps = load(p)
	var root = ps.instantiate()
	var uniq := {}
	var inst := {}
	var stack: Array = [root]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D and nd.mesh != null:
			var m: Mesh = nd.mesh
			var tris := 0
			for s in m.get_surface_count():
				var arr = m.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				if idx != null:
					tris += int(idx.size()) / 3
				else:
					var v = arr[Mesh.ARRAY_VERTEX]
					if v != null:
						tris += int(v.size()) / 3
			var key := m.resource_path if m.resource_path != "" else str(m.get_instance_id())
			uniq[key] = tris
			inst[key] = int(inst.get(key, 0)) + 1
	var tot_uniq := 0
	var tot_rendered := 0
	var rows := []
	for k in uniq.keys():
		tot_uniq += int(uniq[k])
		tot_rendered += int(uniq[k]) * int(inst[k])
		rows.append([String(k), int(uniq[k]), int(inst[k]), int(uniq[k]) * int(inst[k])])
	rows.sort_custom(func(a, b): return int(a[3]) > int(b[3]))
	print("UNIQ_MESHES=", uniq.size(), " TRI_UNIQUE=", tot_uniq, " TRI_RENDERED=", tot_rendered)
	for i in mini(12, rows.size()):
		print("  ", str(rows[i][0]).substr(maxi(0, str(rows[i][0]).length() - 34)), " tris=", int(rows[i][1]), " x", int(rows[i][2]), " = ", int(rows[i][3]))
	quit(0)
