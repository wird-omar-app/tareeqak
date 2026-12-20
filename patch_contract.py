import io
p = '/downloads/devlife/scripts/main.gd'
s = io.open(p, encoding='utf-8').read()

# ---------- ١) النظام كامل قبل _sub_daily_tick ----------
anchor = "func _sub_daily_tick() -> void:"
assert anchor in s
block = '''# ============ عقد اليومية + الإيجار ============
# الدورة: عقد النهاردة → فلوس → إيجار → لازم عقد بكرة. من غير الاتنين مع بعض،
# الفلوس مجرد رقم بيزيد ومفيش حاجة بتطارد اللاعب.

const RENT_EVERY_DAYS := 7
const RENT_AMOUNT := 600
const CONTRACT_DEADLINE := 22.0 * 60.0

var contract_panel: Panel = null
var contract_title: Label = null
var contract_line: Label = null
var rent_line: Label = null
var _contract_cache := ""

func _contract_text() -> String:
	match String(stats.get("contract_id", "lessons")):
		"work":
			return "خلّص مهمة شغل في الشركة"
		"errand":
			return "عدّي على السجل المدني"
	return "سلّم ٣ دروس برمجة"

func _contract_target() -> int:
	match String(stats.get("contract_id", "lessons")):
		"work":
			return 1
		"errand":
			return 1
	return 3

func _contract_pay() -> int:
	match String(stats.get("contract_id", "lessons")):
		"work":
			return 400
		"errand":
			return 250
	return 350

func _contract_prog_now() -> int:
	match String(stats.get("contract_id", "lessons")):
		"work":
			return int(stats.get("today_work", 0))
		"errand":
			return int(stats.get("today_errand", 0))
	return int(stats.get("today_lessons", 0))

func _contract_new_day() -> void:
	stats["today_lessons"] = 0
	stats["today_work"] = 0
	stats["today_errand"] = 0
	stats["contract_done"] = false
	stats["contract_prog"] = 0
	stats["contract_day"] = day
	var pool := ["lessons", "work", "errand"]
	var pick: String = String(pool[posmod(day * 7 + 3, pool.size())])
	if day < 2:
		pick = "lessons"
	stats["contract_id"] = pick
	_contract_cache = ""
	_contract_paint()
	_show_toast("عقد اليومية: " + _contract_text() + " — قبل ١٠ بالليل.", 5.5)

func _contract_tick() -> void:
	if int(stats.get("contract_day", -1)) != day:
		return
	if String(stats.get("contract_id", "lessons")) == "errand" and location == "civil":
		stats["today_errand"] = 1
	var prog := _contract_prog_now()
	stats["contract_prog"] = prog
	if not bool(stats.get("contract_done", false)):
		if prog >= _contract_target():
			stats["contract_done"] = true
			var pay := _contract_pay()
			stats["money"] = int(stats["money"]) + pay
			stats["mood"] = minf(100.0, float(stats["mood"]) + 8.0)
			_show_toast("العقد خلص. " + ar_money(pay) + " جنيه نزلوا، ومزاجك اتحسن.", 4.5)
			_save()
		elif clock_min >= CONTRACT_DEADLINE:
			stats["contract_done"] = true
			stats["mood"] = maxf(0.0, float(stats["mood"]) - 12.0)
			stats["energy"] = maxf(0.0, float(stats["energy"]) - 6.0)
			stats["money"] = maxi(0, int(stats["money"]) - 50)
			_show_toast("فوّت عقد اليومية. مزاجك نزل، و٥٠ جنيه غرامة.", 5.0)
			_save()
	_contract_paint()

func _rent_check() -> void:
	var due := int(stats.get("rent_due_day", RENT_EVERY_DAYS))
	if day < due:
		return
	stats["rent_due_day"] = due + RENT_EVERY_DAYS
	if int(stats["money"]) >= RENT_AMOUNT:
		stats["money"] = int(stats["money"]) - RENT_AMOUNT
		_show_toast("الإيجار: " + ar_money(RENT_AMOUNT) + " جنيه اتخصموا. فاضل ٧ أيام.", 5.0)
	elif not bool(stats.get("rent_helped", false)):
		stats["rent_helped"] = true
		_show_toast("الإيجار كان هيعدّي. أمك سددته المرة دي — دي آخر مرة.", 6.0)
	else:
		stats["mood"] = maxf(0.0, float(stats["mood"]) - 20.0)
		stats["energy"] = maxf(0.0, float(stats["energy"]) - 10.0)
		var t := int(stats.get("home_tier", 0))
		if t > 0:
			stats["home_tier"] = t - 1
			_show_toast("مقدرتش تسدد الإيجار. نزلت لسكن أرخص، ومزاجك في الأرض.", 6.0)
		else:
			_show_toast("مقدرتش تسدد الإيجار. مزاجك في الأرض وطاقتك نزلت.", 6.0)
	_save()
	_contract_cache = ""
	_contract_paint()

func _build_contract_panel() -> void:
	contract_panel = Panel.new()
	contract_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.106, 0.165, 0.29, 0.94), 16, Color(1, 0.79, 0.25, 0.30)))
	contract_panel.anchor_left = 0.0
	contract_panel.anchor_right = 0.0
	contract_panel.anchor_top = 0.0
	contract_panel.anchor_bottom = 0.0
	contract_panel.offset_left = 20
	contract_panel.offset_right = 330
	contract_panel.offset_top = 380
	contract_panel.offset_bottom = 492
	contract_panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	contract_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(contract_panel)
	contract_title = Label.new()
	contract_title.text = "عقد اليومية"
	if font_b:
		contract_title.add_theme_font_override("font", font_b)
	contract_title.add_theme_font_size_override("font_size", 17)
	contract_title.add_theme_color_override("font_color", Color("#ffc940"))
	contract_title.position = Vector2(14, 10)
	contract_title.size = Vector2(282, 24)
	contract_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	contract_title.layout_direction = Control.LAYOUT_DIRECTION_RTL
	contract_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contract_panel.add_child(contract_title)
	contract_line = Label.new()
	if font_b:
		contract_line.add_theme_font_override("font", font_b)
	contract_line.add_theme_font_size_override("font_size", 16)
	contract_line.add_theme_color_override("font_color", Color("#f3ecdd"))
	contract_line.position = Vector2(14, 36)
	contract_line.size = Vector2(282, 46)
	contract_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	contract_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	contract_line.layout_direction = Control.LAYOUT_DIRECTION_RTL
	contract_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contract_panel.add_child(contract_line)
	rent_line = Label.new()
	if font_b:
		rent_line.add_theme_font_override("font", font_b)
	rent_line.add_theme_font_size_override("font_size", 15)
	rent_line.add_theme_color_override("font_color", Color("#9fe8ff"))
	rent_line.position = Vector2(14, 86)
	rent_line.size = Vector2(282, 24)
	rent_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rent_line.layout_direction = Control.LAYOUT_DIRECTION_RTL
	rent_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contract_panel.add_child(rent_line)
	_contract_cache = ""
	_contract_paint()

func _contract_paint() -> void:
	if contract_line == null or rent_line == null:
		return
	var left := int(round(CONTRACT_DEADLINE - clock_min))
	var state := ""
	if bool(stats.get("contract_done", false)):
		state = "خلص النهاردة ✓"
	else:
		state = "%d/%d · فاضل %d ساعة" % [_contract_prog_now(), _contract_target(), maxi(0, int(left / 60.0))]
	var rent_left := int(stats.get("rent_due_day", RENT_EVERY_DAYS)) - day
	var rent_txt := ""
	if rent_left <= 0:
		rent_txt = "الإيجار مستحق النهاردة"
	elif rent_left == 1:
		rent_txt = "الإيجار بكرة · " + ar_money(RENT_AMOUNT)
	else:
		rent_txt = "الإيجار بعد %d يوم · %s" % [rent_left, ar_money(RENT_AMOUNT)]
	var key := _contract_text() + "|" + state + "|" + rent_txt
	if key == _contract_cache:
		return
	_contract_cache = key
	contract_line.text = _contract_text() + "\\n" + state
	rent_line.text = rent_txt
	rent_line.add_theme_color_override("font_color", Color("#ff8f7a") if rent_left <= 1 else Color("#9fe8ff"))

'''
s = s.replace(anchor, block + anchor, 1)

