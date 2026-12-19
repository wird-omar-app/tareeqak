extends SceneTree
# كوادر المقابلة بالشكل الجديد: المقدمة + السؤال + التغذية الراجعة
var m
var t := 0.0
var st := 0
var tag := "ivn"

func _initialize() -> void:
	tag = OS.get_environment("TAG")
	if tag == "":
		tag = "ivn"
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
		m.stats["spec"] = "auto" if OS.get_environment("LONG") == "1" else "back"
		m.stats["spec_name"] = "ويب — خلفية"
		if OS.get_environment("LONG") == "1":
			m.stats["interview_company"] = "gizapps"
			m.stats["interview_company_name"] = "تطبيقات الجيزة — فرع المعادي"
			m._iv_company = "gizapps"
		else:
			m.stats["interview_company"] = "technova"
			m.stats["interview_company_name"] = "تك نوفا"
			m._iv_company = "technova"
		m._start_interview()
		st = 1
	elif st == 1 and t > 3.2:
		_shot("intro")
		m.iv_screen.started.emit()
		st = 2
	elif st == 2 and t > 5.2:
		_shot("q")
		var q: Array = m.iv_qs[0]
		var wrong := (int(q[2]) + 1) % 3
		m._iv_answer(wrong)
		st = 3
	elif st == 3 and t > 6.2:
		_shot("fb")
		quit(0)
		return true
	return false
