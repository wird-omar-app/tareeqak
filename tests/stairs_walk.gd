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
	m.player.global_position = Vector3(12.6, 0.95, 12.2)
	m.yaw = PI
	m.player.rotation.y = PI
	m.player.velocity = Vector3.ZERO
	await _frames(6)
	_key(KEY_W, true)
	var t := 0.0
	var next_log := 0.0
	while t < 26.0:
		await process_frame
		t += get_root().get_process_delta_time()
		if t >= next_log:
			next_log += 1.0
			print("t=", snapped(t, 0.1), " pos=", m.player.global_position, " floor=", m.player.is_on_floor())
		if m.player.global_position.z > 19.5:
			break
	_key(KEY_W, false)
	print("END pos=", m.player.global_position, " floor=", m.player.is_on_floor(), " loc=", m.location)
	quit(0)
