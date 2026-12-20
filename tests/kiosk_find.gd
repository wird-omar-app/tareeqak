extends SceneTree
var m
var PX := Vector2i(700, 560)
var BASE := Color(0.831, 0.796, 0.718)
func _initialize() -> void:
	root.size = Vector2i(2400, 1080)
	root.content_scale_size = Vector2i(2400, 1080)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _avg() -> Color:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var acc := Color(0, 0, 0, 0)
	for dx in [-6, -3, 0, 3, 6]:
		for dy in [-6, -3, 0, 3, 6]:
			acc += img.get_pixel(PX.x + dx, PX.y + dy)
	return acc / 25.0
func _run() -> void:
	await _frames(70)
	m.autopilot = false
	m._dismiss_start(true)
	m.clock_min = 10.0 * 60.0
	m._apply_time_of_day(true)
	m._go_to("street")
	await _frames(50)
	m.player.global_position = Vector3(-30.0, 0.86, 6.5)
	m.yaw = -1.35
	m.pitch = 0.02
	m.player.rotation.y = m.yaw
	await _frames(25)
	var base := await _avg()
	print("BASE ", base)
	var kids: Array = m.world.get_children()
	print("KIDS ", kids.size())
	for i in kids.size():
		var ch = kids[i]
		if not (ch is Node3D):
			continue
		if not (ch as Node3D).visible:
			continue
		var big := false
		if ch is MeshInstance3D and ch.mesh != null:
			var s: Vector3 = ch.mesh.get_aabb().size
			if s.x > 12.0 or s.z > 12.0:
				big = true
		if not big:
			continue
		(ch as Node3D).visible = false
		var c := await _avg()
		(ch as Node3D).visible = true
		var d: float = absf(c.r - BASE.r) + absf(c.g - BASE.g) + absf(c.b - BASE.b)
		var nm := ""
		if ch is MeshInstance3D and ch.mesh != null:
			nm = str(ch.mesh.get_aabb().size)
		print("i=%d %s %s col=%s d=%.3f" % [i, ch.name, nm, str(c), d])
	quit(0)
