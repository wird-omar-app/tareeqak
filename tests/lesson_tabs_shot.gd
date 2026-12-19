extends SceneTree
# كوادر: تاب الاختبار + تاب المشروع + السيرة وفيها المشروع
var m
var t := 0.0
var st := 0
var tag := "lt"

func _initialize() -> void:
	tag = OS.get_environment("TAG")
	if tag == "":
		tag = "lt"
	var res := OS.get_environment("RES")
	if res == "":
		res = "1920x1080"
	var r := res.split("x")
	root.size = Vector2i(int(r[0]), int(r[1]))
	root.content_scale_size = Vector2i(int(r[0]), int(r[1]))
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/%s_%s.png" % [tag, n])
	print("shot ", tag, "_", n)

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.2:
		m.autopilot = false
		m._dismiss_start(true)
		m.clock_min = 9.0 * 60.0
		m._apply_time_of_day(true)
		m._go_to("home")
		m._open_work()
		st = 1
	elif st == 1 and t > 2.4:
		m.lesson_scr._set_tab(3)
		st = 2
	elif st == 2 and t > 3.2:
		_shot("quiz")
		var q: Dictionary = m.lesson_scr.quiz[0]
		m.lesson_scr._quiz_pick((int(q["right"]) + 1) % 3)
		st = 3
	elif st == 3 and t > 3.9:
		_shot("quiz_fb")
		for k in m.lesson_scr.quiz.size():
			m.lesson_scr._quiz_pick(int(m.lesson_scr.quiz[k]["right"]))
			m.lesson_scr._quiz_next()
		m.lesson_scr._set_tab(4)
		st = 4
	elif st == 4 and t > 4.7:
		_shot("project")
		m.lesson_scr.editor.text = "name = \"Omar\"\nfield = \"Backend\"\ngoal = \"أول شغلانة\"\nprint(f\"الاسم: {name}\")\nprint(f\"التخصص: {field}\")\nprint(f\"الهدف: {goal}\")\n"
		m.lesson_scr._on_code_changed()
		m.lesson_scr.project_run()
		m.lesson_scr.project_submit()
		st = 5
	elif st == 5 and t > 5.4:
		_shot("project_done")
		m._close_work()
		m._show_cv_screen()
		st = 6
	elif st == 6 and t > 6.4:
		_shot("cv")
		quit(0)
		return true
	return false
