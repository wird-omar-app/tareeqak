extends SceneTree
# كوادر: المباني الخدمية الجديدة + شاشة المستشفى
var m
var t := 0.0
var st := 0

func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/civic_%s.png" % n)
	print("shot civic_", n)

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.2:
		m.autopilot = false
		m._dismiss_start(true)
		m.clock_min = 9.0 * 60.0 + 20.0
		m._apply_time_of_day(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 4.0:
		m.player.global_position = Vector3(140.0, 0.86, 3.0)
		m.yaw = 3.14159
		m.pitch = 0.02
		m.player.rotation.y = 3.14159
		st = 2
	elif st == 2 and t > 5.6:
		_shot("street")
		m._open_place("hospital")
		st = 3
	elif st == 3 and t > 7.2:
		_shot("panel")
		quit(0)
		return true
	return false
