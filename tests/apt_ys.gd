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
	var want := [13.3, 15.3, 17.3, 19.0, 21.0]
	var wi := 0
	for f in 30:
		m.move_input = Vector2(0, -1)
		await process_frame
		var p: Vector3 = m.player.global_position
		if wi < want.size() and p.z >= float(want[wi]):
			print("z=%.1f  y=%.2f  floor=%s" % [p.z, p.y, str(m.player.is_on_floor())])
			wi += 1
	m.move_input = Vector2.ZERO
	var q: Vector3 = m.player.global_position
	print("END z=%.2f y=%.2f" % [q.z, q.y])
	quit(0)
