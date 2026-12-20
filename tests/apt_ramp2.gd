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
	var tris := []
	for s in shell.mesh.get_surface_count():
		var arr = shell.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx == null:
			continue
		for i in range(0, idx.size(), 3):
			var a := v[idx[i]]
			var b := v[idx[i + 1]]
			var c := v[idx[i + 2]]
			var n := (b - a).cross(c - a)
			if n.length() < 0.00001:
				continue
			n = n.normalized()
			if absf(n.y) < 0.55:
				continue
			# الأسطح اللي بتمشي عليها بين ٠٫١ و٤٫٢ (الدور الأرضي للأول)
			var cy := (a.y + b.y + c.y) / 3.0
			if cy < 0.1 or cy > 4.2:
				continue
			tris.append([a, b, c])
	print("WALK_TRIS=", tris.size())
	# شريحة z كل ٠٫٥م: أعلى سطح في الحارة x 0.4..1.6
	var z := -10.0
	while z < -2.0:
		var best := -99.0
		var cnt := 0
		for t in tris:
			var a: Vector3 = t[0]
			var b: Vector3 = t[1]
			var c: Vector3 = t[2]
			var cx := (a.x + b.x + c.x) / 3.0
			var cz := (a.z + b.z + c.z) / 3.0
			var cy := (a.y + b.y + c.y) / 3.0
			if cx > 0.4 and cx < 1.6 and cz >= z and cz < z + 0.5:
				best = maxf(best, cy)
				cnt += 1
		if cnt > 0:
			print("  z=%.1f  top=%.2f  n=%d" % [z, best, cnt])
		z += 0.5
	quit(0)
