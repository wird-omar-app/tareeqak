extends SceneTree
# كادر شاشة الراتب: لاندسكيب + طول
var m
var t := 0.0
var st := 0
var res := ""

func _initialize() -> void:
	res = OS.get_environment("RES")
	if res == "":
		res = "1920x1080"
	var r := res.split("x")
	root.size = Vector2i(int(r[0]), int(r[1]))
	root.content_scale_size = Vector2i(int(r[0]), int(r[1]))
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.2:
		m.autopilot = false
		m._dismiss_start(true)
		m.clock_min = 9.0 * 60.0
		m._apply_time_of_day(true)
		m.stats["salary"] = 15000
		m.stats["job_company_name"] = "TechNova — تك نوفا"
		m.stats["spec"] = "back"
		m.stats["spec_name"] = "ويب — خلفية"
		m.salary_day = 1
		m.day = 28
		m._open_salary()
		st = 1
	elif st == 1 and t > 3.4:
		var tag := OS.get_environment("TAG")
		if tag == "":
			tag = "salary"
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/%s.png" % tag)
		print("shot ", tag, " ", root.size)
		quit(0)
		return true
	return false
