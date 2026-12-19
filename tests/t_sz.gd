extends SceneTree
var n := 0
var r: RichTextLabel
func _initialize() -> void:
	var card := Panel.new()
	card.size = Vector2(300, 372)
	root.add_child(card)
	var f: Font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	r = RichTextLabel.new()
	r.bbcode_enabled = false
	r.text = "المدير: عايزين قايمة أرقام من ١ لـ٥، كل رقم في سطر لوحده. الكود اللي تحت بيطبع ٤ أرقام بس. صلّحه."
	r.fit_content = true
	r.scroll_active = false
	r.add_theme_font_override("normal_font", f)
	r.add_theme_font_size_override("normal_font_size", 14)
	r.add_theme_constant_override("line_separation", 8)
	r.text_direction = Control.TEXT_DIRECTION_RTL
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.position = Vector2(16, 108)
	r.size = Vector2(268, 10)
	card.add_child(r)

func _process(_d: float) -> bool:
	n += 1
	if n == 3:
		print("R3 size=", r.size, " lines=", r.get_line_count())
		quit()
	return false
