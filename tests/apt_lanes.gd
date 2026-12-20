extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(800, 450)
	root.content_scale_size = Vector2i(800, 450)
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
	m.controls_locked = false
	m.driving = false
	m.sitting = false
	m.joy_touch = 1
	for wx in [31.0, 30.7, 31.3]:
		m.player.global_position = Vector3(wx, 0.70, 16.5)
		m.yaw = 0.0
		m.player.rotation.y = 0.0
		m.player.velocity = Vector3.ZERO
		await _frames(10)
		var peak: float = m.player.global_position.y
		for i in 150:
			m.move_input = Vector2(0, 1)
			await process_frame
			peak = maxf(peak, m.player.global_position.y)
		m.move_input = Vector2.ZERO
		print("LANE x=%.1f  peak_y=%.2f  end=(%.1f,%.2f,%.2f)" % [wx, peak, m.player.global_position.x, m.player.global_position.y, m.player.global_position.z])
	m.joy_touch = -1
	quit(0)
