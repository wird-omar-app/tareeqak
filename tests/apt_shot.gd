extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(100)
	m.autopilot = false
	m._dismiss_start(true)
	m.clock_min = 10.0 * 60.0
	m._apply_time_of_day(true)
	m._go_to("street")
	await _frames(90)
	print("APT=", m.apt_building)
	m.player.global_position = Vector3(28.0, 0.86, 4.0)
	m.yaw = PI
	m.pitch = 0.02
	m.player.rotation.y = m.yaw
	await _frames(30)
	await RenderingServer.frame_post_draw
	print("PERF dc=%d prims=%d" % [
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/ph_apt_out.png")
	# جوه: الدور الأرضي
	m.player.global_position = Vector3(30.0, 1.2, 14.0)
	await _frames(30)
	await RenderingServer.frame_post_draw
	print("INSIDE on_floor=", m.player.is_on_floor(), " y=", m.player.global_position.y)
	print("PERF_IN dc=%d prims=%d" % [
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/ph_apt_in.png")
	quit(0)
