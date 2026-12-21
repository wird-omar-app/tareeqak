extends SceneTree
# اختبار أبواب الجيران: الباب بيتفتح، والبانل بيطلع ٥ طلبات، والقبول بيدخل القايمة.
var m
var results: Array = []

func _initialize() -> void:
	root.size = Vector2i(640, 360)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _ok(name: String, cond: bool, detail := "") -> void:
	results.append({"name": name, "ok": cond, "detail": detail})

func _run() -> void:
	await _frames(55)
	m.autopilot = false
	m._dismiss_start(true)
	await _frames(4)
	m._go_to("street")
	await _frames(30)
	_ok("٣ أبواب جيران", m.doors.size() == 3, str(m.doors.size()))
	_ok("البنك اتحمّل", m.nreq_bank != null and m.nreq_bank.count() == 100000, str(m.nreq_bank.count() if m.nreq_bank else -1))

	# جار بيفتح
	m._door_call("nbr1", "knock")
	await _frames(50)
	_ok("الباب اتفتح", bool(m.doors[0]["node"].is_open))
	_ok("البانل ظهر", m.nreq_panel != null and m.nreq_panel.visible)
	_ok("٥ طلبات معروضة", m.nreq_offer.size() == 5, str(m.nreq_offer.size()))
	var texts := {}
	for r in m.nreq_offer:
		texts[String(r["text"])] = true
	_ok("مفيش تكرار", texts.size() == 5, str(texts.size()))

	var before: int = m.my_tasks.size()
	m._nreq_take(0)
	await _frames(3)
	_ok("الطلب دخل قايمة المهام", m.my_tasks.size() == before + 1, str(m.my_tasks.size()))
	_ok("البانل اتقفل", not m.nreq_panel.visible)

	# جار مشغول
	var d2: Dictionary = m._door_by_id("nbr2")
	_ok("جار مشغول", String(d2["state"]) == "busy", String(d2["state"]))
	m._door_call("nbr2", "bell")
	await _frames(20)
	_ok("المشغول مش بيفتح", not bool(d2["node"].is_open))

	var fails := 0
	for r in results:
		if not bool(r["ok"]):
			fails += 1
	print("")
	print("=========== NEIGHBOUR DOORS ===========")
	print("TOTAL:  ", results.size())
	print("PASSED: ", results.size() - fails)
	print("FAILED: ", fails)
	for r in results:
		if not bool(r["ok"]):
			print("  FAIL: ", r["name"], "  ", r["detail"])
	print("=======================================")
	quit(1 if fails > 0 else 0)
