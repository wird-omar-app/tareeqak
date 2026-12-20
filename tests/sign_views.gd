extends SceneTree
var m
var t := 0.0
var st := 0
var cam: Camera3D
func _initialize() -> void:
	root.size = Vector2i(1600, 900)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
func _shot(nm: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/%s.png" % nm)
	print("shot ", nm)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.6:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		m.clock_min = 10.0 * 60.0
		m._apply_time_of_day(true)
		cam = Camera3D.new()
		cam.top_level = true
		cam.fov = 70.0
		m.add_child(cam)
		cam.current = true
		st = 1
	elif st == 1 and t > 2.6:
		cam.position = Vector3(-14.0, 1.75, -0.6)
		cam.rotation = Vector3(-0.03, PI, 0.0)
		st = 2
	elif st == 2 and t > 3.4:
		_shot("view_shops_north")
		st = 3
	elif st == 3 and t > 4.2:
		cam.position = Vector3(4.0, 1.75, 8.2)
		cam.rotation = Vector3(-0.03, 0.0, 0.0)
		st = 4
	elif st == 4 and t > 5.0:
		_shot("view_shops_south")
		quit(0)
		return true
	return false
