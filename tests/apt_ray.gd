extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(640, 360)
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
	for z in [16.0, 17.0, 18.0, 19.0, 20.0]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(31.0, 6.0, z), Vector3(31.0, -1.0, z))
		var h := space.intersect_ray(q)
		if h.is_empty():
			print("RAY z=%.1f  MISS" % z)
		else:
			print("RAY z=%.1f  y=%.2f  %s" % [z, h["position"].y, str(h["collider"].get_path())])
	quit(0)
