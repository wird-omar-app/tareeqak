extends SceneTree
# كوادر أوضة الدرس: بنجرّب زوايا مختلفة عشان اللابتوب يبان واللاعب مش حاجب
var m
var t := 0.0
var st := 0
var i := 0
var tag := "hx"
var shots := [
	[-2.10, 2.35, 2.35, -0.10],
	[-1.95, 2.10, 2.35, -0.12],
	[-2.30, 2.55, 2.30, -0.09],
	[-1.60, 2.90, 2.20, -0.06],
]

func _initialize() -> void:
	tag = OS.get_environment("TAG")
	if tag == "":
		tag = "hx"
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _snap() -> void:
	var s: Array = shots[i]
	m.player.global_position = Vector3(s[0], 0.86, s[1])
	m.yaw = s[2]
	m.pitch = s[3]
	m.player.rotation.y = s[2]

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.2:
		m.autopilot = false
		m._dismiss_start(true)
		m.clock_min = 9.0 * 60.0 + 20.0
		m._apply_time_of_day(true)
		m._go_to("home")
		st = 1
	elif st == 1 and t > 3.4:
		_snap()
		st = 2
	elif st == 2 and t > 4.8:
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/%s_%d.png" % [tag, i])
		print("shot ", tag, "_", i, "  cam=", m.cam.global_position)
		i += 1
		if i >= shots.size():
			quit(0)
			return true
		_snap()
		t = 3.4
	return false
