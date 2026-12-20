extends RefCounted
# المحضر والمحكمة والسابقة.
# الدورة كاملة: جريمة → شهود → محضر في القسم → ميعاد جلسة → حكم (غرامة أو حبس) → سابقة بتفضل معاك.
# كله حساب هنا: مفيش مشاهد ولا واجهة، عشان يتختبر لوحده من غير ما اللعبة تشتغل.

const CRIMES := {
	"steal_shop": {"name": "سرقة محل", "base": 1200, "weight": 2},
	"mugging": {"name": "قطعة طريق", "base": 1500, "weight": 3},
	"steal_car": {"name": "سرقة عربية", "base": 2500, "weight": 4},
	"resist": {"name": "مقاومة تفتيش", "base": 700, "weight": 2},
}

const COURT_DELAY := 1        # الجلسة بعد كام يوم من المحضر
const RECORD_FINE := 400      # كل سابقة بتزوّد الغرامة
const JAIL_AT := 5            # الوزن + السوابق = ٥ أو أكتر → حبس
const MAX_WITNESS := 3

var record := 0               # عدد السوابق — بيفضل معاك، مفيش حاجة بتمسحه
var cases: Array = []         # [{id, crime, name, day, court_day, witnesses, status}]
var _seq := 0

# ================= الشهود =================
# كام واحد شاف الجريمة. القاعدة هنا عشان تتختبر لوحدها.
func count_witnesses(camera: bool, cashier: bool, passers: int, police_watching: bool) -> int:
	var n := 0
	if camera:
		n += 1
	if cashier:
		n += 1
	if police_watching:
		n += 1
	n += clampi(passers, 0, 2)
	return clampi(n, 0, MAX_WITNESS)

# ================= المحضر =================
# بيفتح محضر. لو محدش شاف، بيرجع {} — مفيش قضية.
func open(crime_id: String, witnesses: int, day: int) -> Dictionary:
	if not CRIMES.has(crime_id):
		return {}
	var w := clampi(witnesses, 0, MAX_WITNESS)
	if w <= 0:
		return {}
	_seq += 1
	var c := {
		"id": _seq,
		"crime": crime_id,
		"name": String(CRIMES[crime_id]["name"]),
		"day": day,
		"court_day": day + COURT_DELAY,
		"witnesses": w,
		"status": "open",
	}
	cases.append(c)
	return c

func _find(case_id: int) -> Dictionary:
	for c in cases:
		if int(c["id"]) == case_id and String(c["status"]) == "open":
			return c
	return {}

func pending() -> int:
	var n := 0
	for c in cases:
		if String(c["status"]) == "open":
			n += 1
	return n

# أقرب جلسة لسه مجاتش — بيرجع -1 لو مفيش
func next_court_day() -> int:
	var best := -1
	for c in cases:
		if String(c["status"]) != "open":
			continue
		var d := int(c["court_day"])
		if best < 0 or d < best:
			best = d
	return best

# القضية اللي معادها جه أو عدّى
func due(day: int) -> Dictionary:
	for c in cases:
		if String(c["status"]) == "open" and day >= int(c["court_day"]):
			return c
	return {}

# ================= الحكم =================
# plea: "guilty" إقرار بالذنب، "defend" دفاع. أي حاجة تانية = مفيش حكم.
func verdict(case_id: int, plea: String, money: int) -> Dictionary:
	var c := _find(case_id)
	if c.is_empty():
		return {}
	var d: Dictionary = CRIMES[String(c["crime"])]
	var w := int(d["weight"])
	var sev := w + record
	var base := int(d["base"]) + RECORD_FINE * record
	var witnesses := int(c["witnesses"])
	var out := {
		"id": case_id,
		"name": String(d["name"]),
		"plea": plea,
		"severity": sev,
		"fine": 0,
		"days": 0,
		"acquit": false,
		"record_after": record,
		"text": "",
	}
	match plea:
		"guilty":
			out["fine"] = int(round(float(base) * 0.75))
			out["text"] = "أقررت بالذنب، فالمحكمة خفّفت الغرامة."
		"defend":
			if witnesses <= 1:
				out["acquit"] = true
				out["text"] = "شاهد واحد مش كفاية. المحكمة قالت براءة."
			else:
				out["fine"] = int(round(float(base) * 1.25))
				out["text"] = "دافعت، بس الشهود كانوا كتير. الغرامة اتزوّدت."
		_:
			return {}
	if bool(out["acquit"]):
		out["fine"] = 0
		out["record_after"] = record
		return out
	if sev >= JAIL_AT:
		out["days"] = clampi(sev - JAIL_AT + 2 + (w - 2), 2, 21)
		out["text"] += " والحكم بقى حبس."
	out["fine"] = mini(int(out["fine"]), maxi(money, 0))
	out["record_after"] = record + 1
	return out

# تتنفّذ: القضية بتتقفل، والسابقة بتزيد لو اتحكم عليك
func apply(v: Dictionary) -> void:
	var cid := int(v.get("id", -1))
	for i in cases.size():
		if int(cases[i]["id"]) == cid:
			cases.remove_at(i)
			break
	if not bool(v.get("acquit", false)):
		record = int(v.get("record_after", record + 1))

# هربت من الجلسة: القضية بتفضل مفتوحة
# أرقام عربية-هندية زي باقي اللعبة
func ar(n: int) -> String:
	var out := ""
	for ch in str(n):
		match ch:
			"0": out += "٠"
			"1": out += "١"
			"2": out += "٢"
			"3": out += "٣"
			"4": out += "٤"
			"5": out += "٥"
			"6": out += "٦"
			"7": out += "٧"
			"8": out += "٨"
			"9": out += "٩"
			_: out += ch
	return out

func record_text() -> String:
	match record:
		0:
			return "سجلّك سليم، مفيش سوابق."
		1:
			return "عليك سابقة واحدة."
		2:
			return "عليك سابقتين."
		_:
			return "عليك " + ar(record) + " سوابق."

func case_text(c: Dictionary) -> String:
	if c.is_empty():
		return ""
	return "محضر " + String(c["name"]) + " — " + ar(int(c["witnesses"])) + " شهود · جلسة يوم " + ar(int(c["court_day"]))
