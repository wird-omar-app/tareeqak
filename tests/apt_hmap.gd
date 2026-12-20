extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(640, 360)
	root.content_scale_size = Vector2i(640, 360)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _run() -> void:
	for i in 70:
		await process_frame
	m.autopilot = false
	m._dismiss_start(true)
	for i in 5:
		await process_frame
	m._go_to("street")
	for i in 40:
		await process_frame
	var space: PhysicsDirectSpaceState3D = m.player.get_world_3d().direct_space_state
	var x0 := 20.0
	var z0 := 10.5
	print("HMAP y=1.2  x %.1f..%.1f  z %.1f..%.1f  step 0.5" % [x0, x0 + 22.0, z0, z0 + 15.0])
	for iz in 30:
		var line := ""
		for ix in 44:
			var x: float = x0 + float(ix) * 0.5
			var z: float = z0 + float(iz) * 0.5
			var blocked := false
			for d in [Vector3(0, 0, 0.45), Vector3(0.45, 0, 0)]:
				var q := PhysicsRayQueryParameters3D.create(Vector3(x, 1.2, z), Vector3(x, 1.2, z) + d)
				if not space.intersect_ray(q).is_empty():
					blocked = true
					break
			line += "#" if blocked else "."
		print("z%5.1f |%s|" % [z0 + float(iz) * 0.5, line])
	quit(0)
