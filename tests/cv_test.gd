extends SceneTree
var m
var t := 0.0
var st := 0
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.0:
		m.autopilot = false
		m._dismiss_start(true)
		m._show_cv_screen()
		st = 1
	elif st == 1 and t > 2.0:
		# نكتب بيانات في الخانات
		m.cv_fields["cv_name"].text = "عمر هاني"
		m.cv_fields["cv_edu"].text = "بكالوريوس حاسبات ومعلومات ٢٠٠٩"
		m.cv_fields["cv_exp"].text = "٦ سنين تطوير ويب"
		m.cv_fields["cv_skills_txt"].text = "Python, SQL, Git"
		st = 2
	elif st == 2 and t > 2.4:
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/cv_filled.png")
		m._save_cv_fields()
		st = 3
	elif st == 3 and t > 3.0:
		print("SAVED name=", m.stats.get("cv_name",""), " edu=", m.stats.get("cv_edu",""), " exp=", m.stats.get("cv_exp",""), " skills=", m.stats.get("cv_skills_txt",""))
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/cv_saved.png")
		print("DONE")
		return true
	return false
