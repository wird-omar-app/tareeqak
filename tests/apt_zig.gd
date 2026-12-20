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
	await _frames(60)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(4)
	m._go_to("street")
	await _frames(35)
	m.controls_locked = false
	m.driving = false
	m.sitting = false
	m.joy_touch = 1
	m.player.global_position = Vector3(31.0, 1.2, 12.2)
	m.yaw = 0.0
	m.player.rotation.y = 0.0
	m.player.velocity = Vector3.ZERO
	await _frames(10)
	var peak: float = m.player.global_position.y
	var dirs := [1.0, -1.0, 1.0, -1.0, 1.0, -1.0]
	for k in dirs.size():
		for i in 70:
			m.move_input = Vector2(0, dirs[k])
			await process_frame
			peak = maxf(peak, m.player.global_position.y)
		print("  leg%d dir=%+.0f pos=(%.1f,%.2f,%.2f)" % [k, dirs[k], m.player.global_position.x, m.player.global_position.y, m.player.global_position.z])
	m.move_input = Vector2.ZERO
	print("PEAK_Y=%.2f END=(%.1f,%.2f,%.2f)" % [peak, m.player.global_position.x, m.player.global_position.y, m.player.global_position.z])
	m.joy_touch = -1
	quit(0)
