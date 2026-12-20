extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(512, 288)
	root.content_scale_size = Vector2i(512, 288)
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
	var apt: Node3D = m.apt_building
	print("APT=", apt)
	if apt != null:
		print("  bodies=", apt.get_meta("bodies", -1))
		var has_col := false
		for ch in apt.get_children():
			if String(ch.name) == "CollisionMesh":
				has_col = true
		print("  collision_file_loaded=", has_col)
		print("  visual_children=", apt.get_child_count())
	m.controls_locked = false
	m.driving = false
	m.player.global_position = Vector3(30.0, 1.6, 13.5)
	m.player.velocity = Vector3.ZERO
	for i in 20:
		await process_frame
	print("INSIDE y=%.2f on_floor=%s" % [m.player.global_position.y, str(m.player.is_on_floor())])
	quit(0)
