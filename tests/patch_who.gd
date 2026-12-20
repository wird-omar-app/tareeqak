extends SceneTree
var m
var t := 0.0
var st := 0
var pts := [Vector2i(100, 950), Vector2i(200, 1000), Vector2i(60, 1050), Vector2i(300, 930)]
func _initialize() -> void:
	root.size = Vector2i(2400, 1080)
	root.content_scale_size = Vector2i(2400, 1080)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
func _sample(tag: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	var s := ""
	for p in pts:
		s += " %s" % img.get_pixel(p.x, p.y).to_html(false)
	print("S ", tag, s, " vp=", img.get_width(), "x", img.get_height())
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.6:
		m.autopilot = false
		m._dismiss_start(true)
		m.clock_min = 10.0 * 60.0
		m._apply_time_of_day(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 4.2:
		m.player.global_position = Vector3(2.0, 0.86, 2.0)
		m.yaw = 3.14159
		m.pitch = 0.0
		m.player.rotation.y = 3.14159
		st = 2
	elif st == 2 and t > 5.4:
		_sample("all")
		st = 3
	elif st == 3 and t > 6.2:
		var ls := []
		for n in m.get_children():
			if n is CanvasLayer:
				ls.append(n)
		for l in ls:
			(l as CanvasLayer).visible = false
		st = 4
	elif st == 4 and t > 7.0:
		_sample("nohud")
		var ls := []
		for n in m.get_children():
			if n is CanvasLayer:
				ls.append(n)
		for l in ls:
			(l as CanvasLayer).visible = true
		if m.world != null:
			m.world.visible = false
		st = 5
	elif st == 5 and t > 7.8:
		_sample("noworld")
		quit(0)
		return true
	return false
