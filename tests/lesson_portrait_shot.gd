extends SceneTree
# كادر طولي لشاشة الدرس (شرح + كود) من بناء ١٫٤٩
var m
var t := 0.0
var st := 0
func _initialize() -> void:
	root.size = Vector2i(1080, 2400)
	root.content_scale_size = Vector2i(1080, 2400)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/lp50_%s.png" % n)
	print("shot lp_", n)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.6:
		m.autopilot = false
		m._dismiss_start(true)
		m.clock_min = 9.0 * 60.0
		m._apply_time_of_day(true)
		m._go_to("home")
		st = 1
	elif st == 1 and t > 3.4:
		m._open_work()
		st = 2
	elif st == 2 and t > 5.2:
		_shot("explain")
		m.lesson_scr._set_tab(1)
		st = 3
	elif st == 3 and t > 6.4:
		_shot("code")
		quit(0)
		return true
	return false
