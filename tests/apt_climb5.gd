extends SceneTree
# المسار الكامل: باب → قلبة ١ → إزاحة → قلبة ٢ → إزاحة → قلبة ٣ → الدور الرابع.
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

func _leg(tag: String, mi: Vector2, n: int) -> void:
	for i in n:
		m.move_input = mi
		await process_frame
	var p: Vector3 = m.player.global_position
	print("  %-8s y=%5.2f  world=(%.2f,%.2f)  floor=%s" % [tag, p.y, p.x, p.z, str(m.player.is_on_floor())])

func _run() -> void:
	await _frames(50)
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
	m.player.global_position = Vector3(12.6, 1.0, 9.4)
	m.player.velocity = Vector3.ZERO
	await _frames(4)
	await _leg("flight1", Vector2(0, -1), 30)
	await _leg("shift1", Vector2(1, 0), 3)
	await _leg("flight2", Vector2(0, 1), 30)
	await _leg("shift2", Vector2(-1, 0), 3)
	await _leg("flight3", Vector2(0, -1), 30)
	m.move_input = Vector2.ZERO
	var p: Vector3 = m.player.global_position
	print("FINAL y=%.2f world=(%.2f,%.2f)" % [p.y, p.x, p.z])
	quit(0)
