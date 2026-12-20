extends SceneTree
# جرد كل النصوص العربية في العالم: النص + الخط + الحجم + هل فيه حرف ناقص في الخط
var m
var t := 0.0
var st := 0
var seen := {}

func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)

func _report(tag: String) -> void:
	for n in m.find_children("*", "Label3D", true, false):
		var l := n as Label3D
		if l.text.strip_edges() == "":
			continue
		var key: String = l.text
		var f: Font = l.font
		var missing := ""
		if f != null:
			for i in l.text.length():
				var c: int = l.text.unicode_at(i)
				if c == 32:
					continue
				if not f.has_char(c):
					missing += char(c)
		var info := "%s | %s | size=%.0f px=%.4f ds=%s pos=%s missing=[%s]" % [tag, l.text, l.font_size, l.pixel_size, str(l.double_sided), str(l.global_position.round()), missing]
		if not seen.has(key):
			seen[key] = true
			print("SIGN ", info)
		else:
			print("SIGNdup ", info)

func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.5:
		m.autopilot = false
		m._dismiss_start(true)
		st = 1
	elif st == 1 and t > 2.0:
		m._go_to("street")
		st = 2
	elif st == 2 and t > 3.2:
		_report("street")
		m._go_to("shop")
		st = 3
	elif st == 3 and t > 4.2:
		_report("shop")
		m._go_to("home")
		st = 4
	elif st == 4 and t > 5.2:
		_report("home")
		quit(0)
		return true
	return false
