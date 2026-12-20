extends SceneTree
# كادر من نفس مكان كادر أومر: شارع، طولي الجهاز بالعرض ٢٤٠٠×١٠٨٠
var m
var t := 0.0
var st := 0
func _initialize() -> void:
	root.size = Vector2i(2400, 1080)
	root.content_scale_size = Vector2i(2400, 1080)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/ph_%s.png" % n)
	print("shot ph_", n)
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
	elif st == 2 and t > 6.0:
		_shot("street")
		m._go_to("home")
		st = 3
	elif st == 3 and t > 8.2:
		_shot("home")
		quit(0)
		return true
	return false
