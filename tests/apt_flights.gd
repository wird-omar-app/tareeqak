extends SceneTree
func _initialize() -> void:
	var ps = load("res://assets/buildings/apartment_4f.glb")
	var root = ps.instantiate()
	var shell: MeshInstance3D = null
	var stack: Array = [root]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D and String(nd.name).contains("solid"):
			shell = nd
			break
	var verts := PackedVector3Array()
	for s in shell.mesh.get_surface_count():
		var arr = shell.mesh.surface_get_arrays(s)
		var v = arr[Mesh.ARRAY_VERTEX]
		if v != null:
			for p in v:
				verts.append(p)
	for band in [[0.0, 2.9], [3.6, 6.5], [6.6, 9.5], [9.6, 12.5]]:
		var y0: float = band[0]
		var y1: float = band[1]
		print("BAND y %.1f..%.1f" % [y0, y1])
		var z := -3.0
		while z < 3.2:
			var lo := 99.0
			for p in verts:
				if p.x >= -1.35 and p.x <= 1.35 and p.z >= z and p.z < z + 0.5 and p.y >= y0 and p.y <= y1:
					lo = minf(lo, p.y)
			if lo < 90.0:
				print("   z=%5.1f  ymin=%.2f" % [z, lo])
			z += 0.5
	quit(0)
