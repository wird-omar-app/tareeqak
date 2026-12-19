extends SceneTree
# اختبار انحدار لكل تفاعلات الشقة/الشارع/المحلات اللي كانت ميتة بسبب الـwildcard في نص الـmatch.
# بيمشي على القايمة بنداء مباشر: بيظبط المكان، بيحط near_target، بينادي _interact()، وبيطبع النتيجة.
# التشغيل: xvfb-run -a ~/godot/Godot_v4.8-stable_linux.x86_64 --path . --script ./tests/bot_interactions.gd

var m
var t := 0.0
var started := false
var steps: Array = []
var i := 0
var wait := 0
var pending := false
var prev := {}

func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _snap() -> Dictionary:
	return {
		"money": int(m.stats["money"]),
		"loc": m.location,
		"mug": m.mug_open,
		"police": m.police_open,
		"car": bool(m.stats.get("has_car", false)),
		"driving": m.driving,
		"energy": int(m.stats["energy"]),
		"mood": int(m.stats["mood"]),
		"health": int(m.stats["health"]),
		"notes": m.notes_layer != null,
		"clock": int(m.clock_min),
	}

func _diff(a: Dictionary, b: Dictionary) -> String:
	var out := []
	for k in a.keys():
		if a[k] != b[k]:
			out.append("%s:%s→%s" % [k, str(a[k]), str(b[k])])
	return ", ".join(out) if out.size() > 0 else "(مفيش تغيير)"

func _process(delta: float) -> bool:
	t += delta
	if not started:
		if t > 0.2:
			started = true
			m.autopilot = true
			m.ap_steps = []
			m._dismiss_start(true)
			m.stats["money"] = 20000
			steps = [
				{"loc": "street", "id": "dealer", "name": "المعرض"},
				{"loc": "street", "id": "pump", "name": "البنزين"},
				{"loc": "street", "id": "traffic", "name": "المرور"},
				{"loc": "street", "id": "market", "name": "سوق الخضار"},
				{"loc": "street", "id": "shop_door", "name": "باب البقالة"},
				{"loc": "shop", "id": "buy_food", "name": "أكل من البقالة"},
				{"loc": "shop", "id": "cashier", "name": "كاشير البقالة"},
				{"loc": "shop", "id": "shop_exit", "name": "خروج البقالة"},
				{"loc": "street", "id": "cafe_door", "name": "باب القهوة"},
				{"loc": "cafe", "id": "cafe_tea", "name": "شاي القهوة"},
				{"loc": "cafe", "id": "cafe_exit", "name": "خروج القهوة"},
				{"loc": "street", "id": "garage_door", "name": "باب الورشة"},
				{"loc": "garage", "id": "garage_fix", "name": "تصليح في الورشة"},
				{"loc": "garage", "id": "garage_exit", "name": "خروج الورشة"},
				{"loc": "street", "id": "mosque_door", "name": "باب الجامع"},
				{"loc": "mosque", "id": "mosque_pray", "name": "صلاة في الجامع"},
				{"loc": "mosque", "id": "mosque_exit", "name": "خروج الجامع"},
				{"loc": "street", "id": "civil_door", "name": "باب السجل المدني"},
				{"loc": "civil", "id": "civil_queue", "name": "طابور السجل المدني"},
				{"loc": "civil", "id": "civil_exit", "name": "خروج السجل المدني"},
				{"loc": "street", "id": "tech_door", "name": "باب الشركة"},
				{"loc": "office", "id": "manager", "name": "المدير"},
				{"loc": "office", "id": "office_exit", "name": "خروج الشركة"},
				{"loc": "street", "id": "home_door", "name": "باب الشقة من الشارع"},
				{"prep": "car", "loc": "street", "id": "car", "name": "اركب العربية"},
				{"loc": "street", "id": "car", "name": "انزل من العربية"},
				{"loc": "garage", "id": "garage_fix", "name": "تصليح بالعربية"},
				{"loc": "civil", "id": "civil_queue", "name": "تجديد البطاقة"},
			]
			print("START loc=", m.location, " money=", int(m.stats["money"]))
		return false

	if wait > 0:
		wait -= 1
		return false

	if pending:
		# خلص التفاعل — نسجّل الفرق
		var now := _snap()
		var st: Dictionary = steps[i]
		print("RESULT [%s] %s  %s" % [st["name"], st["id"], _diff(prev, now)])
		if m.mug_open:
			m._bus_close()
		if m.notes_layer != null:
			m.notes_layer.queue_free()
			m.notes_layer = null
		if m.police_open:
			m._police_close()
		i += 1
		pending = false
		if i >= steps.size():
			print("DONE all interactions")
			quit()
		return false

	var st2: Dictionary = steps[i]
	if st2.has("prep") and String(st2["prep"]) == "car":
		m.stats["has_car"] = true
		m.stats["car_kind"] = "accent"
		m.stats["car_value"] = 15000
		st2.erase("prep")
	if m.location != String(st2["loc"]):
		if m.controls_locked:
			return false
		m._go_to(String(st2["loc"]))
		wait = 45
		return false
	if m.controls_locked:
		return false
	m.near_target = {"id": String(st2["id"]), "label": "", "pos": m.player.global_position}
	prev = _snap()
	m._interact()
	wait = 6
	pending = true
	if t > 200.0:
		print("TIMEOUT at step ", i)
		quit()
	return false
