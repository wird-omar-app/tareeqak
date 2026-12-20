extends SceneTree
# إيه اللي بيوقف اللاعب عند الباب؟ بنطبع السرعة والتصادم كل ٤ فريم.
var m

func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	await _frames(40)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(4)
	m._go_to("street")
	await _frames(20)
	m.controls_locked = false
	m.driving = false
	m.sitting = false
	m.joy_touch = 1
	m.yaw = PI
	m.player.rotation.y = PI
	m.player.global_position = Vector3(12.6, 1.0, 9.0)
	m.player.velocity = Vector3.ZERO
	await _frames(4)
	for f in 44:
		m.move_input = Vector2(0, -1)
		await process_frame
		if f % 4 == 0:
			var p: Vector3 = m.player.global_position
			var v: Vector3 = m.player.velocity
			var line := "f%02d pos=(%.2f,%.2f,%.2f) vel=(%.2f,%.2f,%.2f) floor=%s mi=%s" % [
				f, p.x, p.y, p.z, v.x, v.y, v.z, str(m.player.is_on_floor()), str(m.move_input)]
			line += " CL=" + str(m.controls_locked) + " loc=" + str(m.location) + " place=" + str(m.place_layer != null) + " drv=" + str(m.driving) + " sit=" + str(m.sitting)
			var n: int = m.player.get_slide_collision_count()
			for i in n:
				var c: KinematicCollision3D = m.player.get_slide_collision(i)
				if c != null:
					var col: Node = c.get_collider()
					line += " | hit:" + (String(col.name) if col else "?")
			print(line)
	m.move_input = Vector2.ZERO
	quit(0)
