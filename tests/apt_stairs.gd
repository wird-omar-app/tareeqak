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
	print("VERTS=", verts.size())
	# مكعبات ١م: عدّ الفيرتكس اللي بين ٠٫٦ و٣٫٢ (وش السلّم بين الدور الأرضي والأول)
	var grid := {}
	for p in verts:
		if p.y > 0.6 and p.y < 3.2:
			var kx := int(floor(p.x))
			var kz := int(floor(p.z))
			grid[Vector2i(kx, kz)] = int(grid.get(Vector2i(kx, kz), 0)) + 1
	var rows := []
	for k in grid.keys():
		rows.append([k, int(grid[k])])
	rows.sort_custom(func(a, b): return int(a[1]) > int(b[1]))
	print("TOP_CELLS (x,z,count):")
	for i in mini(14, rows.size()):
		var v2: Vector2i = rows[i][0]
		print("  x=%d z=%d n=%d" % [v2.x, v2.y, int(rows[i][1])])
	# حدود الدور: أقل وأعلى y في الشل
	var ymin := 999.0
	var ymax := -999.0
	for p in verts:
		ymin = minf(ymin, p.y)
		ymax = maxf(ymax, p.y)
	print("Y_RANGE=", ymin, " .. ", ymax)
	quit(0)
