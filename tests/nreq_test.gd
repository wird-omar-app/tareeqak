extends SceneTree
# اختبار بنك طلبات الجيران: التحميل، الخمسة، عدم التكرار، صحة الحقول.
const NR = preload("res://data/neighbour_requests.gd")

var results: Array = []

func _ok(name: String, cond: bool, detail := "") -> void:
	results.append({"name": name, "ok": cond, "detail": detail})

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var nr = NR.new()
	_ok("الملف بيتحمّل", nr.load_all())
	_ok("فيه ١٠٠٬٠٠٠ طلب", nr.count() == 100000, str(nr.count()))
	print("LOAD_MS=", Time.get_ticks_msec() - t0)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var bad_fields := 0
	var bad_place := 0
	var bad_reward := 0
	var latin := 0
	for round_i in 40:
		var five: Array = nr.pick_five(rng)
		if five.size() != 5:
			bad_fields += 1
		var seen := {}
		for r in five:
			if seen.has(int(r["idx"])):
				bad_fields += 1
			seen[int(r["idx"])] = true
			if int(r["reward"]) < 10 or int(r["reward"]) > 150:
				bad_reward += 1
			var k := int(r["kind"])
			if k == 1:
				if int(r["npc"]) < 0:
					bad_fields += 1
			elif k == 3:
				if int(r["place"]) < 0 or int(r["place_to"]) < 0 or int(r["place"]) == int(r["place_to"]):
					bad_place += 1
			else:
				if int(r["place"]) < 0:
					bad_place += 1
			if String(r["text"]).is_empty():
				bad_fields += 1
			for ch in String(r["text"]):
				if ch >= "a" and ch <= "z":
					latin += 1
					break
	_ok("كل فتحة بتطلع ٥", bad_fields == 0, str(bad_fields))
	_ok("مفيش تكرار في نفس الفتحة", bad_fields == 0)
	_ok("كل الأماكن موجودة", bad_place == 0, str(bad_place))
	_ok("المكافأة ١٠–١٥٠", bad_reward == 0, str(bad_reward))
	_ok("مفيش حرف لاتيني", latin == 0, str(latin))

	# التصفية بالشخصية
	var fam: Array = nr.pick_five(rng, "family")
	var ok_who := true
	for r in fam:
		if int(r["who"]) != 0 and int(r["who"]) != 4:
			ok_who = false
	_ok("تصفية family شغالة", fam.size() == 5 and ok_who, str(fam.size()))

	var fails := 0
	for r in results:
		if not bool(r["ok"]):
			fails += 1
	print("")
	print("=========== NEIGHBOUR BANK ===========")
	print("TOTAL:  ", results.size())
	print("PASSED: ", results.size() - fails)
	print("FAILED: ", fails)
	for r in results:
		if not bool(r["ok"]):
			print("  FAIL: ", r["name"], "  ", r["detail"])
	print("======================================")
	quit(1 if fails > 0 else 0)
