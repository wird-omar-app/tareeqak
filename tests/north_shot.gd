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
func _run() -> void:
	await _frames(110)
	m.autopilot = false
	m._dismiss_start(true)
	m.clock_min = 10.0 * 60.0
	m._apply_time_of_day(true)
	m._go_to("street")
	await _frames(110)
	m.player.global_position = Vector3(-14.0, 0.86, 3.2)
	m.yaw = -1.02
	m.pitch = 0.02
	m.player.rotation.y = m.yaw
	await _frames(30)
	await RenderingServer.frame_post_draw
	var d := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var pr := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	print("PERF dc=%d prims=%d" % [d, pr])
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("/downloads/shots/ph_north.png")
	print("shot north")
	quit(0)
