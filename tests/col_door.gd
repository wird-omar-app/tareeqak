extends SceneTree
# فين فتحة الباب في وش العمارة؟ بنجمع المثلثات اللي على مستوى الوش الأمامي ونشوف الفجوة.
func _initialize() -> void:
	var ps: PackedScene = load("res://assets/buildings/apartment_4f_collision.glb")
	var root := ps.instantiate()
	var mi: MeshInstance3D = null
	var stack: Array = [root]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D:
			mi = nd as MeshInstance3D
	var m: Mesh = mi.mesh
	# وش أمامي محلي z≈-7.0 → عالم 10.3
	var spans: Array = []
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		var n := v.size()
		if idx != null:
			n = (idx as PackedInt32Array).size()
		var i := 0
		while i + 2 < n:
			var a: Vector3
			var b: Vector3
			var c: Vector3
			if idx != null:
				a = v[idx[i]]
				b = v[idx[i + 1]]
				c = v[idx[i + 2]]
			else:
				a = v[i]
				b = v[i + 1]
				c = v[i + 2]
			i += 3
			var zc: float = (a.z + b.z + c.z) / 3.0
			if absf(zc + 7.0) > 0.45:
				continue
			var nrm: Vector3 = (b - a).cross(c - a).normalized()
			if absf(nrm.z) < 0.7:
				continue
			var x0: float = minf(a.x, minf(b.x, c.x))
			var x1: float = maxf(a.x, maxf(b.x, c.x))
			var y0: float = minf(a.y, minf(b.y, c.y))
			var y1: float = maxf(a.y, maxf(b.y, c.y))
			if y0 > 4.0:
				continue
			spans.append([x0, x1, y0, y1])
	spans.sort_custom(func(p, q): return float(p[0]) < float(q[0]))
	print("FRONT WALL TRIANGLES (local x, y):")
	for sp in spans:
		print("   x %6.2f..%6.2f   y %5.2f..%5.2f" % [float(sp[0]), float(sp[1]), float(sp[2]), float(sp[3])])
	print("count=", spans.size())
	root.free()
	quit(0)
