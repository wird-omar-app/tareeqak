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
	var arr := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var buckets := {}
	for v in verts:
		if v.y < 0.25 and v.z > -2.0:
			var key := "y%.2f z%.1f" % [v.y, round(v.z * 2.0) / 2.0]
			if not buckets.has(key):
				buckets[key] = [v.x, v.x, 1]
			else:
				var b = buckets[key]
				b[0] = min(b[0], v.x)
				b[1] = max(b[1], v.x)
				b[2] += 1
	var keys := buckets.keys()
	keys.sort()
	for k in keys:
		var b = buckets[k]
		print("B %s x=%.1f..%.1f n=%d" % [k, b[0], b[1], b[2]])
	quit(0)
