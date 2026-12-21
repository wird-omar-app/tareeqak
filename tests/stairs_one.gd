extends SceneTree
var m
func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _key(kc: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = down
	Input.parse_input_event(ev)
func _run() -> void:
	for i in 50: await process_frame
	m.autopilot = false
	m._dismiss_start(true)
	for i in 3: await process_frame
	m._go_to("street")
	for i in 25: await process_frame
	var p = m.player
	p.global_position = Vector3(7.4, 0.95, 8.85)
	p.velocity = Vector3.ZERO
	m.yaw = -PI / 2.0
	p.rotation.y = -PI / 2.0
	for i in 8: await process_frame
	_key(KEY_W, true)
	for i in 220:
		await process_frame
		if i % 40 == 0:
			print("t=%d pos=(%.2f, %.2f, %.2f) floor=%s" % [i, p.global_position.x, p.global_position.y, p.global_position.z, p.is_on_floor()])
	_key(KEY_W, false)
	for i in 6: await process_frame
	print("END pos=(%.2f, %.2f, %.2f)" % [p.global_position.x, p.global_position.y, p.global_position.z])
	quit(0)
