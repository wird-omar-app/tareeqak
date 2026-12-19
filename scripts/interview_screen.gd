extends Control
# شاشة المقابلة — مرجع أومر ١٠:٣٩م: بانر TechNova فوق، لوحة يمين «مقابلة العمل»
# (الشركة · المسمى · الراتب المقترح)، السؤال + ٣ أزرار إجابة كبيرة، وتايمر دايرة فوق يمين.

signal started
signal picked(index: int)

const C_TXT := Color("#e8f1ff")
const C_DIM := Color("#93a9c7")
const C_GOLD := Color("#ffc940")
const C_GREEN := Color("#2fd36a")
const C_RED := Color("#ff6b6b")
const C_CARD := Color("#12304f")
const C_EDGE := Color("#3f9be0")

const LOCKUP := "res://assets/brand/technova_lockup.png"
const SIDE_H := 276.0

class Ring extends Control:
	var pct := 1.0
	var col := Color("#2fd36a")
	func _draw() -> void:
		var c := size * 0.5
		var r: float = minf(size.x, size.y) * 0.5 - 6.0
		draw_arc(c, r, 0.0, TAU, 64, Color(1, 1, 1, 0.12), 9.0, true)
		var end: float = -PI * 0.5 + TAU * clampf(pct, 0.0, 1.0)
		draw_arc(c, r, -PI * 0.5, end, 64, col, 9.0, true)

var font_r: Font
var font_b: Font
var font_m: Font
var info: Dictionary = {}

var vw := 1280.0
var vh := 720.0
var portrait := false

var ring: Ring
var timer_lbl: Label
var q_lbl: Label
var prog_lbl: Label
var opt_btns: Array = []
var feedback_lbl: Label
var intro_layer: Control
var main_card: Panel
var side_card: Panel

func build(fr: Font, fb: Font, fm: Font, p_info: Dictionary) -> void:
	font_r = fr
	font_b = fb
	font_m = fm
	info = p_info
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	_compute()
	_build_bg()
	_build_top()
	_build_side()
	_build_main()
	_build_intro()

func _compute() -> void:
	var vs := get_viewport_rect().size
	vw = maxf(vs.x, 320.0)
	vh = maxf(vs.y, 480.0)
	portrait = vh > vw * 1.15

func _build_bg() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#0d1c2b")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# تدرّج خفيف فوق
	var top := Panel.new()
	var sb := _style(Color(0.09, 0.20, 0.33, 0.95), 0, Color(0, 0, 0, 0), 0)
	top.add_theme_stylebox_override("panel", sb)
	top.position = Vector2(0, 0)
	top.size = Vector2(vw, 150)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)

