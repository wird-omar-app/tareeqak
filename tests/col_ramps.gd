extends SceneTree
# خرايط الأسطح اللي ينفع تمشي عليها في الكوليزر: كل مثلث مايل لفوق، مجمّع في شرائح ارتفاع.
func _initialize() -> void:
	var ps: PackedScene = load("res://assets/buildings/apartment_4f_collision.glb")
	if ps == null:
		print("LOAD FAILED")
		quit(1)
		return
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
	var bands := {}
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
			if absf(nrm.y) < 0.35:
				continue
			var cen: Vector3 = (a + b + c) / 3.0
			var key: int = int(floor(cen.y / 1.6)) * 1.6
			if not bands.has(key):
				bands[key] = {"n": 0, "x0": 1e9, "x1": -1e9, "z0": 1e9, "z1": -1e9, "slope": 0.0}
			var bd: Dictionary = bands[key]
			bd["n"] = int(bd["n"]) + 1
			bd["x0"] = minf(float(bd["x0"]), cen.x)
			bd["x1"] = maxf(float(bd["x1"]), cen.x)
			bd["z0"] = minf(float(bd["z0"]), cen.z)
			bd["z1"] = maxf(float(bd["z1"]), cen.z)
			if absf(nrm.y) < 0.9:
				bd["slope"] = float(bd["slope"]) + 1.0
			bands[key] = bd
	var keys := bands.keys()
	keys.sort()
	print("BAND  tris  slope  x-range        z-range")
	for k in keys:
		var bd2: Dictionary = bands[k]
		print("y~%5.1f  %4d  %4d   x %6.2f..%6.2f   z %6.2f..%6.2f" % [
			float(k), int(bd2["n"]), int(bd2["slope"]),
			float(bd2["x0"]), float(bd2["x1"]), float(bd2["z0"]), float(bd2["z1"])])
	root.free()
	quit(0)
