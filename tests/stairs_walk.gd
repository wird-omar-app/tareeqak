extends SceneTree
var m
func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _key(kc: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = down
	Input.parse_input_event(ev)
func _run() -> void:
	await _frames(55)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(3)
	m._go_to("street")
	await _frames(30)
	m.player.global_position = Vector3(12.6, 1.0, 10.0)
	m.yaw = PI
	m.player.rotation.y = PI
	m.player.velocity = Vector3.ZERO
	await _frames(8)
	_key(KEY_W, true)
	var t := 0.0
	var nl := 0.0
	var maxy := 0.0
	while t < 30.0:
		await process_frame
		t += get_root().get_process_delta_time()
		maxy = maxf(maxy, m.player.global_position.y)
		if t >= nl:
			nl += 1.5
			print("UP t=", snapped(t, 0.1), " pos=", m.player.global_position, " floor=", m.player.is_on_floor())
		if m.player.global_position.z > 19.4:
			break
	_key(KEY_W, false)
	print("UP_END pos=", m.player.global_position, " maxy=", snapped(maxy, 0.01), " floor=", m.player.is_on_floor())
	quit(0)
