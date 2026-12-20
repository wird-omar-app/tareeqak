extends SceneTree
# اختبار المحضر والمحكمة والسابقة — حساب بس، من غير اللعبة.
const CaseFile = preload("res://data/case_file.gd")

var results: Array = []

func _ok(name: String, cond: bool, detail := "") -> void:
	results.append({"name": name, "ok": cond, "detail": detail})

func _initialize() -> void:
	var cf = CaseFile.new()

	# ===== الشهود =====
	_ok("مفيش شهود = صفر", cf.count_witnesses(false, false, 0, false) == 0)
	_ok("كاميرا لوحدها = ١", cf.count_witnesses(true, false, 0, false) == 1)
	_ok("الشهود بيتحسبوا صح", cf.count_witnesses(true, true, 1, true) == 3, str(cf.count_witnesses(true, true, 1, true)))
	_ok("الشهود مش بيعدّوا ٣", cf.count_witnesses(true, true, 2, true) == 3)
	_ok("المارّة كتير مش بيزوّدوا عن ٢", cf.count_witnesses(false, false, 9, false) == 2)

	# ===== المحضر =====
	var none = cf.open("steal_shop", 0, 1)
	_ok("محدش شاف → مفيش محضر", none.is_empty() and cf.pending() == 0)
	_ok("جريمة مش معروفة → مفيش محضر", cf.open("hack_bank", 3, 1).is_empty())

	var c1 = cf.open("steal_shop", 2, 1)
	_ok("المحضر اتفتح", not c1.is_empty() and cf.pending() == 1)
	_ok("الجلسة بعد يوم", int(c1["court_day"]) == 2, str(c1.get("court_day")))
	_ok("أقرب جلسة يوم ٢", cf.next_court_day() == 2)
	_ok("مش مستحقة يوم ١", cf.due(1).is_empty())
	_ok("مستحقة يوم ٢", not cf.due(2).is_empty())
	_ok("مستحقة بعد كده كمان", not cf.due(9).is_empty())

	# ===== الحكم: أول مرة =====
	var cid: int = int(c1["id"])
	var v1 = cf.verdict(cid, "guilty", 5000)
	_ok("إقرار بالذنب = غرامة مخفّفة ٩٠٠", int(v1["fine"]) == 900, str(v1.get("fine")))
	_ok("أول مرة مفيش حبس", int(v1["days"]) == 0)
	_ok("أول مرة السابقة بتبقى ١", int(v1["record_after"]) == 1)
	_ok("مفيش براءة مع الإقرار", not bool(v1["acquit"]))
	cf.apply(v1)
	_ok("القضية اتقفلت بعد الحكم", cf.pending() == 0)
	_ok("السابقة اتسجلت", cf.record == 1)

	# ===== الدفاع =====
	var c2 = cf.open("steal_shop", 1, 5)
	var v2 = cf.verdict(int(c2["id"]), "defend", 5000)
	_ok("شاهد واحد → براءة", bool(v2["acquit"]) and int(v2["fine"]) == 0)
	_ok("البراءة مش بتزوّد سوابق", int(v2["record_after"]) == 1)
	cf.apply(v2)
	_ok("البراءة بتقفل القضية", cf.pending() == 0 and cf.record == 1)

	var c3 = cf.open("steal_shop", 3, 5)
	var v3 = cf.verdict(int(c3["id"]), "defend", 5000)
	_ok("شهود كتير → الغرامة بتتزوّد", int(v3["fine"]) == 2000, str(v3.get("fine")))
	cf.apply(v3)
	_ok("السابقة بقت ٢", cf.record == 2)

	# ===== السوابق بترفع العقوبة =====
	cf.record = 3
	var c4 = cf.open("steal_shop", 2, 9)
	var v4 = cf.verdict(int(c4["id"]), "guilty", 9000)
	_ok("٣ سوابق + سرقة محل = حبس", int(v4["days"]) == 2, str(v4.get("days")))
	_ok("غرامة السوابق ١٨٠٠", int(v4["fine"]) == 1800, str(v4.get("fine")))
	_ok("السابقة بتبقى ٤", int(v4["record_after"]) == 4)

	# ===== الفلوس مش كفاية =====
	var c5 = cf.open("mugging", 2, 9)
	var v5 = cf.verdict(int(c5["id"]), "guilty", 100)
	_ok("الغرامة مبتعديش اللي معاك", int(v5["fine"]) == 100, str(v5.get("fine")))

	# ===== سرقة عربية =====
	var c6 = cf.open("steal_car", 2, 9)
	var v6 = cf.verdict(int(c6["id"]), "guilty", 9000)
	_ok("سرقة عربية وزنها تقيل → حبس", int(v6["days"]) >= 2, str(v6.get("days")))

	# ===== حكم مش موجود =====
	_ok("قضية مش موجودة → مفيش حكم", cf.verdict(999, "guilty", 100).is_empty())
	_ok("حكم غريب → مفيش حكم", cf.verdict(int(c6["id"]), "bribe", 100).is_empty())

	# ===== النص =====
	_ok("نص السجل فيه رقم عربي", cf.record_text().contains("٣"), cf.record_text())
	_ok("نص المحضر فيه الاسم", cf.case_text(c6).contains("سرقة عربية"), cf.case_text(c6))

	var fails := 0
	for r in results:
		if not bool(r["ok"]):
			fails += 1
	print("")
	print("=========== CASE FILE ===========")
	print("TOTAL:  ", results.size())
	print("PASSED: ", results.size() - fails)
	print("FAILED: ", fails)
	for r in results:
		if not bool(r["ok"]):
			print("  FAIL: ", r["name"], "  ", r["detail"])
	print("=================================")
	quit(1 if fails > 0 else 0)
