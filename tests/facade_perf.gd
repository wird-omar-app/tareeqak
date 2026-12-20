extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(2400, 1080)
	root.content_scale_size = Vector2i(2400, 1080)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _dc() -> String:
	await RenderingServer.frame_post_draw
	var d := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var p := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var o := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	return "dc=%d prims=%d obj=%d" % [d, p, o]
func _run() -> void:
	await _frames(110)
	m.autopilot = false
	m._dismiss_start(true)
	m.clock_min = 10.0 * 60.0
	m._apply_time_of_day(true)
	m._go_to("street")
	await _frames(100)
	m.player.global_position = Vector3(2.0, 0.86, 2.0)
	m.yaw = 3.14159
	m.pitch = 0.0
	m.player.rotation.y = 3.14159
	await _frames(30)
	print("FACADE_REF ", m.facade_test_ref)
	print("WITH    ", await _dc())
	if m.facade_test_ref != null:
		m.facade_test_ref.visible = false
	await _frames(3)
	print("WITHOUT ", await _dc())
	if m.facade_test_ref != null:
		m.facade_test_ref.visible = true
	await _frames(3)
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("/downloads/shots/ph_facade.png")
	print("shot facade")
	quit(0)
