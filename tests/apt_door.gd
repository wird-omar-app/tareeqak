extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(512, 288)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _run() -> void:
	for i in 60:
		await process_frame
	m.autopilot = false
	m._dismiss_start(true)
	for i in 4:
		await process_frame
	m._go_to("street")
	for i in 35:
		await process_frame
	var space: PhysicsDirectSpaceState3D = m.player.get_world_3d().direct_space_state
	print("DOOR SCAN y=1.2 من z=9.5 ناحية +z")
	var line := ""
	for xi in 33:
		var x: float = 27.0 + float(xi) * 0.25
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 1.2, 9.5), Vector3(x, 1.2, 13.0))
		var h := space.intersect_ray(q)
		line += "." if h.is_empty() else "#"
	print("  x 27.0..35.0: |", line, "|")
	for yy in [0.6, 1.2, 2.0, 2.6]:
		var line2 := ""
		for xi in 33:
			var x: float = 27.0 + float(xi) * 0.25
			var q2 := PhysicsRayQueryParameters3D.create(Vector3(x, yy, 9.5), Vector3(x, yy, 13.0))
			var h2 := space.intersect_ray(q2)
			line2 += "." if h2.is_empty() else "#"
		print("  y=%.1f |%s|" % [yy, line2])
	quit(0)