# ---------- ٢) هوك تغيير اليوم ----------
old_day = '''			_sub_daily_tick()
			_award_check()'''
new_day = '''			_sub_daily_tick()
			_contract_new_day()
			_rent_check()
			_award_check()'''
assert old_day in s
s = s.replace(old_day, new_day, 1)

# ---------- ٣) الدروس ----------
old_l = '''	lesson_done[mini(lesson_idx + 1, 5)] = true'''
new_l = '''	lesson_done[mini(lesson_idx + 1, 5)] = true
	stats["today_lessons"] = int(stats.get("today_lessons", 0)) + 1'''
assert old_l in s
s = s.replace(old_l, new_l, 1)

# ---------- ٤) الشغل ----------
old_w = '''		stats["obj_worked"] = int(stats.get("obj_worked", 0)) + 1'''
new_w = '''		stats["obj_worked"] = int(stats.get("obj_worked", 0)) + 1
		stats["today_work"] = int(stats.get("today_work", 0)) + 1'''
assert old_w in s
s = s.replace(old_w, new_w, 1)

# ---------- ٥) بانل الواجهة ----------
old_p = '''	root.add_child(mission_panel)'''
new_p = '''	root.add_child(mission_panel)
	_build_contract_panel()'''
assert old_p in s
s = s.replace(old_p, new_p, 1)

# ---------- ٦) نداء التحديث ----------
old_t = '''	_find_target()
	_auto_doors(delta)
	_update_hud()'''
new_t = '''	_find_target()
	_auto_doors(delta)
	_contract_tick()
	_update_hud()'''
assert old_t in s
s = s.replace(old_t, new_t, 1)

io.open(p, 'w', encoding='utf-8').write(s)
print('patched')
