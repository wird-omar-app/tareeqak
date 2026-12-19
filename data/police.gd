extends RefCounted
# نظام المطلوب (wanted): الجرايم بترفع الحرارة، والحرارة بتنزل لو هديت.
# مفيش أي مشاهد أو مجسمات هنا — ده حساب بس، عشان يتختبر لوحده.

const MAX_LEVEL := 5

# كل جريمة: اسمها، حرارتها، وأقل مستوى مطلوب عشان تتحسب
const CRIMES := {
	"speeding": {"name": "سرعة زيادة", "heat": 0.6, "fine": 150},
	"hit_car": {"name": "خبط عربية", "heat": 1.2, "fine": 300},
	"hit_person": {"name": "خبط حد", "heat": 2.6, "fine": 800},
	"run_red": {"name": "عدّى إشارة", "heat": 1.0, "fine": 250},
	"steal_shop": {"name": "سرقة محل", "heat": 2.2, "fine": 1200},
	"mugging": {"name": "قطعة طريق", "heat": 2.8, "fine": 1500},
	"steal_car": {"name": "سرقة عربية", "heat": 3.2, "fine": 2500},
	"escape": {"name": "هروب من دورية", "heat": 1.4, "fine": 400},
	"resist": {"name": "مقاومة تفتيش", "heat": 1.8, "fine": 700},
}

# عتبات النجوم
const LEVEL_HEAT := [0.0, 1.0, 3.0, 5.5, 8.5, 12.0]

# الحرارة بتنزل كل ثانية لو مفيش جريمة جديدة؛ الهدوء الكامل بعد ٤٥ ثانية
const COOL_PER_SEC := 0.22
const COOL_DELAY := 45.0

var heat := 0.0
var calm_time := 0.0
var crimes: Array = []          # سجل: [{id, name, fine}]
var level := 0
var chase := false              # دورية بتطارد؟
var stopped := false            # اللاعب وقف للدورية؟

func report(crime_id: String) -> void:
	if not CRIMES.has(crime_id):
		return
	var c: Dictionary = CRIMES[crime_id]
	heat += float(c["heat"])
	calm_time = 0.0
	crimes.append({"id": crime_id, "name": c["name"], "fine": c["fine"]})
	level = level_for(heat)
	if level >= 2:
		chase = true

func level_for(h: float) -> int:
	var lv := 0
	for i in range(1, LEVEL_HEAT.size()):
		if h >= float(LEVEL_HEAT[i]):
			lv = i
	return mini(lv, MAX_LEVEL)

func tick(delta: float) -> void:
	calm_time += delta
	if calm_time < COOL_DELAY:
		return
	heat = maxf(0.0, heat - COOL_PER_SEC * delta)
	var new_level := level_for(heat)
	if new_level < level:
		level = new_level
		if level == 0:
			chase = false
			stopped = false
			crimes.clear()

func total_fine() -> int:
	var sum := 0
	for c in crimes:
		sum += int(c["fine"])
	return sum

# لو اللاعب وقف والعربية جنبه: تفتيش
func inspect(stopped_car: bool, has_weapon: bool) -> String:
	if level == 0:
		return "none"
	if not stopped_car:
		report("resist")
		return "resist"
	if has_weapon or level >= 4:
		return "arrest"
	return "fine"

func stars() -> int:
	return level

# ================= الكمين المصري =================
# الأوراق اللي العسكري بيطلبها: رخصة قيادة، رخصة عربية، تأمين.
var docs := {"license": true, "car_license": true, "insurance": false, "id": true}
var cash_on_hand := 0
var jailed_hours := 0

const DOC_FINE := {"license": 500, "car_license": 400, "insurance": 600, "id": 300}
const CALL_FEE := 250          # مصاريف حد يجيبلك الأوراق من البيت
const REPORT_FEE := 300        # مصاريف المحضر لما تبقى معاكش أوراق خالص
const POCKET_TAKE := 0.35      # العسكري بياخد نسبة من اللي في جيبك لو شك فيك

