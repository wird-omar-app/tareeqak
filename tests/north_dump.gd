extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(2400, 1080)
	root.content_scale_size = Vector2i(2400, 1080)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(110)
	m.autopilot = false
	m._dismiss_start(true)
	m._go_to("street")
	await _frames(60)
	print("--- north props x -45..0 z -7..-1 ---")
	var stack: Array = [m.world]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D and nd.mesh != null:
			var ab: AABB = nd.global_transform * nd.mesh.get_aabb()
			var c := ab.get_center()
			var s := ab.size
			if c.z > -7.0 and c.z < -1.0 and c.x > -45.0 and c.x < 0.0 and s.x < 6.0 and s.y < 6.0:
				var col := "?"
				var mm = nd.material_override
				if mm is StandardMaterial3D:
					col = str(mm.albedo_color)
				print("N %s c=(%.1f,%.1f,%.1f) s=(%.2f,%.2f,%.2f) col=%s" % [nd.name, c.x, c.y, c.z, s.x, s.y, s.z, col])
	quit(0)
