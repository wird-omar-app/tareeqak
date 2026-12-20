extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(512, 288)
	root.content_scale_size = Vector2i(512, 288)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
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
	var has_col := false
	if apt != null:
		for ch in apt.get_children():
			if String(ch.name) == "CollisionMesh":
				has_col = true
	print("COLLISION_FILE=", has_col, " bodies=", apt.get_meta("bodies", -1) if apt != null else -1)
	m.controls_locked = false
	m.driving = false
	m.sitting = false
	m.joy_touch = 1
	# من الرصيف قدام الباب، نمشي +z: ندخل الباب، نعبر، نطلع السلم
	m.player.global_position = Vector3(30.9, 1.60, 13.2)
	m.yaw = 0.0
	m.player.rotation.y = 0.0
	m.player.velocity = Vector3.ZERO
	await _frames(10)
	var peak: float = m.player.global_position.y
	for i in 260:
		m.move_input = Vector2(0, 1)
		await process_frame
		peak = maxf(peak, m.player.global_position.y)
		if i % 40 == 0:
			print("  t=%d pos=(%.1f,%.2f,%.2f) floor=%s" % [i, m.player.global_position.x, m.player.global_position.y, m.player.global_position.z, str(m.player.is_on_floor())])
	m.move_input = Vector2.ZERO
	print("PEAK_Y=%.2f END=(%.1f,%.2f,%.2f)" % [peak, m.player.global_position.x, m.player.global_position.y, m.player.global_position.z])
	m.joy_touch = -1
	quit(0)
