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
func _try(z: float, mv: Vector2, tag: String) -> void:
	m.player.global_position = Vector3(31.0, 0.70, z)
	m.yaw = 0.0
	m.player.rotation.y = 0.0
	m.player.velocity = Vector3.ZERO
	await _frames(8)
	var y0: float = m.player.global_position.y
	var peak: float = y0
	for i in 300:
		m.move_input = mv
		await process_frame
		peak = maxf(peak, m.player.global_position.y)
	m.move_input = Vector2.ZERO
	print("%s mv=%s yaw=%.2f start=(%.1f,%.2f) peak=%.2f end=(%.1f,%.2f,%.2f)" % [
		tag, str(mv), m.yaw, 31.0, y0, peak,
		m.player.global_position.x, m.player.global_position.y, m.player.global_position.z])
func _run() -> void:
	await _frames(70)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(5)
	m._go_to("street")
	await _frames(40)
	m.controls_locked = false
	m.driving = false
	m.sitting = false
	m.joy_touch = 1
	await _try(13.8, Vector2(0, 1), "A")
	m.joy_touch = -1
	quit(0)
