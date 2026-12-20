extends SceneTree
# لقطات طولية ١٠٨٠×١٩٢٠ من نفس البيلد — من غير أي تعديل في اللعبة.
var m
var batch := "a"

func _initialize() -> void:
	batch = OS.get_environment("SHOT_SET")
	if batch == "":
		batch = "a"
	root.size = Vector2i(1080, 1920)
	root.content_scale_size = Vector2i(1080, 1920)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(path: String) -> void:
	await _frames(7)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)

func _cam(pos: Vector3, look: Vector3, fov: float) -> Camera3D:
	var c := Camera3D.new()
	c.top_level = true
	c.fov = fov
	c.near = 0.05
	c.far = 400.0
	m.add_child(c)
	c.global_position = pos
	c.look_at(look, Vector3.UP)
	c.current = true
	return c

func _run() -> void:
	await _frames(50)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(4)
	m._go_to("street")
	await _frames(30)
	if batch == "a":
		# ١) الشارع من نقطة البداية بكاميرا اللعبة نفسها
		await _shot("/downloads/ad/ad1_street.png")
		# ٢) باب العمارة من قريب
		var c1 := _cam(Vector3(12.0, 1.7, 5.2), Vector3(12.0, 1.9, 10.0), 62.0)
		await _shot("/downloads/ad/ad2_door.png")
		# ٣) عربية في الشارع
		c1.global_position = Vector3(-1.0, 1.9, 2.2)
		c1.look_at(Vector3(-9.0, 1.0, 5.4), Vector3.UP)
		c1.fov = 58.0
		await _shot("/downloads/ad/ad3_car.png")
		# ٤) كمين الشرطة
		c1.global_position = Vector3(-58.0, 2.4, 1.0)
		c1.look_at(Vector3(-72.0, 1.4, 1.2), Vector3.UP)
		c1.fov = 64.0
		await _shot("/downloads/ad/ad4_checkpoint.png")
	else:
		# ٥) جوه الشقة (الصالون)
		m._go_to("home")
		await _frames(25)
		var c2 := _cam(Vector3(0.2, 1.65, 2.6), Vector3(-1.4, 1.1, -1.8), 66.0)
		await _shot("/downloads/ad/ad5_salon.png")
		# ٦) المحكمة — قاعة الجلسة
		m._go_to("street")
		await _frames(25)
		m.clock_min = 12.0 * 60.0
		m._file_case("steal_shop")
		var c0: Dictionary = m.case_file.due(m.day)
		if c0.is_empty():
			m.day += 1
			m._court_enter()
		else:
			m._court_enter()
		await _frames(8)
		await _shot("/downloads/ad/ad6_court.png")
		m._court_choice("leave")
		await _frames(6)
		# ٧) السوق/الكشك
		var c3 := _cam(Vector3(-13.0, 1.8, 1.6), Vector3(-16.0, 1.4, -3.2), 66.0)
		await _shot("/downloads/ad/ad7_kiosk.png")
	print("DONE ", batch)
	quit(0)
