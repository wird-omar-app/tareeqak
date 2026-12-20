extends SceneTree
var m
var P := [Vector2i(100, 950), Vector2i(200, 1000)]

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
	var s := ""
	for p in P:
		s += img.get_pixel(p.x, p.y).to_html(false) + " "
	return s

func _run() -> void:
	await _frames(120)
	m.autopilot = false
	m._dismiss_start(true)
	m.clock_min = 10.0 * 60.0
	m._apply_time_of_day(true)
	m._go_to("street")
	await _frames(90)
	m.player.global_position = Vector3(2.0, 0.86, 2.0)
	m.yaw = 3.14159
	m.pitch = 0.0
	m.player.rotation.y = 3.14159
	await _frames(20)
	var base: String = await _px()
	var kids: Array = m.world.get_children()
	print("BASE ", base, " kids=", kids.size())
	# فحص بالمجموعات
	var gsize := 16
	var g := 0
	while g * gsize < kids.size():
		var grp := []
		for i in range(g * gsize, min((g + 1) * gsize, kids.size())):
			if kids[i] is Node3D:
				grp.append(kids[i])
		for k in grp:
			k.visible = false
		await _frames(2)
		var p: String = await _px()
		for k in grp:
			k.visible = true
		if p != base:
			print("GRP %d..%d -> %s" % [g * gsize, min((g + 1) * gsize, kids.size()) - 1, p])
			# تفصيل داخل المجموعة
			for i in range(g * gsize, min((g + 1) * gsize, kids.size())):
				if not (kids[i] is Node3D):
					continue
				kids[i].visible = false
				await _frames(2)
				var q: String = await _px()
				kids[i].visible = true
				await _frames(1)
				if q != base:
					var k = kids[i]
					print("  ONE idx=%d %s cls=%s -> %s" % [i, k.name, k.get_class(), q])
		await _frames(1)
		g += 1
	print("DONE")
	quit(0)
