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
	m.clock_min = 10.0 * 60.0
	m._apply_time_of_day(true)
	m._go_to("street")
	await _frames(110)
	m.player.global_position = Vector3(-30.0, 0.86, 6.5)
	m.yaw = -1.35
	m.pitch = 0.02
	m.player.rotation.y = m.yaw
	await _frames(30)
	var cam := root.get_viewport().get_camera_3d()
	if cam == null:
		print("NO_CAM")
		quit(1)
		return
	print("CAM pos=", cam.global_position, " fov=", cam.fov, " size=", root.size)
	for py in range(500, 660, 25):
		var line := "y%d:" % py
		for px in range(600, 1060, 30):
			var o := cam.project_ray_origin(Vector2(px, py))
			var n := cam.project_ray_normal(Vector2(px, py))
			if absf(n.y) < 0.001:
				continue
			var t := (1.15 - o.y) / n.y
			if t <= 0.0:
				continue
			var h := o + n * t
			line += " (%d,%d)->x%.1f z%.1f" % [px, py, h.x, h.z]
		print(line)
	# أي ميش على الرصيف الجنوبي بحجم كشك
	print("--- booths ---")
	var stack: Array = [m.world]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D and nd.mesh != null:
			var ab: AABB = nd.global_transform * nd.mesh.get_aabb()
			var c := ab.get_center()
			var s := ab.size
			if c.z > 5.5 and c.z < 12.0 and c.x > -60.0 and c.x < 60.0 and s.y > 1.2 and s.y < 4.0 and s.x > 0.6 and s.x < 5.0 and s.z > 0.4 and s.z < 4.0:
				print("NODE ", nd.name, " c=", c, " s=", s, " path=", nd.get_path())
	quit(0)
