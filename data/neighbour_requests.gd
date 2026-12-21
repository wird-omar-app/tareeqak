extends RefCounted
# بنك طلبات الجيران: ١٠٠٬٠٠٠ طلب في ملف نصي مفصول بـtab.
# الملف بيتقرا مرة واحدة، وكل فتحة باب بتختار ٥ عشوائي بدون تكرار.

const PATH := "res://data/neighbour_requests.txt"

const PLACES := ["shop_door", "market", "cafe_door", "garage_door", "mosque_door",
	"civil_door", "hospital_door", "university_door", "court_door", "tech_door",
	"bus_stop", "pump", "dealer", "traffic"]
const PLACE_NAMES := ["البقالة", "سوق الخضار", "القهوة", "الورشة", "الجامع",
	"السجل المدني", "المستشفى", "الجامعة", "المحكمة", "الشركة",
	"موقف الأتوبيس", "بنزين", "معرض العربيات", "المرور"]
const NPCS := ["mom", "owner", "karim", "boss", "manager"]
const NPC_NAMES := ["أمك", "الأسطى رجب", "كريم", "المدير", "مدير الشركة"]
const KINDS := ["fetch", "talk", "pay", "carry", "check", "work"]
const KIND_NAMES := ["هات حاجة", "كلّم حد", "وصّل فلوس", "وصّل حاجة", "اتطمن", "اشتغل"]
const WHO := ["family", "old", "kids", "worker", "any"]

var lines := PackedStringArray()
var loaded := false

func load_all() -> bool:
	if loaded:
		return true
	if not FileAccess.file_exists(PATH):
		return false
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	lines = txt.split("\n", false)
	loaded = lines.size() > 0
	return loaded

func count() -> int:
	return lines.size()

# بيرجع ٥ طلبات عشوائية بدون تكرار. who اختياري لتصفية شخصية الجار.
func pick_five(rng: RandomNumberGenerator, who := "") -> Array:
	var out: Array = []
	if not load_all():
		return out
	var want := -1
	if who != "":
		want = WHO.find(who)
	var guard := 0
	while out.size() < 5 and guard < 400:
		guard += 1
		var idx := rng.randi_range(0, lines.size() - 1)
		var r := parse(idx)
		if r.is_empty():
			continue
		if want >= 0 and int(r["who"]) != want and int(r["who"]) != WHO.find("any"):
			continue
		var dup := false
		for o in out:
			if int(o["idx"]) == idx:
				dup = true
				break
		if dup:
			continue
		out.append(r)
	# لو التصفية ضيّقت كتير، نكمّل من غيرها
	while out.size() < 5 and guard < 800:
		guard += 1
		var idx2 := rng.randi_range(0, lines.size() - 1)
		var dup2 := false
		for o in out:
			if int(o["idx"]) == idx2:
				dup2 = true
				break
		if dup2:
			continue
		var r2 := parse(idx2)
		if not r2.is_empty():
			out.append(r2)
	return out

func parse(idx: int) -> Dictionary:
	if idx < 0 or idx >= lines.size():
		return {}
	var parts := String(lines[idx]).split("\t", false)
	if parts.size() < 9:
		return {}
	return {
		"idx": idx,
		"text": parts[0],
		"kind": int(parts[1]),
		"place": int(parts[2]),
		"place_to": int(parts[3]),
		"npc": int(parts[4]),
		"cost": int(parts[5]),
		"reward": int(parts[6]),
		"minutes": int(parts[7]),
		"who": int(parts[8]),
	}

func place_name(i: int) -> String:
	if i < 0 or i >= PLACE_NAMES.size():
		return ""
	return PLACE_NAMES[i]

func npc_name(i: int) -> String:
	if i < 0 or i >= NPC_NAMES.size():
		return ""
	return NPC_NAMES[i]
