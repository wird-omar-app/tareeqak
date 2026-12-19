extends RefCounted
# حفظ محلي: اللاعب يقفل اللعبة ويرجع يكمّل من نفس المكان.

const PATH := "user://save.json"

# الاختبارات بتحوّل المسار لملف مؤقت عشان متلمسش حفظ اللاعب الحقيقي
static var path_override := ""

static func path() -> String:
	return path_override if path_override != "" else PATH

static func wipe() -> void:
	var p := path()
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

static func load_state() -> Dictionary:
	if not FileAccess.file_exists(path()):
		return {}
	var f := FileAccess.open(path(), FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed
	return {}

static func save_state(state: Dictionary) -> void:
	var f := FileAccess.open(path(), FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(state))
	f.close()
