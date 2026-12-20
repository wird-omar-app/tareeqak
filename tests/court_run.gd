extends SceneTree
# اختبار سلسلة الجريمة في اللعبة نفسها: سرقة → محضر → محكمة → حكم → سابقة.
var m
var results: Array = []

func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _ok(name: String, cond: bool, detail := "") -> void:
	results.append({"name": name, "ok": cond, "detail": detail})

func _run() -> void:
	await _frames(60)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(5)
	m._go_to("street")
	await _frames(30)

	# نهار: الكاميرا والكاشير شايفين → محضر لازم يفتح
	m.clock_min = 12.0 * 60.0
	var day0: int = m.day
	var c: Dictionary = m._file_case("steal_shop")
	_ok("المحضر اتفتح في اللعبة", not c.is_empty(), str(c))
	_ok("القضية مقيّدة", m.case_file.pending() == 1, str(m.case_file.pending()))
	_ok("الجلسة بعد يوم", int(c.get("court_day", 0)) == day0 + 1, str(c.get("court_day")))
	_ok("فيه شهود", int(c.get("witnesses", 0)) >= 2, str(c.get("witnesses")))

	# قبل الميعاد: مفيش جلسة
	m._court_enter()
	await _frames(3)
	_ok("قبل الميعاد مفيش قاعة", m.court_open == false)
	_ok("المحكمة بتقول المعاد", m.case_file.next_court_day() == day0 + 1)

	# يوم الجلسة
	m.day = int(c["court_day"])
	var money0: int = int(m.stats["money"])
	m._court_enter()
	await _frames(3)
	_ok("قاعة المحكمة اتفتحت", m.court_open == true)
	_ok("العنوان مكتوب", m.court_title != null and m.court_title.text.contains("سرقة محل"), m.court_title.text.substr(0, 40) if m.court_title else "")
	_ok("الكاميرا مقفولة واللاعب واقف", m.controls_locked == true)

	m._court_choice("guilty")
	await _frames(3)
	var spent: int = money0 - int(m.stats["money"])
	_ok("الحكم نفّذ غرامة", spent == 900, str(spent))
	_ok("السابقة اتسجلت", m.case_file.record == 1, str(m.case_file.record))
	_ok("القضية اتقفلت", m.case_file.pending() == 0)
	_ok("التحكم رجع", m.controls_locked == false)

	# السابقة بتفضل بعد الحفظ والتحميل
	m._save()
	m.stats["record"] = 0
	m.case_file.record = 0
	m._load()
	_ok("السابقة بتفضل بعد الحفظ", m.case_file.record == 1, str(m.case_file.record))

	# شاهد واحد + دفاع = براءة
	var c2: Dictionary = m.case_file.open("steal_shop", 1, m.day)
	m.day = int(c2["court_day"])
	m._court_enter()
	await _frames(3)
	var money1: int = int(m.stats["money"])
	m._court_choice("defend")
	await _frames(3)
	_ok("البراءة مش بتاخد فلوس", int(m.stats["money"]) == money1, str(int(m.stats["money"]) - money1))
	_ok("البراءة مش بتزوّد سوابق", m.case_file.record == 1, str(m.case_file.record))
	_ok("القضية اتقفلت بالبراءة", m.case_file.pending() == 0)

	# ٣ سوابق + سرقة محل = حبس
	m.case_file.record = 3
	var c3: Dictionary = m.case_file.open("steal_shop", 3, m.day)
	m.day = int(c3["court_day"])
	var day_before: int = m.day
	m._court_enter()
	await _frames(3)
	m._court_choice("guilty")
	await _frames(60)
	_ok("الحكم بالحبس عدّى أيام", m.day == day_before + 2, str(m.day - day_before))
	_ok("السابقة بقت ٤", m.case_file.record == 4, str(m.case_file.record))
	_ok("التحكم رجع بعد الحبس", m.controls_locked == false)

	# الهروب من القاعة بيسيب القضية مفتوحة
	var c4: Dictionary = m.case_file.open("mugging", 2, m.day)
	m.day = int(c4["court_day"])
	m._court_enter()
	await _frames(3)
	m._court_choice("leave")
	await _frames(3)
	_ok("الهروب بيسيب القضية", m.case_file.pending() == 1)
	_ok("القاعة اتقفلت", m.court_open == false)

	var fails := 0
	for r in results:
		if not bool(r["ok"]):
			fails += 1
	print("")
	print("=========== COURT CHAIN ===========")
	print("TOTAL:  ", results.size())
	print("PASSED: ", results.size() - fails)
	print("FAILED: ", fails)
	for r in results:
		if not bool(r["ok"]):
			print("  FAIL: ", r["name"], "  ", r["detail"])
	print("===================================")
	quit(1 if fails > 0 else 0)
