extends SceneTree
# اختبار كامل: الشاشات + التنقل + المشي + المحرر + التسليم + الحفظ + الموديلات
const SaveSystem = preload("res://systems/save_system.gd")
const Economy = preload("res://systems/economy.gd")
const PlacesData = preload("res://data/places.gd")
const LessonsData = preload("res://data/lessons.gd")
const CrashLog = preload("res://systems/crash_log.gd")
var m
var t := 0.0
var st := 0
var results: Array = []
var pos0 := Vector3.ZERO
var money0 := 0
var xp0 := 0
var run_res: Dictionary = {}

func _initialize() -> void:
	# ملف حفظ مؤقت — الاختبار عمره ما يلمس حفظ اللاعب الحقيقي
	SaveSystem.path_override = "user://test_save.json"
	CrashLog.path_override = "user://test_logs"
	CrashLog.clear()
	SaveSystem.wipe()
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _ok(name: String, cond: bool, detail := "") -> void:
	results.append({"name": name, "ok": cond, "detail": detail})
	print(("PASS  " if cond else "FAIL  "), name, ("   " + detail if detail != "" else ""))

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.2:
		m.autopilot = false
		m._dismiss_start(true)
		m.clock_min = 9.0 * 60.0
		m._apply_time_of_day(true)
		m._go_to("home")
		st = 1
	elif st == 1 and t > 2.0:
		_ok("اللاعب والكاميرا موجودين", m.player != null and m.cam != null)
		_ok("موديل اللاعب اتحمّل", m.player_model != null)
		var ap = m.player_anim
		_ok("أنيميشن Idle + Walk موجودين", ap != null and ap.has_animation("Idle") and ap.has_animation("Walk"))
		_ok("البيت مبني", m.world != null and m.location == "home")
		m._go_to("street")
		st = 2
	elif st == 2 and t > 3.0:
		_ok("الشارع مبني", m.location == "street" and m.world != null)
		var props := 0
		for n in m.world.find_children("*", "Node3D", true, false):
			if n.has_meta("dynamic"):
				props += 1
		# العدد قلّ من 15 لـ12 لأن 4 بروبس (مظلة/كرتونة/تكييف/أصيص) بقت مبنية بالكود بدل GLB أبيض
		_ok("موديلات ديناميكية في الشارع (عربيات + بروبس)", props >= 10, "عدد=" + str(props))
		_ok("اللاعب واقف على الأرض", absf(m.player.global_position.y - 0.86) < 0.35, "y=" + str(m.player.global_position.y))
		pos0 = m.player.global_position
		var k := InputEventKey.new()
		k.keycode = KEY_W
		k.physical_keycode = KEY_W
		k.pressed = true
		Input.parse_input_event(k)
		st = 3
	elif st == 3 and t > 4.0:
		var d: float = m.player.global_position.distance_to(pos0)
		_ok("المشي بيحرّك اللاعب", d > 0.25, "المسافة=" + str(snapped(d, 0.01)))
		_ok("أنيميشن المشي شغال", m._anim_cur == "Walk", "الحالي=" + m._anim_cur)
		var kr := InputEventKey.new()
		kr.keycode = KEY_W
		kr.physical_keycode = KEY_W
		kr.pressed = false
		Input.parse_input_event(kr)
		m.move_input = Vector2.ZERO
		m._open_work()
		st = 4
	elif st == 4 and t > 4.8:
		_ok("شاشة الدرس فتحت", m.lesson_scr != null and m.work_layer != null)
		_ok("٥ تابات موجودة", m.lesson_scr.tab_btns.size() == 5, "عدد=" + str(m.lesson_scr.tab_btns.size()))
		_ok("المحرر فيه كود البداية", m.lesson_scr.editor != null and m.lesson_scr.editor.text.length() > 0)
		_ok("الكود بلون (syntax highlighter)", m.lesson_scr.editor.syntax_highlighter != null)
		_ok("أرقام السطور ظاهرة", m.lesson_scr.editor.gutters_draw_line_numbers)
		_ok("٥ صفحات محتوى", m.lesson_scr.pages.size() == 5)
		money0 = int(m.stats["money"])
		xp0 = int(m.xp)
		m.lesson_scr.editor.text = "name = \"Omar\"\nage = 25\nprint(f\"مرحبا {name}\")\nprint(f\"عمرك هو {age} سنة\")\n"
		m.lesson_scr._on_code_changed()
		run_res = m.lesson_scr.do_run()
		st = 5
	elif st == 5 and t > 5.4:
		_ok("الكود اشتغل", bool(run_res.get("ok", false)))
		var out: Array = run_res.get("output", [])
		_ok("المخرجات صح", out.size() == 2 and String(out[0]) == "مرحبا Omar" and String(out[1]) == "عمرك هو 25 سنة", str(out))
		m.lesson_scr.do_submit()
		st = 6
	elif st == 6 and t > 5.9:
		_ok("التسليم نجح والدرس اتحفظ", bool(m.lesson_done[1]))
		_ok("الفلوس زادت ١٥٠", int(m.stats["money"]) == money0 + 150, str(money0) + " -> " + str(m.stats["money"]))
		_ok("الخبرة زادت ٤٠", int(m.xp) == xp0 + 40, str(xp0) + " -> " + str(m.xp))
		_ok("عدّاد المهمة ١/١", m.lesson_scr.mission_count.text == "(1/1)", m.lesson_scr.mission_count.text)
		for k in m.lesson_scr.quiz.size():
			m.lesson_scr._quiz_pick(int(m.lesson_scr.quiz[k]["right"]))
			m.lesson_scr._quiz_next()
		st = 20
	elif st == 20 and t > 6.1:
		_ok("الاختبار ٥ أسئلة", m.lesson_scr.quiz.size() == 5, "عدد=" + str(m.lesson_scr.quiz.size()))
		_ok("الاختبار سجّل ٥ من ٥", int(m.stats.get("quiz_vars", 0)) == 5, "النتيجة=" + str(m.stats.get("quiz_vars", 0)))
		m.lesson_scr.editor.text = "name = \"Omar\"\nfield = \"Backend\"\ngoal = \"أول شغلانة\"\nprint(f\"الاسم: {name}\")\nprint(f\"التخصص: {field}\")\nprint(f\"الهدف: {goal}\")\n"
		m.lesson_scr._on_code_changed()
		m.lesson_scr.project_run()
		m.lesson_scr.project_submit()
		st = 21
	elif st == 21 and t > 6.5:
		var projs: Array = m.stats.get("projects", [])
		_ok("المشروع اتسجل في الـCV", projs.size() == 1, "عدد=" + str(projs.size()))
		_ok("المشروع بتاريخ ونتيجة", projs.size() > 0 and String((projs[0] as Dictionary).get("date", "")) != "" and String((projs[0] as Dictionary).get("result", "")) != "")
		m.lesson_scr._on_clear_pressed()
		_ok("المسح بيسأل الأول", m.lesson_scr.confirm_layer.visible)
		st = 7
	elif st == 7 and t > 6.3:
		m.lesson_scr._do_clear()
		_ok("المسح بيمسح الكود", m.lesson_scr.editor.text == "")
		_ok("نافذة التأكيد قفلت", not m.lesson_scr.confirm_layer.visible)
		m._close_work()
		st = 8
	elif st == 8 and t > 6.8:
		_ok("شاشة الدرس قفلت", m.work_layer == null and m.lesson_scr == null)
		_ok("التحكم رجع للاعب", not m.controls_locked)
		var save_money := 12345
		m.stats["money"] = save_money
		m._save()
		m.stats["money"] = 1
		m._load()
		_ok("الحفظ والتحميل شغالين", int(m.stats["money"]) == save_money, "رجع=" + str(m.stats["money"]))
		st = 9
	elif st == 9 and t > 7.2:
		m._go_to("home")
		st = 10
	elif st == 10 and t > 7.8:
		_ok("الرجوع للبيت شغال", m.location == "home" and m.world != null)
		var home_props := 0
		for n in m.world.find_children("*", "Node3D", true, false):
			if String(n.name).begins_with("laptop") or String(n.name).begins_with("books") or String(n.name).begins_with("office_chair"):
				home_props += 1
		_ok("لابتوب + كتب + كرسي في الأوضة", home_props >= 3, "عدد=" + str(home_props))
		m.stats["salary"] = 15000
		m.stats["job_company_name"] = "TechNova"
		m.stats["spec_name"] = "Senior Developer"
		m.salary_day = 1
		m.day = 28
		m._open_salary()
		st = 11
	elif st == 11 and t > 8.6:
		_ok("شاشة الراتب فتحت", m.salary_scr != null and m.controls_locked)
		var bd: Array = m._salary_breakdown()
		var net0 := 15000
		var tr := int(round(net0 * 0.10))
		var hs := int(round(net0 * 0.15))
		var dd := int(round(net0 * 0.10))
		var bs := net0 + dd - tr - hs
		var gr := bs + tr + hs
		_ok("تفصيل الراتب ٦ سطور", bd.size() == 6, "عدد=" + str(bd.size()))
		_ok("الصافي في التفصيل = الراتب", String(bd[5]["value"]) == m.ar_money(net0) + " ج", String(bd[5]["value"]))
		_ok("الإجمالي − الخصم = الصافي", gr - dd == net0 and String(bd[3]["value"]) == m.ar_money(gr) + " ج", String(bd[3]["value"]) + " − " + m.ar_money(dd))
		money0 = int(m.stats["money"])
		m._on_salary_claim()
		st = 12
	elif st == 12 and t > 9.0:
		_ok("قبض الراتب زوّد الفلوس ١٥٠٠٠", int(m.stats["money"]) == money0 + 15000, str(money0) + " -> " + str(m.stats["money"]))
		_ok("مينفعش يقبض تاني نفس الشهر", m._payday_day() > m.day, "القبض الجاي=" + str(m._payday_day()))
		m._close_salary()
		st = 13
	elif st == 13 and t > 9.4:
		_ok("شاشة الراتب قفلت والتحكم رجع", m.salary_scr == null and not m.controls_locked)
		m.stats["spec"] = "back"
		m.stats["interview_company"] = "technova"
		m.stats["interview_company_name"] = "تك نوفا"
		m._iv_company = "technova"
		m._start_interview()
		st = 14
	elif st == 14 and t > 9.9:
		_ok("شاشة المقابلة بتبني بلوحة الوظيفة", m.iv_screen != null and m.iv_screen.side_card != null)
		_ok("٣ أزرار إجابة كبيرة", m.iv_screen.opt_btns.size() == 3, "عدد=" + str(m.iv_screen.opt_btns.size()))
		m.iv_screen.started.emit()
		st = 15
	elif st == 15 and t > 10.3:
		_ok("السؤال اتعرض", m.iv_screen.q_lbl.text.length() > 0)
		var q0: Array = m.iv_qs[0]
		m._iv_answer((int(q0[2]) + 1) % 3)
		st = 16
	elif st == 16 and t > 10.7:
		_ok("الإجابة الغلط بتظهر التصحيح", m.iv_screen.feedback_lbl.text.length() > 0, m.iv_screen.feedback_lbl.text)
		m.iv_correct = 5
		m._iv_finish()
		st = 17
	elif st == 17 and t > 11.2:
		_ok("٥ من ٥ بتدي الوظيفة", String(m.stats.get("job_company", "")) == "technova", String(m.stats.get("job_company", "")))
		_ok("الراتب ١٦٬٥٠٠ (١٥٬٠٠٠ + ١٠٪)", int(m.stats.get("salary", 0)) == 16500, "الراتب=" + str(m.stats.get("salary", 0)))
		m.stats["money"] = 3100
		m.stats["energy"] = 50.0
		m._open_place("hospital")
		st = 30
	elif st == 30 and t > 11.7:
		_ok("شاشة المستشفى فتحت", m.place_scr != null and m.controls_locked)
		_ok("المستشفى فيه فعلين", m.place_scr.act_btns.size() == 2, "عدد=" + str(m.place_scr.act_btns.size()))
		m._on_place_act(0)
		st = 31
	elif st == 31 and t > 12.1:
		_ok("الكشف خصم ٣٠٠ وزوّد الطاقة", int(m.stats["money"]) == 2800 and float(m.stats["energy"]) >= 89.0, "فلوس=" + str(m.stats["money"]) + " طاقة=" + str(m.stats["energy"]))
		var bad: Dictionary = Economy.plan({"money": 10, "energy": 50.0}, {"cost": 300})
		_ok("الاقتصاد بيرفض لو الفلوس مش كفاية", not bool(bad["ok"]) and String(bad["reason"]) != "")
		var noen: Dictionary = Economy.plan({"money": 9999, "energy": 5.0}, {"energy": -20})
		_ok("الاقتصاد بيرفض لو الطاقة مش كفاية", not bool(noen["ok"]))
		var xb: Dictionary = Economy.grant_xp({"money": 0, "xp": 0, "level": 1, "items": {"laptop": true}}, 100)
		_ok("اللابتوب بيزوّد الخبرة ١٥٪", int(xb["gained"]) == 115, "الخبرة=" + str(xb["gained"]))
		var uni: Dictionary = PlacesData.get_place("university")
		_ok("بيانات الجامعة موجودة بفعلين", uni.size() > 0 and (uni["actions"] as Array).size() == 2)
		m._close_place()
		st = 32
	elif st == 32 and t > 12.5:
		_ok("شاشة المكان قفلت والتحكم رجع", m.place_scr == null and not m.controls_locked)
		_ok("٣ دروس في المنهج", LessonsData.count() == 3, "عدد=" + str(LessonsData.count()))
		_ok("الدرس اللي بعده فتح تلقائياً", int(m.lesson_idx) == 1, "المؤشر=" + str(m.lesson_idx))
		var bad_q := 0
		var bad_p := 0
		var ids: Array = []
		for i in LessonsData.count():
			var b: Dictionary = LessonsData.bundle(i)
			var qz: Array = b["quiz"]
			var pj: Dictionary = b["project"]
			ids.append(String((b["lesson"] as Dictionary).get("id", "")))
			if qz.size() != 5:
				bad_q += 1
			for q in qz:
				var right := int((q as Dictionary).get("right", -1))
				if right < 0 or right >= ((q as Dictionary)["opts"] as Array).size() or String((q as Dictionary).get("why", "")) == "":
					bad_q += 1
			if (pj.get("expected", []) as Array).size() == 0 or String(pj.get("brief", "")) == "":
				bad_p += 1
		_ok("كل درس ٥ أسئلة بإجابة صح وتفسير", bad_q == 0, "مشاكل=" + str(bad_q))
		_ok("كل درس مشروع بخطوط متوقعة", bad_p == 0, "مشاكل=" + str(bad_p))
		CrashLog.note("test", "سطر تجريبي من الاختبار")
		_ok("سجل الأعطال بيكتب ويقرا", CrashLog.tail(5).contains("سطر تجريبي من الاختبار"), CrashLog.log_path())
		CrashLog.end_session()
		_ok("مفيش علم كراش بعد قفل نظيف", not FileAccess.file_exists(CrashLog.flag_path()))
		var cf := FileAccess.open(CrashLog.flag_path(), FileAccess.WRITE)
		if cf != null:
			cf.store_string("x")
			cf.close()
		_ok("بيكتشف إن الجلسة اللي فاتت قفلت", CrashLog.start_session())
		_ok("سطر الجهاز فيه نوع النظام", CrashLog.device_line().contains("os="), CrashLog.device_line())
		CrashLog.clear()
		_ok("مسح السجل شغال", CrashLog.tail(3).contains("مفيش سجل"), CrashLog.tail(3))
		_ok("الدروس مختلفة ومش مكررة", ids.size() == 3 and ids[0] != ids[1] and ids[1] != ids[2], str(ids))
		var fails := 0
		for r in results:
			if not bool(r["ok"]):
				fails += 1
		print("")
		print("=========== SUITE ===========")
		print("TOTAL:  ", results.size())
		print("PASSED: ", results.size() - fails)
		print("FAILED: ", fails)
		if fails > 0:
			for r in results:
				if not bool(r["ok"]):
					print("  FAIL: ", r["name"], "  ", r["detail"])
		print("=============================")
		SaveSystem.wipe()
		SaveSystem.path_override = ""
		quit(1 if fails > 0 else 0)
		st = 14
	return false
