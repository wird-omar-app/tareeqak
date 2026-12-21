extends SceneTree
var m
func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(45)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(4)
	m._go_to("home")
	await _frames(25)
	print("=== AABB في اوضة النوم ===")
	var stack: Array = [m.world]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D and (nd as MeshInstance3D).mesh != null:
			var mi := nd as MeshInstance3D
			var ab: AABB = mi.global_transform * mi.get_aabb()
			var c: Vector3 = ab.get_center()
			if c.z < -0.2 and c.z > -3.4 and ab.size.y > 0.3 and ab.size.x > 0.3:
				print("  ", mi.name, " x ", snapped(ab.position.x,0.01), "..", snapped(ab.end.x,0.01), " z ", snapped(ab.position.z,0.01), "..", snapped(ab.end.z,0.01))
	quit(0)
