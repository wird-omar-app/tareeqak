extends RefCounted
# أماكن المدينة وأفعالها — مستوردة من مشروع أومر المرجعي (scripts/data.gd)
# ومظبوطة على اقتصادنا (جنيه مصري، اليوم ٢٤ ساعة لعب، الطاقة والطعام من ١٠٠).
# الشكل: id -> {name, kind, desc, actions:[{label, cost, food, energy, money, xp, hours, special}]}

const PLACES := {
	"foul": {
		"name": "عربية الفول",
		"kind": "food",
		"desc": "فول وطعمية وفلافل طازجة على الطريقة المصرية.",
		"actions": [
			{"label": "وجبة فول وطعمية", "cost": 15, "food": 22, "hours": 0.5},
			{"label": "ساندوتش فلافل", "cost": 10, "food": 14, "hours": 0.3},
			{"label": "طبق فول بالزيت الحار", "cost": 30, "food": 35, "energy": 3, "hours": 0.5},
		],
	},
	"supermarket": {
		"name": "سوبر ماركت وبقالة",
		"kind": "food",
		"desc": "كل احتياجاتك في مكان واحد.",
		"actions": [
			{"label": "تسوق مأكولات جاهزة", "cost": 120, "food": 45, "hours": 1},
			{"label": "مياه وعصير", "cost": 15, "food": 5, "energy": 6, "hours": 0.2},
			{"label": "وجبة خفيفة", "cost": 40, "food": 18, "hours": 0.3},
		],
	},
	"commercial": {
		"name": "المنطقة التجارية",
		"kind": "food",
		"desc": "شوارع شعبية ومحلات متنوعة.",
		"actions": [
			{"label": "طبق كشري", "cost": 25, "food": 30, "hours": 0.5},
			{"label": "عصير قصب", "cost": 15, "food": 4, "energy": 8, "hours": 0.3},
			{"label": "تجول في السوق", "cost": 0, "xp": 5, "hours": 1, "energy": -3},
		],
	},
	"mosque": {
		"name": "المسجد",
		"kind": "worship",
		"desc": "مكان للهدوء والسكينة.",
		"actions": [
			{"label": "صلاة وهدوء", "cost": 0, "energy": 6, "xp": 5, "hours": 0.5},
			{"label": "صدقة (٥٠ جنيه)", "cost": 50, "xp": 20, "hours": 0.1},
		],
	},
	"church": {
		"name": "الكنيسة",
		"kind": "worship",
		"desc": "مكان للهدوء والتأمل.",
		"actions": [
			{"label": "وقت هدوء وصلاة", "cost": 0, "energy": 6, "xp": 5, "hours": 0.5},
			{"label": "تبرع (٥٠ جنيه)", "cost": 50, "xp": 20, "hours": 0.1},
		],
	},
	"park": {
		"name": "الحديقة العامة",
		"kind": "relax",
		"desc": "هواء نقي وأشجار نخيل.",
		"actions": [
			{"label": "استرخاء على المقعد", "cost": 0, "energy": 15, "hours": 1},
			{"label": "قراءة كتاب برمجة", "cost": 0, "xp": 12, "energy": -3, "hours": 1},
			{"label": "جري خفيف", "cost": 0, "energy": -8, "food": -5, "xp": 8, "hours": 1},
		],
	},
	"bus": {
		"name": "محطة الأتوبيس",
		"kind": "transport",
		"desc": "الأتوبيسات والميني باص تربط أنحاء المدينة.",
		"actions": [
			{"label": "اشتراك شهري للأتوبيس (٣٠٠ جنيه)", "cost": 300, "special": "bus_pass", "hours": 0.2},
		],
	},
	"gas": {
		"name": "محطة الوقود",
		"kind": "transport",
		"desc": "تعبئة وقود للسيارة والموتوسيكل.",
		"actions": [
			{"label": "تعبئة بنزين كاملة", "special": "refuel", "hours": 0.2},
			{"label": "مياه باردة", "cost": 10, "energy": 4, "hours": 0.1},
		],
	},
	"hospital": {
		"name": "المستشفى",
		"kind": "civic",
		"desc": "رعاية صحية بأسعار معقولة.",
		"actions": [
			{"label": "كشف وعلاج (٣٠٠ جنيه)", "cost": 300, "energy": 40, "hours": 3},
			{"label": "فيتامينات ومقوّيات (١٠٠ جنيه)", "cost": 100, "energy": 12, "food": 8, "hours": 0.5},
		],
	},
	"police": {
		"name": "قسم الشرطة",
		"kind": "civic",
		"desc": "قسم الشرطة — خدمة المواطنين.",
		"actions": [
			{"label": "تحرير محضر", "special": "report_theft", "hours": 2},
		],
	},
	"court": {
		"name": "المحكمة",
		"kind": "civic",
		"desc": "المحكمة الاقتصادية بالقاهرة.",
		"actions": [
			{"label": "حضور جلسة المحكمة", "special": "attend_court", "hours": 3},
		],
	},
	"registry": {
		"name": "السجل المدني",
		"kind": "civic",
		"desc": "خدمات الأحوال المدنية.",
		"actions": [
			{"label": "استخراج بطاقة رقم قومي (١٠٠ جنيه)", "cost": 100, "special": "give_id", "hours": 2},
			{"label": "شهادة ميلاد (٣٠ جنيه)", "cost": 30, "xp": 5, "hours": 1},
		],
	},
	"university": {
		"name": "الجامعة",
		"kind": "civic",
		"desc": "جامعة فيها كورسات وورش عمل برمجية.",
		"actions": [
			{"label": "كورس برمجة مكثف (٥٠٠ جنيه)", "cost": 500, "energy": -20, "xp": 80, "hours": 3, "special": "course"},
			{"label": "المذاكرة في المكتبة", "cost": 0, "energy": -8, "xp": 20, "hours": 2},
		],
	},
	"cafe": {
		"name": "قهوة الأسطى رجب",
		"kind": "cafe",
		"desc": "قهوة ووايفاي سريع، ومكان محبوب للمبرمجين.",
		"actions": [
			{"label": "فنجان قهوة (٢٥ جنيه)", "cost": 25, "energy": 10, "hours": 0.3},
			{"label": "برمجة في المقهى (٤٠ جنيه)", "cost": 40, "energy": -10, "food": -3, "xp": 25, "hours": 2, "special": "freelance"},
		],
	},
}

