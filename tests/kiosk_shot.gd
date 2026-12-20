extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(1600, 900)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(110)
	m.autopilot = false
	m._dismiss_start(true)
	m.clock_min = 10.0 * 60.0
	m._apply_time_of_day(true)
	m._go_to("street")
	await _frames(100)
	var c: Camera3D = m.cam
	c.top_level = true
	c.fov = 60.0
	c.global_position = Vector3(-14.0, 1.70, 5.6)
	c.look_at(Vector3(-14.6, 1.15, 9.4))
	c.current = true
	await _frames(6)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/_kiosk.png")
	print("shot kiosk")
	quit(0)
