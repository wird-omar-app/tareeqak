extends SceneTree
# كوادر الصبح: من جوه اللعبة بالكاميرا — البيت (المكتب) والشارع
var m
var t := 0.0
var st := 0
var tag := "am"

func _initialize() -> void:
	tag = OS.get_environment("TAG")
	if tag == "":
		tag = "am"
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/" + tag + "_" + n + ".png")
	print("shot ", tag, "_", n)

func _place(p: Vector3, yaw: float, pitch: float) -> void:
	m.player.global_position = Vector3(p.x, 0.86, p.z)
	m.yaw = yaw
	m.pitch = pitch
	m.player.rotation.y = yaw

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.2:
		m.autopilot = false
		m._dismiss_start(true)
		m.clock_min = 9.0 * 60.0 + 20.0
		m._apply_time_of_day(true)
		m._go_to("home")
		st = 1
	elif st == 1 and t > 3.6:
		_place(Vector3(-1.55, 0, 0.15), -1.57, -0.06)
		st = 2
	elif st == 2 and t > 5.4:
		_shot("home")
		m._go_to("street")
		m.clock_min = 17.0 * 60.0 + 40.0
		m._apply_time_of_day(true)
		st = 3
	elif st == 3 and t > 9.4:
		_place(Vector3(33.0, 0, 3.35), 1.52, 0.02)
		st = 4
	elif st == 4 and t > 11.4:
		_shot("street")
		_place(Vector3(20.0, 0, 3.0), 2.35, -0.02)
		st = 5
	elif st == 5 and t > 13.2:
		_shot("street2")
		st = 6
	elif st == 6 and t > 13.6:
		quit(0)
	return false