# أدوات المتجر وتأثيرها على الاقتصاد (زي ملف المرجع بالحرف)
const ITEMS := {
	"laptop": {"name": "لابتوب أقوى", "price": 4000, "desc": "+١٥٪ خبرة من كل نشاط", "xp_mult": 0.15},
	"monitor": {"name": "شاشة إضافية", "price": 1200, "desc": "+١٠٪ مكافأة مهام البرمجة", "reward_mult": 0.10},
	"chair": {"name": "كرسي مريح", "price": 1000, "desc": "−٢٠٪ استهلاك الطاقة", "energy_save": 0.20},
	"headset": {"name": "سماعات احترافية", "price": 1500, "desc": "−١٥٪ استهلاك الطاقة", "energy_save": 0.15},
	"lock": {"name": "قفل أمان للباب", "price": 600, "desc": "يمنع سرقة المنزل", "lock": 1.0},
	"toolkit": {"name": "عدة صيانة", "price": 800, "desc": "خصم ٥٠٪ على الصيانة", "repair_save": 0.5},
}

static func get_place(id: String) -> Dictionary:
	if PLACES.has(id):
		return (PLACES[id] as Dictionary).duplicate(true)
	return {}

static func ids() -> Array:
	return PLACES.keys()

static func item(id: String) -> Dictionary:
	if ITEMS.has(id):
		return (ITEMS[id] as Dictionary).duplicate(true)
	return {}
