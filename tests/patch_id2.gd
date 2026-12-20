extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(2400, 1080)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(120)
	m.autopilot = false
	m._dismiss_start(true)
	m._go_to("street")
	await _frames(90)
	var kids: Array = m.world.get_children()
	var mi := kids[45] as MeshInstance3D
	var mesh := mi.mesh
	print("SURFACES ", mesh.get_surface_count())
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var mat = mesh.surface_get_material(s)
		var col := ""
		if mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			col = sm.albedo_color.to_html(false) + " tex=" + (sm.albedo_texture.resource_path if sm.albedo_texture else "none")
		var lo := Vector3(1e9, 1e9, 1e9)
		var hi := Vector3(-1e9, -1e9, -1e9)
		var n := 0
		for v in verts:
			if v.y < 0.25 and v.z > -2.0:
				n += 1
				lo = Vector3(min(lo.x, v.x), min(lo.y, v.y), min(lo.z, v.z))
				hi = Vector3(max(hi.x, v.x), max(hi.y, v.y), max(hi.z, v.z))
		print("S%d verts=%d low=%d lo=(%.2f,%.2f,%.2f) hi=(%.2f,%.2f,%.2f) col=%s" % [s, verts.size(), n, lo.x, lo.y, lo.z, hi.x, hi.y, hi.z, col])
	quit(0)