func missing_docs() -> Array:
	var out := []
	for k in ["license", "car_license", "insurance", "id"]:
		if not bool(docs[k]):
			out.append(k)
	return out

# بينادي عليه العسكري في الكمين. بيرجّع الخيارات المتاحة وحالتها.
func checkpoint_options() -> Array:
	var missing := missing_docs()
	var opts := []
	var fine_if_show := 0
	for m in missing:
		fine_if_show += int(DOC_FINE[m])
	opts.append({"id": "show", "label": "وريهم الأوراق", "ok": true, "cost": fine_if_show})
	var n := maxi(1, missing.size())
	opts.append({"id": "call_home", "label": "اتصل بالبيت يجيبوا الأوراق", "ok": true, "cost": CALL_FEE * n})
	opts.append({"id": "no_docs", "label": "مش معايا أوراق", "ok": true, "cost": fine_if_show + REPORT_FEE})
	opts.append({"id": "run", "label": "اجري", "ok": true, "cost": 0})
	return opts

# نتيجة القرار — كل خيار بيسيب أثر
func resolve(choice: String, witness: bool) -> Dictionary:
	var missing := missing_docs()
	match choice:
		"show":
			if missing.is_empty():
				return {"text": "الأوراق سليمة. عدّى.", "fine": 0, "heat": 0.0, "arrest": false, "jail": 0, "pocket": 0}
			var fine := 0
			for m in missing:
				fine += int(DOC_FINE[m])
			heat += 0.4
			return {"text": "ناقص أوراق. غرامة %d جنيه." % fine, "fine": fine, "heat": 0.4, "arrest": false, "jail": 0, "pocket": 0}
		"call_home":
			if missing.is_empty():
				return {"text": "الأوراق كلها معاك. العسكري مش مستني حد.", "fine": 0, "heat": 0.0, "arrest": false, "jail": 0, "pocket": 0, "wait": 0}
			var fee := CALL_FEE * missing.size()
			if cash_on_hand < fee:
				var df := 0
				for m3 in missing:
					df += int(DOC_FINE[m3])
				heat += 0.9
				level = level_for(heat)
				return {"text": "مصاريف التوصيل مش معاك. العسكري كتب محضر.", "fine": df + REPORT_FEE, "heat": 0.9, "arrest": false, "jail": 0, "pocket": 0, "wait": 0}
			return {"text": "اتصلت بالبيت. حد جه بالأوراق بعد ٤٠ دقيقة.", "fine": fee, "heat": 0.0, "arrest": false, "jail": 0, "pocket": 0, "wait": 40}
		"no_docs":
			var f2 := 0
			for m2 in missing:
				f2 += int(DOC_FINE[m2])
			heat += 0.9
			level = level_for(heat)
			return {"text": "قلت مش معايا أوراق. العسكري كتب محضر وخلّص.", "fine": f2 + REPORT_FEE, "heat": 0.9, "arrest": false, "jail": 0, "pocket": 0, "wait": 0}
		"run":
			heat += 2.4
			chase = true
			level = level_for(heat)
			return {"text": "جريت. بقيت مطلوب.", "fine": 0, "heat": 2.4, "arrest": false, "jail": 0, "pocket": 0}
		_:
			return {"text": "", "fine": 0, "heat": 0.0, "arrest": false, "jail": 0, "pocket": 0}

# الاعتقال: بتفقد فلوس وساعات من يومك — مش بتموت وتبدأ من الأول
func arrest() -> Dictionary:
	var pocket := int(float(cash_on_hand) * POCKET_TAKE)
	var hours := 4 + level * 2
	jailed_hours += hours
	clear()
	return {"pocket_taken": pocket, "hours": hours, "text": "اتقبض عليك. %d ساعة في القسم و%d جنيه من جيبك." % [hours, pocket]}

func clear() -> void:
	heat = 0.0
	calm_time = 0.0
	level = 0
	chase = false
	stopped = false
	crimes.clear()