func _build_top() -> void:
	var lock := TextureRect.new()
	var tex: Texture2D = load(LOCKUP)
	if tex != null:
		lock.texture = tex
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lock.position = Vector2(22, 16)
	lock.size = Vector2(230, 54)
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lock)

	_lbl(self, "مقابلة عمل", font_b, 30, C_GOLD, Vector2(vw * 0.5 - 160, 14), Vector2(320, 40), true, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl(self, String(info.get("banner", "Join Our Team")), font_r, 14, C_DIM, Vector2(vw * 0.5 - 160, 50), Vector2(320, 22), true, HORIZONTAL_ALIGNMENT_CENTER)

	# تايمر دايرة فوق يمين
	var rp := Panel.new()
	rp.add_theme_stylebox_override("panel", _style(Color("#0d2338"), 40, Color(1, 1, 1, 0.10), 1))
	rp.position = Vector2(vw - 116, 10)
	rp.size = Vector2(96, 96)
	rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rp)
	ring = Ring.new()
	ring.position = Vector2(4, 4)
	ring.size = Vector2(88, 88)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rp.add_child(ring)
	timer_lbl = _lbl(rp, "٠:٣٠", font_b, 21, C_TXT, Vector2(0, 26), Vector2(96, 30), true, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl(rp, "الوقت", font_r, 12, C_DIM, Vector2(0, 56), Vector2(96, 16), true, HORIZONTAL_ALIGNMENT_CENTER)

func _build_side() -> void:
	var w := 344.0
	var pad := 22.0
	var rows := [
		{"k": "الشركة", "v": String(info.get("company", "TechNova")), "c": C_TXT, "s": 18},
		{"k": "المسمى الوظيفي", "v": String(info.get("title", "Developer")), "c": C_TXT, "s": 17},
		{"k": "الراتب المقترح (شهري)", "v": String(info.get("salary", "")), "c": C_GOLD, "s": 21},
	]
	var h := SIDE_H
	var x := vw - 22.0 - w
	var y := 118.0
	if portrait:
		w = vw - 28.0
		x = 14.0
		y = vh - h - 14.0
	side_card = Panel.new()
	side_card.add_theme_stylebox_override("panel", _style(C_CARD, 16, Color(0.25, 0.61, 0.88, 0.55), 1))
	side_card.position = Vector2(x, y)
	side_card.size = Vector2(w, h)
	side_card.clip_contents = true
	add_child(side_card)

	_lbl(side_card, "مقابلة العمل", font_b, 19, C_GOLD, Vector2(pad, 12), Vector2(w - pad * 2, 28))
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.12)
	sep.position = Vector2(pad, 46)
	sep.size = Vector2(w - pad * 2, 1)
	side_card.add_child(sep)

	var ry := 56.0
	for row in rows:
		var d: Dictionary = row
		var kl := _lbl(side_card, String(d["k"]), font_r, 13, C_DIM, Vector2(pad, ry), Vector2(w - pad * 2, 18))
		kl.clip_text = true
		var vl := _lbl(side_card, String(d["v"]), font_b, int(d["s"]), d["c"], Vector2(pad, ry + 18), Vector2(w - pad * 2, 30))
		vl.clip_text = true
		ry += 66.0

func _build_main() -> void:
	var w := vw - 44.0
	var h := 400.0
	var x := 22.0
	var y := 118.0
	if not portrait:
		w = vw - 22.0 - 344.0 - 22.0 - 14.0
		h = vh - 150.0 - 30.0
	else:
		h = vh - SIDE_H - 14.0 - 118.0 - 12.0
	main_card = Panel.new()
	main_card.add_theme_stylebox_override("panel", _style(C_CARD, 18, Color(1, 1, 1, 0.16), 1))
	main_card.position = Vector2(x, y)
	main_card.size = Vector2(w, h)
	add_child(main_card)

	prog_lbl = _lbl(main_card, "", font_b, 15, C_DIM, Vector2(18, 10), Vector2(w - 36, 22))
	q_lbl = _lbl(main_card, "", font_b, 22, C_TXT, Vector2(18, 38), Vector2(w - 36, 76))
	q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	var bh := 92.0
	var gap := 14.0
	if portrait:
		bh = 84.0
	var by := 150.0
	if not portrait:
		bh = 112.0
		gap = 20.0
		by = 186.0 + maxf(((h - 226.0) - (3.0 * bh + 2.0 * gap)) * 0.34, 0.0)
	for i in 3:
		var b := _btn(main_card, "", Vector2(18, by + i * (bh + gap)), Vector2(w - 36, bh), Color("#1b3d61"), C_EDGE, 19)
		var idx := i
		b.pressed.connect(func():
			picked.emit(idx))
		opt_btns.append(b)

	feedback_lbl = _lbl(main_card, "", font_b, 16, C_GREEN, Vector2(18, h - 40), Vector2(w - 36, 28), true, HORIZONTAL_ALIGNMENT_CENTER)

