extends RefCounted
# دروس المرحلة ١ — الدرس الأول: المتغيرات (٥ مراحل في الدليل، وأول مرحلة منها هنا)

const COURSE := ["مقدمة بإذن", "المتغيرات", "العمليات الحسابية", "الشروط", "الدوال", "المصفوفات"]

const LESSON1 := {
	"id": "vars",
	"title": "الدرس الأول: المتغيرات",
	"mission": "تعلّم لغة Python وأكمل التمرين المطلوب",
	"explain_title": "ما هي المتغيرات؟",
	"explain_body": "المتغير وعاء لتخزين البيانات، زي الأعداد أو النصوص. بتديه اسم، وبتحط فيه قيمة، وبعدين تستخدمه في أي مكان في الكود.",
	"example": "name = \"Omar\"\nage = 25\nprint(f\"مرحبا {name}\")\nprint(f\"عمرك هو {age} سنة\")",
	"starter": "name = \"Omar\"\nage = 25\n# كمّل بنفسك: اطبع سطرين — التحية وسطر العمر\n",
	"expected": ["مرحبا Omar", "عمرك هو 25 سنة"],
	"hint": "حرف إف قبل علامة التنصيص، واسم المتغير بين قوسين مجعّدين",
	"reward": 150,
	"xp": 40,
}

static func lesson1() -> Dictionary:
	return LESSON1.duplicate(true)

static func course() -> Array:
	return COURSE.duplicate()
