extends SceneTree
# كادر شاشة المقابلة الحالية + كادر النتيجة/الراتب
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
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/iv_%s.png" % n)
	print("shot iv_", n)

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.2:
		m.autopilot = false
		m._dismiss_start(true)
		m.clock_min = 9.0 * 60.0
		m._apply_time_of_day(true)
		m.stats["spec"] = "data"
		m.stats["spec_name"] = "تحليل بيانات"
		m.stats["interview_company"] = "technova"
		m.stats["interview_company_name"] = "تك نوفا"
		m._iv_company = "technova"
		m._start_interview()
		st = 1
	elif st == 1 and t > 6.5:
		_shot("q")
		m.iv_correct = 5
		m._iv_finish()
		st = 2
	elif st == 2 and t > 9.5:
		_shot("ok")
		print("salary=", m.stats.get("salary", -1))
		quit(0)
		return true
	return false
