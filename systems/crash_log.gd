extends RefCounted
# سجل الأعطال — بيكتب كل خطوة على الديسك أول بأول، فلو اللعبة قفلت فجأة
# آخر السطور بتفضل موجودة واللاعب يقدر ينسخها ويبعتها.

const MAX_BYTES := 200 * 1024
const HEAD_LINES := 40

# بيتغيّر في الاختبار عشان ما يلمسش سجل اللاعب الحقيقي
static var path_override: String = ""

static func _base() -> String:
	if path_override != "":
		return path_override
	return "user://logs"

static func log_path() -> String:
	return _base().path_join("game.log")

static func flag_path() -> String:
	return _base().path_join("session.flag")

static func _ensure_dir() -> void:
	var base := _base()
	if not DirAccess.dir_exists_absolute(base):
		DirAccess.make_dir_recursive_absolute(base)

# بيتنادى مرة واحدة في أول اللعبة. بيرجّع true لو الجلسة اللي فاتت قفلت فجأة.
static func start_session() -> bool:
	_ensure_dir()
	var crashed := FileAccess.file_exists(flag_path())
	var f := FileAccess.open(flag_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(Time.get_datetime_string_from_system(false, true))
		f.flush()
		f.close()
	note("app", "=== جلسة جديدة%s ===" % (" (الجلسة اللي فاتت قفلت فجأة)" if crashed else ""))
	return crashed

# نهاية نظيفة — بنشيل العلم
static func end_session() -> void:
	note("app", "=== قفل نظيف ===")
	var p := flag_path()
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

static func note(tag: String, msg: String) -> void:
	_ensure_dir()
	var p := log_path()
	_rotate_if_big(p)
	var line := "%s | %-6s | %s" % [Time.get_datetime_string_from_system(false, true), tag, msg]
	var f := FileAccess.open(p, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(line)
	f.flush()
	f.close()

static func _rotate_if_big(p: String) -> void:
	if not FileAccess.file_exists(p):
		return
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return
	var sz := f.get_length()
	f.close()
	if sz < MAX_BYTES:
		return
	var old := p + ".1"
	if FileAccess.file_exists(old):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(old))
	DirAccess.rename_absolute(ProjectSettings.globalize_path(p), ProjectSettings.globalize_path(old))

# آخر سطور السجل كنص واحد — ده اللي اللاعب بينسخه
static func tail(lines := HEAD_LINES) -> String:
	var p := log_path()
	if not FileAccess.file_exists(p):
		return "مفيش سجل لسه — اللعبة ما سجلتش حاجة."
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return "مش قادر أقرا السجل."
	var all: Array = []
	while not f.eof_reached():
		var l := f.get_line()
		if l != "":
			all.append(l)
	f.close()
	var start := maxi(0, all.size() - lines)
	var out: Array = []
	for i in range(start, all.size()):
		out.append(String(all[i]))
	return "\n".join(out)

static func head(lines := 12) -> String:
	var p := log_path()
	if not FileAccess.file_exists(p):
		return ""
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return ""
	var all: Array = []
	while not f.eof_reached() and all.size() < lines:
		var l := f.get_line()
		if l != "":
			all.append(l)
	f.close()
	return "\n".join(all)

static func info() -> Dictionary:
	return {
		"size": _size(),
		"path": ProjectSettings.globalize_path(log_path()),
		"crashed": FileAccess.file_exists(flag_path()),
	}

static func _size() -> int:
	if not FileAccess.file_exists(log_path()):
		return 0
	var f := FileAccess.open(log_path(), FileAccess.READ)
	if f == null:
		return 0
	var n := f.get_length()
	f.close()
	return n

static func clear() -> void:
	for p in [log_path(), log_path() + ".1"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

# معلومات الجهاز — أول حاجة محتاجينها لو اللعبة كراشت على موبايل حد
static func device_line() -> String:
	return "ver=%s os=%s %s model=%s screen=%s renderer=%s" % [
		ProjectSettings.get_setting("application/config/version", "?"),
		OS.get_name(), OS.get_version(), OS.get_model_name(),
		DisplayServer.screen_get_size(),
		RenderingServer.get_video_adapter_name(),
	]