func _build_intro() -> void:
	intro_layer = Control.new()
	intro_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(intro_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.09, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro_layer.add_child(dim)

	var cw := minf(720.0, vw - 60.0)
	var ch := 300.0
	var box := Panel.new()
	box.add_theme_stylebox_override("panel", _style(Color("#12304f"), 18, C_GOLD, 2))
	box.position = Vector2((vw - cw) * 0.5, (vh - ch) * 0.5)
	box.size = Vector2(cw, ch)
	intro_layer.add_child(box)

	var av := Panel.new()
	av.add_theme_stylebox_override("panel", _style(Color("#1b2a4a"), 34, C_GOLD, 2))
	av.position = Vector2(cw - 92, 18)
	av.size = Vector2(68, 68)
	box.add_child(av)
	var ini := _lbl(av, "ه", font_b, 28, C_GOLD, Vector2(0, 16), Vector2(68, 36), true, HORIZONTAL_ALIGNMENT_CENTER)
	ini.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_lbl(box, "م. هشام · مسؤول التوظيف", font_b, 17, C_GOLD, Vector2(cw - 470, 24), Vector2(360, 24))
	_lbl(box, String(info.get("company", "TechNova")), font_r, 13, C_DIM, Vector2(cw - 470, 48), Vector2(360, 20))
	var txt := _lbl(box, String(info.get("intro", "")), font_r, 18, Color("#f6f0e4"), Vector2(28, 104), Vector2(cw - 56, 100))
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	var go := _btn(box, "يلا نبدأ", Vector2(cw - 210, ch - 74), Vector2(182, 52), C_GOLD, Color("#ffe08a"), 20, true)
	go.pressed.connect(func():
		intro_layer.visible = false
		started.emit())

func set_question(idx: int, total: int, q_text: String, opts: Array) -> void:
	if intro_layer != null:
		intro_layer.visible = false
	if feedback_lbl != null:
		feedback_lbl.text = ""
	if prog_lbl != null:
		prog_lbl.text = "سؤال " + str(idx + 1) + " من " + str(total)
	if q_lbl != null:
		q_lbl.text = q_text
	for i in opt_btns.size():
		var b: Button = opt_btns[i]
		if i < opts.size():
			b.visible = true
			b.text = String(opts[i])
			b.disabled = false
			b.add_theme_stylebox_override("normal", _style(Color("#1b3d61"), 12, C_EDGE, 1))
			b.add_theme_color_override("font_color", C_TXT)
		else:
			b.visible = false
	if ring != null:
		ring.pct = 1.0
		ring.col = C_GREEN
		ring.queue_redraw()
	if timer_lbl != null:
		timer_lbl.text = "٠:٣٠"

func set_timer(left: int) -> void:
	if timer_lbl != null:
		timer_lbl.text = "٠:" + ("%02d" % left)
	var col := C_GREEN
	if left <= 7:
		col = C_RED
	elif left <= 15:
		col = C_GOLD
	if timer_lbl != null:
		timer_lbl.add_theme_color_override("font_color", col)
	if ring != null:
		ring.pct = clampf(float(left) / 30.0, 0.0, 1.0)
		ring.col = col
		ring.queue_redraw()

func show_feedback(ok: bool, txt: String) -> void:
	if feedback_lbl != null:
		feedback_lbl.text = txt
		feedback_lbl.add_theme_color_override("font_color", C_GREEN if ok else C_RED)
	for b in opt_btns:
		(b as Button).disabled = true

func mark_choice(pick: int, right: int) -> void:
	for i in opt_btns.size():
		var b: Button = opt_btns[i]
		var edge := Color(1, 1, 1, 0.14)
		if i == right:
			edge = C_GREEN
		elif i == pick:
			edge = C_RED
		b.add_theme_stylebox_override("normal", _style(Color("#1b3d61"), 12, edge, 2))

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

func _btn(parent: Node, txt: String, pos: Vector2, sz: Vector2, bg: Color, edge: Color, fsize := 18, dark_text := false) -> Button:
	var b := Button.new()
	b.text = txt
	if font_b != null:
		b.add_theme_font_override("font", font_b)
	b.add_theme_font_size_override("font_size", fsize)
	var txt_col := Color("#10202c") if dark_text else C_TXT
	b.add_theme_color_override("font_color", txt_col)
	b.add_theme_color_override("font_hover_color", txt_col)
	b.add_theme_color_override("font_pressed_color", txt_col)
	b.add_theme_color_override("font_disabled_color", Color("#8fa3ba"))
	b.add_theme_stylebox_override("normal", _style(bg, 12, edge, 1))
	b.add_theme_stylebox_override("hover", _style(bg.lightened(0.10), 12, C_GOLD, 2))
	b.add_theme_stylebox_override("pressed", _style(bg.darkened(0.12), 12, C_GOLD, 2))
	b.add_theme_stylebox_override("disabled", _style(Color("#22354a"), 12, Color(1, 1, 1, 0.10), 1))
	b.position = pos
	b.size = sz
	parent.add_child(b)
	return b
