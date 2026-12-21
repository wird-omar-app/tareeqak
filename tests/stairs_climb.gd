extends SceneTree
var m
func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n: await process_frame
func _walk(at: Vector3, yaw: float, secs: float) -> Dictionary:
	var p = m.player
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.rotation.y = yaw
	m.move_input = Vector2.ZERO
	await _frames(14)
	var peak: float = p.global_position.y
	var t := 0.0
	while t < secs:
		m.move_input = Vector2(0, 1)
		await process_frame
		peak = max(peak, p.global_position.y)
		t += 1.0 / 60.0
	m.move_input = Vector2.ZERO
	await _frames(6)
	return {"pos": p.global_position, "peak": peak}
func _run() -> void:
	await _frames(55)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(3)
	m._go_to("street")
	await _frames(30)
	# طلوع من الرصيف لآخر السلم
	var up: Dictionary = await _walk(Vector3(8.15, 0.95, 9.69), -PI / 2.0, 9.0)
	print("UP end=(%.2f, %.2f, %.2f) peak=%.2f" % [up.pos.x, up.pos.y, up.pos.z, up.peak])
	# وقفة على البسطة (نص الطريق) — لازم ما ينزلش
	var mid: Dictionary = await _walk(Vector3(11.0, 1.6, 9.69), -PI / 2.0, 1.1)
	var y_stop: float = mid.pos.y
	await _frames(45)
	print("STOP_ON_LANDING y=%.2f after_idle=%.2f" % [y_stop, m.player.global_position.y])
	# نزول
	var dn: Dictionary = await _walk(Vector3(10.4, 6.30, 9.69), PI / 2.0, 9.0)
	print("DOWN end=(%.2f, %.2f, %.2f)" % [dn.pos.x, dn.pos.y, dn.pos.z])
	# مشهد واسع من زاوية اللاعب
	var cams := [
		["a", Vector3(14.4, 1.65, 2.4), Vector3(10.6, 3.0, 9.9)],
		["b", Vector3(6.4, 1.65, 2.2), Vector3(11.2, 2.6, 9.9)],
		["c", Vector3(17.0, 1.65, 5.2), Vector3(10.8, 3.2, 9.9)],
	]
	for c in cams:
		var cam := Camera3D.new()
		cam.top_level = true
		m.add_child(cam)
		cam.fov = 58.0
		cam.global_position = c[1]
		cam.look_at(c[2], Vector3.UP)
		cam.current = true
		await _frames(6)
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/stairs_%s.png" % c[0])
		cam.queue_free()
		await _frames(2)
	quit(0)
