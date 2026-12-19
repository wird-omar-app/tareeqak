extends SceneTree
# كوادر: شاشة البداية بزرار «سجل الأعطال» + البانل مفتوح + بانر الكراش
const CrashLog = preload("res://systems/crash_log.gd")
var m
var t := 0.0
var st := 0

func _initialize() -> void:
	CrashLog.path_override = "user://shot_logs"
	CrashLog.clear()
	CrashLog.note("boot", "تهيئة")   # بيعمل المجلد
	# نحاكي إن الجلسة اللي فاتت قفلت فجأة
	var f := FileAccess.open(CrashLog.flag_path(), FileAccess.WRITE)
	if f != null:
		f.store_string("x")
		f.close()
	CrashLog.note("boot", CrashLog.device_line())
	CrashLog.note("app", "go_to home")
	CrashLog.note("app", "build world streets=14")
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/crash_%s.png" % n)
	print("shot crash_", n)

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 2.2:
		_shot("start")
		m._open_crash_panel()
		st = 1
	elif st == 1 and t > 3.4:
		_shot("panel")
		quit(0)
		return true
	return false
