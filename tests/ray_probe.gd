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
	await _frames(110)
	m.player.global_position = Vector3(-14.0, 0.86, 3.2)
	m.yaw = -1.02
	m.pitch = 0.02
	m.player.rotation.y = m.yaw
	await _frames(30)
	var c: Camera3D = m.cam
	var space := c.get_world_3d().direct_space_state
	for sp in [Vector2(0.20, 0.55), Vector2(0.14, 0.62), Vector2(0.26, 0.50)]:
		var px := Vector2(sp.x * 2400.0, sp.y * 1080.0)
		var o := c.global_position
		var d := c.project_ray_normal(px)
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 80.0)
		var h := space.intersect_ray(q)
		if h.is_empty():
			print("RAY ", sp, " nohit")
		else:
			print("RAY ", sp, " hit ", h.collider.get_path(), " at (%.2f,%.2f,%.2f)" % [h.position.x, h.position.y, h.position.z])
	quit(0)
