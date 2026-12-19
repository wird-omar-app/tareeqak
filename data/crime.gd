extends RefCounted
# قطاع الطرق: واحد بيسدّ عليك الطريق ويطلب فلوس.
# كله حساب هنا — مفيش مشاهد ولا مجسمات في الملف ده، عشان يتختبر لوحده.

const PAY_RATIO := 0.18
const MIN_DEMAND := 60
const MAX_DEMAND := 900

var active := false
var demand := 0
var resolved := false

func start(cash: int) -> void:
	active = true
	resolved = false
	demand = clampi(int(round(float(cash) * PAY_RATIO)), MIN_DEMAND, MAX_DEMAND)

func options() -> Array:
	return [
		{"id": "pay", "label": "اديله الفلوس"},
		{"id": "fight", "label": "اضربه"},
		{"id": "run", "label": "اجري"},
	]

func resolve(id: String, cash: int, rng: RandomNumberGenerator) -> Dictionary:
	resolved = true
	active = false
	match id:
		"pay":
			return {
				"money": -mini(demand, cash), "heat": 0.0, "health": 0.0,
				"text": "خد الفلوس وخلع.", "lost": false,
			}
		"fight":
			if rng.randf() < 0.55:
				return {
					"money": 0, "heat": 2.8, "health": -8.0,
					"text": "ضربته وخلع... بس عربية شافتك.", "lost": false,
				}
			return {
				"money": -mini(demand, cash), "heat": 0.0, "health": -22.0,
				"text": "ضربك وخد الفلوس.", "lost": true,
			}
		"run":
			if rng.randf() < 0.6:
				return {
					"money": 0, "heat": 0.6, "health": -5.0,
					"text": "جريت ونجيت، بس اتخضيت.", "lost": false,
				}
			return {
				"money": -mini(demand, cash), "heat": 0.0, "health": -16.0,
				"text": "لحقك وخد الفلوس.", "lost": true,
			}
	return {"money": 0, "heat": 0.0, "health": 0.0, "text": "", "lost": false}

# ================= سرقة المحل =================
const SHOP_MIN := 250
const SHOP_MAX := 700

var shop_taken := false      # الدرج اتفتح النهاردة؟

func rob_shop(rng: RandomNumberGenerator, night: bool) -> Dictionary:
	if shop_taken:
		return {"money": 0, "heat": 0.0, "empty": true, "text": "الدرج فاضي. اللي خدته النهاردة كفاية."}
	shop_taken = true
	var amount := rng.randi_range(SHOP_MIN, SHOP_MAX)
	if night:
		return {"money": amount, "heat": 2.2, "empty": false,
			"text": "فتحت الدرج وخدت %d جنيه. مفيش حد شافك." % amount}
	return {"money": amount, "heat": 3.4, "empty": false,
		"text": "البقالجي شافك! خدت %d جنيه وجريت." % amount}
