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
func _dc() -> int:
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
func _pr() -> int:
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func _ms(n: int) -> float:
	var t := Time.get_ticks_usec()
	for i in n:
		await process_frame
	return float(Time.get_ticks_usec() - t) / float(n) / 1000.0
func _run() -> void:
	await _frames(70)
	m.autopilot = false
	m._dismiss_start(true)
	m.clock_min = 10.0 * 60.0
	m._apply_time_of_day(true)
	await _frames(5)
	m._go_to("street")
	await _frames(45)
	var apt: Node3D = m.apt_building
	print("APT=", apt)
	m.player.global_position = Vector3(28.0, 0.86, 4.0)
	m.yaw = PI
	m.pitch = 0.02
	m.player.rotation.y = m.yaw
	await _frames(20)
	await RenderingServer.frame_post_draw
	var dc_on := _dc()
	var pr_on := _pr()
	var ms_on := await _ms(15)
	print("OUT  ON  dc=%d prims=%d ms=%.2f" % [dc_on, pr_on, ms_on])
	if apt != null:
		apt.visible = false
	await _frames(5)
	await RenderingServer.frame_post_draw
	var dc_off := _dc()
	var pr_off := _pr()
	var ms_off := await _ms(15)
	print("OUT  OFF dc=%d prims=%d ms=%.2f" % [dc_off, pr_off, ms_off])
	if apt != null:
		apt.visible = true
	print("DELTA dc=%d prims=%d ms=%.2f" % [dc_on - dc_off, pr_on - pr_off, ms_on - ms_off])
	m.controls_locked = false
	m.driving = false
	m.sitting = false
	m.player.global_position = Vector3(30.0, 1.6, 14.0)
	m.player.velocity = Vector3.ZERO
	await _frames(20)
	print("INSIDE y=%.3f on_floor=%s" % [m.player.global_position.y, str(m.player.is_on_floor())])
	await RenderingServer.frame_post_draw
	print("IN   dc=%d prims=%d" % [_dc(), _pr()])
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/ph_apt_in2.png")
	m.player.global_position = Vector3(32.5, 1.30, 20.2)
	m.yaw = 0.0
	m.player.rotation.y = 0.0
	m.player.velocity = Vector3.ZERO
	await _frames(15)
	print("STAIR_START y=%.3f floor=%s locked=%s" % [m.player.global_position.y, str(m.player.is_on_floor()), str(m.controls_locked)])
	m.joy_touch = 1
	m.move_input = Vector2(0, -1)
	var peak: float = m.player.global_position.y
	for i in 110:
		m.move_input = Vector2(0, -1)
		await process_frame
		peak = maxf(peak, m.player.global_position.y)
		if i % 35 == 0:
			print("  t=%d pos=(%.1f,%.2f,%.2f)" % [i, m.player.global_position.x, m.player.global_position.y, m.player.global_position.z])
	m.move_input = Vector2.ZERO
	print("PEAK_Y=%.3f END=(%.1f,%.2f,%.2f)" % [peak, m.player.global_position.x, m.player.global_position.y, m.player.global_position.z])
	quit(0)
