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
	await _frames(55)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(4)
	m._go_to("street")
	await _frames(28)
	m.controls_locked = false
	m.driving = false
	m.sitting = false
	m.joy_touch = 1
	m.yaw = PI
	m.player.rotation.y = PI
	m.player.global_position = Vector3(12.0, 1.0, 11.4)
	m.player.velocity = Vector3.ZERO
	await _frames(6)
	print("START y=%.2f" % m.player.global_position.y)
	var peak: float = m.player.global_position.y
	# سلم متبادل: قدّام (+z) / ورا (−z) بالتبادل، من غير أي رجوع
	var legs := [Vector2(0, -1), Vector2(0, 1), Vector2(0, -1), Vector2(0, 1), Vector2(0, -1), Vector2(0, 1)]
	for k in legs.size():
		for i in 50:
			m.move_input = legs[k]
			await process_frame
			peak = maxf(peak, m.player.global_position.y)
		var p: Vector3 = m.player.global_position
		print("  leg%d y=%.2f pos=(%.1f,%.2f,%.2f)" % [k, p.y, p.x, p.y, p.z])
	m.move_input = Vector2.ZERO
	print("PEAK_Y=%.2f" % peak)
	quit(0)
