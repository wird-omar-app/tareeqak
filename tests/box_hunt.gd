extends SceneTree
var m
var PX := Vector2i(233, 233)
func _initialize() -> void:
	root.size = Vector2i(800, 450)
	root.content_scale_size = Vector2i(800, 450)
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
	var n := 0
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			acc += img.get_pixel(PX.x + dx, PX.y + dy)
			n += 1
	return acc / float(n)
func _run() -> void:
	await _frames(90)
	m.autopilot = false
	m._dismiss_start(true)
	m.clock_min = 10.0 * 60.0
	m._apply_time_of_day(true)
	m._go_to("street")
	await _frames(80)
	m.player.global_position = Vector3(-30.0, 0.86, 6.5)
	m.yaw = -1.35
	m.pitch = 0.02
	m.player.rotation.y = m.yaw
	await _frames(30)
	var base := await _avg()
	print("BASE ", base)
	await _probe(m.world, 0)
	quit(0)
func _probe(nd: Node, depth: int) -> void:
	if depth > 4:
		return
	for ch in nd.get_children():
		if not (ch is Node3D):
			continue
		var vis: bool = (ch as Node3D).visible
		(ch as Node3D).visible = false
		var c := await _avg()
		(ch as Node3D).visible = vis
		var d: float = absf(c.r - 0.831) + absf(c.g - 0.796) + absf(c.b - 0.718)
		if d > 0.10:
			print("%sHIT %s path=%s col=%s d=%.2f" % ["  ".repeat(depth), ch.name, ch.get_path(), str(c), d])
			await _probe(ch, depth + 1)
