extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(640, 360)
	root.content_scale_size = Vector2i(640, 360)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(70)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(5)
	m._go_to("street")
	await _frames(45)
	var space: PhysicsDirectSpaceState3D = m.player.get_world_3d().direct_space_state
	var x0 := 19.0
	var z0 := 10.0
	print("MAP x %.1f..%.1f  z %.1f..%.1f  step 0.5" % [x0, x0 + 22.0, z0, z0 + 15.0])
	for iz in 30:
		var line := ""
		for ix in 44:
			var x: float = x0 + float(ix) * 0.5
			var z: float = z0 + float(iz) * 0.5
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 3.3, z), Vector3(x, -1.0, z))
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				line += " "
				continue
			var y: float = hit["position"].y
			if y < 0.4 or y > 3.4:
				line += " "
			else:
				line += str(mini(9, int(round(y * 2.0))))
		print("z%5.1f |%s|" % [z0 + float(iz) * 0.5, line])
	quit(0)
