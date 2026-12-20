extends SceneTree
# قراءة الدرج من الملف المرئي بحساب تقاطع شعاع رأسي مع مثلثات الميش — من غير فيزيكس.

func _initialize() -> void:
	_run()

func _tri_hit(a: Vector3, b: Vector3, c: Vector3, px: float, pz: float) -> float:
	# شعاع رأسي عند (px,pz). بيرجع y التقاطع أو -999
	var x0 := b.x - a.x
	var z0 := b.z - a.z
	var x1 := c.x - a.x
	var z1 := c.z - a.z
	var det := x0 * z1 - x1 * z0
	if absf(det) < 1e-9:
		return -999.0
	var rx := px - a.x
	var rz := pz - a.z
	var u := (rx * z1 - x1 * rz) / det
	var v := (x0 * rz - rx * z0) / det
	if u < 0.0 or v < 0.0 or u + v > 1.0:
		return -999.0
	return a.y + u * (b.y - a.y) + v * (c.y - a.y)

func _run() -> void:
	var ps: PackedScene = load("res://assets/buildings/apartment_4f.glb")
	var node: Node3D = ps.instantiate()
	root.add_child(node)
	node.position = Vector3(12.0, 0.15, 17.3)
	node.rotation.y = 0.0
	await process_frame
	var tris: Array = []
	var stack: Array = [node]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D and (nd as MeshInstance3D).mesh != null:
			var mi := nd as MeshInstance3D
			var xf: Transform3D = mi.global_transform
			var m: Mesh = mi.mesh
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
						a = xf * v[idx[i]]
						b = xf * v[idx[i + 1]]
						c = xf * v[idx[i + 2]]
					else:
						a = xf * v[i]
						b = xf * v[i + 1]
						c = xf * v[i + 2]
					i += 3
					# نخزّن المثلثات اللي في منطقة السلم بس
					var cx: float = (a.x + b.x + c.x) / 3.0
					var cz: float = (a.z + b.z + c.z) / 3.0
					if cx > 9.0 and cx < 15.0 and cz > 10.0 and cz < 24.0:
						tris.append([a, b, c])
	print("TRIS_IN_STAIR_ZONE=", tris.size())
	print("z_world   highest_y_at_x=12.05")
	var z := 12.0
	while z <= 23.0:
		var best := -999.0
		for t in tris:
			var y := _tri_hit(t[0], t[1], t[2], 12.05, z)
			if y > best and y < 9.0:
				best = y
		if best < -900.0:
			print("%6.2f   ----" % z)
		else:
			print("%6.2f   %5.2f" % [z, best])
		z += 0.7
	print("--- x scan at z=16.0 (highest surface under 4.0) ---")
	var x := 9.5
	while x <= 14.5:
		var best2 := -999.0
		for t in tris:
			var y2 := _tri_hit(t[0], t[1], t[2], x, 16.0)
			if y2 > best2 and y2 < 4.0:
				best2 = y2
		print("x=%5.2f  %s" % [x, ("----" if best2 < -900.0 else "%.2f" % best2)])
		x += 0.5
	node.free()
	quit(0)
