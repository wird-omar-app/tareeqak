extends SceneTree
# كادر شاشة الدرس: بيفتح الدرس ويصوّره بالتابات + بعد تشغيل الكود
var m
var t := 0.0
var st := 0
var tag := "lesson"
var res_w := 1920
var res_h := 1080

func _initialize() -> void:
	tag = OS.get_environment("TAG")
	if tag == "":
		tag = "lesson"
	var res := OS.get_environment("RES")
	if res != "":
		var r := res.split("x")
		res_w = int(r[0])
		res_h = int(r[1])
		root.size = Vector2i(res_w, res_h)
		root.content_scale_size = Vector2i(res_w, res_h)
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/" + tag + "_" + n + ".png")
	print("shot ", tag, "_", n, " vp=", root.get_viewport().get_visible_rect().size)

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.2:
		m.autopilot = false
		m._dismiss_start(true)
		m.clock_min = 8.0 * 60.0 + 40.0
		m._apply_time_of_day(true)
		m._go_to("home")
		st = 1
	elif st == 1 and t > 3.4:
		m._open_work()
		st = 2
	elif st == 2 and t > 5.2:
		_shot("tab1")
		m.lesson_scr._set_tab(1)
		st = 3
	elif st == 3 and t > 6.4:
		_shot("tab2")
		var ce = m.lesson_scr.editor
		ce.text = "name = \"Omar\"\nage = 25\nprint(f\"مرحبا {name}\")\nprint(f\"عمرك هو {age} سنة\")\n"
		m.lesson_scr._on_code_changed()
		m.lesson_scr.do_run()
		st = 4
	elif st == 4 and t > 7.6:
		_shot("tab3")
		st = 5
	elif st == 5 and t > 8.4:
		m.lesson_scr._set_tab(2)
		st = 6
	elif st == 6 and t > 9.4:
		_shot("run")
		st = 7
	elif st == 7 and t > 9.8:
		quit(0)
	return false
