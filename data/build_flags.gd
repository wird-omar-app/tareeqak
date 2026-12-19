extends RefCounted
# أعلام البناء — النسخة التجريبية بتتبني بنفس الكود مع feature tag اسمه trial

static func trial() -> bool:
	return OS.has_feature("trial")

static func flavor() -> String:
	return "trial" if trial() else "full"
