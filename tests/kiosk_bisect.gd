extends SceneTree
var m
var PX := Vector2i(500, 600)
func _initialize() -> void:
	root.size = Vector2i(2400, 1080)
	root.content_scale_size = Vector2i(2400, 1080)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _px() -> String:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	return img.get_pixel(PX.x, PX.y).to_html(false)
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
	var base: String = await _px()
	var kids: Array = []
	for c in m.world.get_children():
		if c is Node3D:
			kids.append(c)
	print("BASE ", base, " kids=", kids.size())
	var lo := 0
	var hi := kids.size()
	while hi - lo > 1:
		var mid := int((lo + hi) / 2)
		for i in range(lo, mid):
			kids[i].visible = false
		await _frames(2)
		var p: String = await _px()
		for i in range(lo, mid):
			kids[i].visible = true
		await _frames(1)
		if p != base:
			hi = mid
		else:
			lo = mid
		print("BISECT lo=%d hi=%d p=%s" % [lo, hi, p])
	var k = kids[lo]
	var ab: AABB = (k as Node3D).get_aabb() if k is VisualInstance3D else AABB()
	print("CULPRIT idx=%d name=%s cls=%s aabb=%s children=%d" % [lo, k.name, k.get_class(), str(ab), k.get_child_count()])
	quit(0)
