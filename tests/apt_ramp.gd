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
	if shell == null:
		print("NO_SHELL")
		quit(1)
		return
	var verts := PackedVector3Array()
	for s in shell.mesh.get_surface_count():
		var arr = shell.mesh.surface_get_arrays(s)
		var v = arr[Mesh.ARRAY_VERTEX]
		if v != null:
			for p in v:
				verts.append(p)
	# لكل حارة سلم: أدنى y لكل شريحة z — ده سطح الدرج
	for lane in [[-2.4, -1.6], [0.6, 1.4]]:
		var x0: float = lane[0]
		var x1: float = lane[1]
		print("LANE local x ", x0, "..", x1)
		for zb in range(-9, -3):
			var lo := 99.0
			var hi := -99.0
			for p in verts:
				if p.x >= x0 and p.x <= x1 and p.z >= float(zb) and p.z < float(zb + 1):
					lo = minf(lo, p.y)
					hi = maxf(hi, p.y)
			if lo < 90.0:
				print("   z=%d..%d  ymin=%.2f ymax=%.2f" % [zb, zb + 1, lo, hi])
	quit(0)
