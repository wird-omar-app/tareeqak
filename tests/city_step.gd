extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(640, 360)
	root.content_scale_size = Vector2i(640, 360)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _walk(pos: Vector3, mv: Vector2, tag: String) -> void:
	m.player.global_position = pos
	m.yaw = 0.0
	m.player.rotation.y = 0.0
	m.player.velocity = Vector3.ZERO
	await _frames(6)
	var y0: float = m.player.global_position.y
	var peak: float = y0
	for i in 45:
		m.move_input = mv
		await process_frame
		peak = maxf(peak, m.player.global_position.y)
	m.move_input = Vector2.ZERO
	var d: float = Vector2(m.player.global_position.x - pos.x, m.player.global_position.z - pos.z).length()
	print("%-6s dy=%+.2f peak=%+.2f dist=%.1f" % [tag, m.player.global_position.y - y0, peak - y0, d])
func _run() -> void:
	await _frames(60)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(4)
	m._go_to("street")
	await _frames(35)
	m.controls_locked = false
	m.driving = false
	m.sitting = false
	m.joy_touch = 1
	await _walk(Vector3(-4.6, 0.86, -1.3), Vector2(0, 1), "شارع1")
	await _walk(Vector3(10.0, 0.86, 2.0), Vector2(0, -1), "شارع2")
	await _walk(Vector3(20.0, 0.86, 8.5), Vector2(1, 0), "رصيف")
	await _walk(Vector3(-20.0, 0.86, -2.0), Vector2(0, 1), "شمال")
	# قياس الأداء من نفس كاميرا العمارة
	m.player.global_position = Vector3(28.0, 0.86, 4.0)
	m.yaw = PI
	m.pitch = 0.02
	m.player.rotation.y = m.yaw
	await _frames(25)
	await RenderingServer.frame_post_draw
	var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var pr := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var t0 := Time.get_ticks_usec()
	for i in 15:
		await process_frame
	var ms := float(Time.get_ticks_usec() - t0) / 15.0 / 1000.0
	print("PERF dc=%d prims=%d ms=%.2f" % [dc, pr, ms])
	var apt: Node3D = m.apt_building
	if apt != null:
		apt.visible = false
	await _frames(5)
	await RenderingServer.frame_post_draw
	var dc2 := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var pr2 := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var t1 := Time.get_ticks_usec()
	for i in 15:
		await process_frame
	var ms2 := float(Time.get_ticks_usec() - t1) / 15.0 / 1000.0
	print("PERF_OFF dc=%d prims=%d ms=%.2f" % [dc2, pr2, ms2])
	print("DELTA dc=%d prims=%d ms=%.2f" % [dc - dc2, pr - pr2, ms - ms2])
	m.joy_touch = -1
	quit(0)
