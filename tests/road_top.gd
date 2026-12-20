extends SceneTree
var m
var t := 0.0
var st := 0
func _initialize() -> void:
	root.size = Vector2i(1400, 900)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.5:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		m.clock_min = 10.0 * 60.0
		m._apply_time_of_day(true)
		st = 1
	elif st == 1 and t > 2.6:
		var cam := Camera3D.new()
		cam.top_level = true
		cam.fov = 75.0
		cam.position = Vector3(0.0, 14.0, 3.0)
		cam.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
		m.add_child(cam)
		cam.current = true
		st = 2
	elif st == 2 and t > 3.4:
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/_road_top.png")
		print("road top saved")
		quit(0)
		return true
	return false
