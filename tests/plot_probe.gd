extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(800, 450)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _run() -> void:
	for i in 90:
		await process_frame
	m.autopilot = false
	m._dismiss_start(true)
	m._go_to("street")
	for i in 60:
		await process_frame
	print("--- مباني على الجنوب شرق x=18 ---")
	var stack: Array = [m.world]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D and nd.mesh != null:
			var ab: AABB = nd.global_transform * nd.mesh.get_aabb()
			var c := ab.get_center()
			var s := ab.size
			if c.z > 8.0 and c.z < 30.0 and c.x > 16.0 and c.x < 60.0 and s.y > 2.0:
				print("N %s c=(%.1f,%.1f,%.1f) s=(%.1f,%.1f,%.1f)" % [nd.name, c.x, c.y, c.z, s.x, s.y, s.z])
	quit(0)
