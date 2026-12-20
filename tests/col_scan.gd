extends SceneTree
# فتحة الباب في أي وش؟ بنجمع المثلثات الرأسية على الوشّين (محلي z=+7 و z=−7) ونطلع الفجوات في x.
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
	for face in [7.0, -7.0]:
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
				if absf(zc - face) > 0.45:
					continue
				var nrm: Vector3 = (b - a).cross(c - a).normalized()
				if absf(nrm.z) < 0.7:
					continue
				var y0: float = minf(a.y, minf(b.y, c.y))
				var y1: float = maxf(a.y, maxf(b.y, c.y))
				if y1 - y0 < 1.0 or y0 > 0.5:
					continue
				var x0: float = minf(a.x, minf(b.x, c.x))
				var x1: float = maxf(a.x, maxf(b.x, c.x))
				spans.append([x0, x1, y0, y1])
		spans.sort_custom(func(p, q): return float(p[0]) < float(q[0]))
		print("=== FACE z=%+.1f : %d full-height quads ===" % [face, spans.size()])
		for sp in spans:
			print("   x %6.2f..%6.2f   y %5.2f..%5.2f" % [float(sp[0]), float(sp[1]), float(sp[2]), float(sp[3])])
	# البرامب
	print("=== SLOPES ===")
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
			var nrm: Vector3 = (b - a).cross(c - a).normalized()
			if absf(nrm.y) < 0.35 or absf(nrm.y) > 0.9:
				continue
			var lo: Vector3 = a
			var hi: Vector3 = a
			for p in [b, c]:
				lo = Vector3(minf(lo.x, p.x), minf(lo.y, p.y), minf(lo.z, p.z))
				hi = Vector3(maxf(hi.x, p.x), maxf(hi.y, p.y), maxf(hi.z, p.z))
			print("   ny=%+.2f  x %6.2f..%6.2f  y %5.2f..%5.2f  z %6.2f..%6.2f" % [
				nrm.y, lo.x, hi.x, lo.y, hi.y, lo.z, hi.z])
	root.free()
	quit(0)
