extends Control
# شاشة مكان عام — أزرار الأفعال من data/places.gd، وكل فعل بيوري تكلفته وتأثيره قبل ما تدوسه.

signal act(index: int)
signal closed

const C_TXT := Color("#e8f1ff")
const C_DIM := Color("#93a9c7")
const C_GOLD := Color("#ffc940")
const C_GREEN := Color("#2fd36a")
const C_RED := Color("#ff7b7b")
const C_CARD := Color("#12304f")
const C_EDGE := Color("#3f9be0")

var font_r: Font
var font_b: Font
var font_m: Font
var place: Dictionary = {}
var money := 0
var energy := 100.0
var food := 100.0
var vw := 1280.0
var vh := 720.0
var portrait := false
var act_btns: Array = []
var status_lbl: Label
var card_pos := Vector2.ZERO
var card_size := Vector2.ZERO

func build(p_place: Dictionary, fr: Font, fb: Font, fm: Font, p_money: int, p_energy: float, p_food: float) -> void:
	place = p_place
	font_r = fr
	font_b = fb
	font_m = fm
	money = p_money
	energy = p_energy
	food = p_food
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	_compute()
	_build()

func _compute() -> void:
	var vs := get_viewport_rect().size
	vw = maxf(vs.x, 320.0)
	vh = maxf(vs.y, 480.0)
	portrait = vh > vw * 1.15
	var actions: Array = place.get("actions", [])
	var need := 176.0 + actions.size() * 108.0 + 86.0
	if portrait:
		card_size = Vector2(vw - 28.0, minf(need, vh - 80.0))
	else:
		card_size = Vector2(minf(760.0, vw - 80.0), minf(need, vh - 70.0))
	card_pos = Vector2((vw - card_size.x) * 0.5, (vh - card_size.y) * 0.5)

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.09, 0.60)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var card := Panel.new()
	var sb := _style(C_CARD, 20, C_EDGE, 2)
	sb.shadow_color = Color(0.25, 0.6, 0.9, 0.30)
	sb.shadow_size = 18
	card.add_theme_stylebox_override("panel", sb)
	card.position = card_pos
	card.size = card_size
	add_child(card)

	var head := Panel.new()
	head.add_theme_stylebox_override("panel", _style(Color("#173a5c"), 18, Color(0, 0, 0, 0), 0))
	head.position = Vector2(2, 2)
	head.size = Vector2(card_size.x - 4, 84)
	card.add_child(head)
	_lbl(head, String(place.get("name", "")), font_b, 28, C_GOLD, Vector2(20, 10), Vector2(card_size.x - 40, 36))
	_lbl(head, String(place.get("desc", "")), font_r, 14, C_DIM, Vector2(20, 48), Vector2(card_size.x - 40, 26))

	var y := 98.0
	var actions: Array = place.get("actions", [])
	for i in actions.size():
		var a: Dictionary = actions[i]
		var b := _btn(card, String(a.get("label", "")), Vector2(18, y), Vector2(card_size.x - 36, 64), Color("#1b3d61"), C_EDGE, 19)
		var idx := i
		b.pressed.connect(func(): act.emit(idx))
		act_btns.append(b)
		var info := _effect_text(a)
		_lbl(card, info, font_r, 13, _effect_color(a), Vector2(26, y + 66), Vector2(card_size.x - 52, 20), true, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 108.0

	status_lbl = _lbl(card, "", font_b, 14, C_DIM, Vector2(18, y + 2), Vector2(card_size.x - 36, 22))

	var close_btn := _btn(card, "إغلاق", Vector2(18, card_size.y - 64), Vector2(180, 48), Color("#1b3350"), C_EDGE, 18, false, false)
	close_btn.pressed.connect(func(): closed.emit())

func _effect_text(a: Dictionary) -> String:
	var parts: Array = []
	var cost := int(a.get("cost", 0))
	if cost > 0:
		parts.append("سعر " + _ar(str(cost)) + " ج")
	if a.has("food"):
		parts.append("طعام " + _signed(float(a["food"])))
	if a.has("energy"):
		parts.append("طاقة " + _signed(float(a["energy"])))
	if a.has("xp"):
		parts.append("خبرة +" + _ar(str(int(a["xp"]))))
	if a.has("hours"):
		parts.append(_ar(str(snappedf(float(a["hours"]), 0.1))) + " ساعة")
	if a.has("special"):
		parts.append(String(a["special"]))
	return " · ".join(parts)

func _signed(v: float) -> String:
	return ("+" if v >= 0.0 else "−") + _ar(str(int(absf(v))))

func _ar(s: String) -> String:
	var out := ""
	for i in s.length():
		var ch := s[i]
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

func _effect_color(a: Dictionary) -> Color:
	var cost := int(a.get("cost", 0))
	if cost > money:
		return C_RED
	if float(a.get("energy", 0.0)) < 0.0 and energy < -float(a.get("energy", 0.0)):
		return C_RED
	return C_GREEN

func set_status(txt: String, ok := true) -> void:
	if status_lbl != null:
		status_lbl.text = txt
		status_lbl.add_theme_color_override("font_color", C_GREEN if ok else C_RED)

func refresh_stats(p_money: int, p_energy: float, p_food: float) -> void:
	money = p_money
	energy = p_energy
	food = p_food
	var actions: Array = place.get("actions", [])
	for i in act_btns.size():
		var a: Dictionary = actions[i]
		var b: Button = act_btns[i]
		b.add_theme_stylebox_override("normal", _style(Color("#1b3d61"), 12, _effect_color(a), 1))

func _style(bg: Color, radius := 14, border := Color(1, 1, 1, 0.10), bw := 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bw
	return sb

func _lbl(parent: Node, txt: String, f: Font, size: int, col: Color, pos: Vector2, sz: Vector2, rtl := true, align := HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	var l := Label.new()
	l.text = txt
	if f != null:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text_direction = TextDirection.TEXT_DIRECTION_RTL if rtl else TextDirection.TEXT_DIRECTION_LTR
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _btn(parent: Node, txt: String, pos: Vector2, sz: Vector2, bg: Color, edge: Color, fsize := 18, dark_text := false, with_arrow := true) -> Button:
	var b := Button.new()
	b.text = txt
	if font_b != null:
		b.add_theme_font_override("font", font_b)
	b.add_theme_font_size_override("font_size", fsize)
	var txt_col := Color("#10202c") if dark_text else C_TXT
	b.add_theme_color_override("font_color", txt_col)
	b.add_theme_color_override("font_hover_color", txt_col)
	b.add_theme_color_override("font_pressed_color", txt_col)
	# زرار حقيقي: لون أغمق من الكارت، حدود ٢px، وظل خفيف، وسهم على الشمال
	var nrm := _style(bg, 12, edge, 2)
	nrm.shadow_color = Color(0, 0, 0, 0.35)
	nrm.shadow_size = 4
	nrm.shadow_offset = Vector2(0, 2)
	b.add_theme_stylebox_override("normal", nrm)
	var hov := _style(bg.lightened(0.14), 12, C_GOLD, 2)
	hov.shadow_color = Color(0, 0, 0, 0.40)
	hov.shadow_size = 6
	hov.shadow_offset = Vector2(0, 2)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", _style(bg.darkened(0.18), 12, C_GOLD, 2))
	b.add_theme_stylebox_override("focus", _style(bg, 12, C_GOLD, 2))
	b.position = pos
	b.size = sz
	if with_arrow:
		var arrow := Label.new()
		arrow.text = "◀"
		if font_b != null:
			arrow.add_theme_font_override("font", font_b)
		arrow.add_theme_font_size_override("font_size", 15)
		arrow.add_theme_color_override("font_color", C_GOLD)
		arrow.position = Vector2(12, (sz.y - 22) * 0.5)
		arrow.size = Vector2(22, 22)
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(arrow)
	parent.add_child(b)
	return b
