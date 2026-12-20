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
func _try(pos: Vector3, mv: Vector2, tag: String) -> void:
	m.player.global_position = pos
	m.yaw = 0.0
	m.player.rotation.y = 0.0
	m.player.velocity = Vector3.ZERO
	await _frames(6)
	var peak: float = m.player.global_position.y
	for i in 80:
		m.move_input = mv
		await process_frame
		peak = maxf(peak, m.player.global_position.y)
	m.move_input = Vector2.ZERO
	print("%s from(%.1f,%.1f,%.1f) mv=%s peak=%.2f end=(%.1f,%.2f,%.2f)" % [
		tag, pos.x, pos.y, pos.z, str(mv), peak,
		m.player.global_position.x, m.player.global_position.y, m.player.global_position.z])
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
	await _try(Vector3(31.0, 1.0, 14.8), Vector2(0, 1), "P+")
	await _try(Vector3(31.0, 2.0, 19.4), Vector2(0, -1), "L2-")
	m.joy_touch = -1
	quit(0)
