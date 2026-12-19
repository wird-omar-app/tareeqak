extends Control
# شاشة الدرس — المرجع: «الدرس الأول: المتغيرات» (١٩ ديسمبر).
# ٣ تابات جوه نفس البانل (الشرح / الكود / التشغيل)، والمخرجات ظاهرة دايمًا تحت الكود.
# بتتظبط لوحدها على العرض (لاندسكيب) والطول (موبايل): المحرر بياخد الشاشة، ولوحة التقدم تحت/جنب.

signal closed
signal submitted(passed: bool, reward: int, xp: int)
signal quiz_passed(score: int)
signal project_submitted(ok: bool, reward: int, xp: int)

const PyRunner = preload("res://systems/py_runner.gd")

const C_TXT := Color("#e8f1ff")
const C_DIM := Color("#93a9c7")
const C_EDGE := Color("#49d6ff")
const C_GREEN := Color("#2fd36a")
const C_GOLD := Color("#ffc940")
const C_RED := Color("#ff6b6b")
const C_CODE_BG := Color("#050b11")

const KEYWORDS := ["for", "in", "while", "if", "elif", "else", "def", "return",
	"break", "continue", "pass", "and", "or", "not", "True", "False", "None",
	"import", "from", "range", "len", "str", "int", "float"]

class Ring extends Control:
	var pct := 0.0
	func _draw() -> void:
		var c := size * 0.5
		var r: float = minf(size.x, size.y) * 0.5 - 7.0
		draw_arc(c, r, 0.0, TAU, 72, Color(1, 1, 1, 0.10), 11.0, true)
		var end: float = -PI * 0.5 + TAU * clampf(pct, 0.0, 1.0)
		draw_arc(c, r, -PI * 0.5, end, 72, C_GREEN, 11.0, true)

var font_r: Font
var font_b: Font
var font_m: Font

var lesson: Dictionary = {}
var quiz: Array = []
var project: Dictionary = {}
var q_i := 0
var q_score := 0
var q_locked := false
var quiz_done := false
var proj_done := false
var course: Array = []
var done_flags: Array = []
var tab := 0
var editor: CodeEdit
var code_bb: RichTextLabel
var out_strip: RichTextLabel
var strip_status: Label
var run_btn: Button
var clear_btn: Button
var tab_btns: Array = []
var pages: Array = []
var toast_pill: Panel
var toast_lbl: Label
var ring: Control
var ring_lbl: Label
var course_rows: Array = []
var mission_count: Label
var confirm_layer: Control
var ran_ok := false
var passed := false
var _last_good := ""
var _toast_t := 0.0

# هندسة الشاشة
var vw := 1280.0
var vh := 720.0
var portrait := false
var mission_pos := Vector2(14, 132)
var mission_size := Vector2(252, 104)
var main_pos := Vector2(286, 20)
var main_size := Vector2(676, 566)
var prog_pos := Vector2(972, 20)
var prog_size := Vector2(294, 452)
var content_h := 312.0
var pad := 16.0
var ui: Control
var ui_scale := 1.0

# ------------------------------------------------------------------ build
func build(p_lesson: Dictionary, p_course: Array, p_done: Array, fr: Font, fb: Font, fm: Font, p_quiz: Array = [], p_project: Dictionary = {}) -> void:
	lesson = p_lesson
	quiz = p_quiz
	project = p_project
	course = p_course
	done_flags = p_done.duplicate()
	font_r = fr
	font_b = fb
	font_m = fm
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	_compute_layout()

	# مساحة تصميم بتتكبر لتملأ الشاشة — الشاشة العريضة كانت بتسيب التلت اليمين فاضي
	ui = Control.new()
	ui.size = Vector2(vw, vh)
	ui.scale = Vector2(ui_scale, ui_scale)
	ui.position = _ui_origin()
	ui.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(ui)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.09, 0.50)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(dim)

	_build_mission_card()
	_build_main_panel()
	_build_progress_panel()
	_build_toast()
	_build_confirm()
	_set_tab(0)
	refresh()

func _ui_origin() -> Vector2:
	var vs := get_viewport_rect().size
	return Vector2((maxf(vs.x, 320.0) - vw * ui_scale) * 0.5, (maxf(vs.y, 480.0) - vh * ui_scale) * 0.5)

func _compute_layout() -> void:
	var vs := get_viewport_rect().size
	var rw := maxf(vs.x, 320.0)
	var rh := maxf(vs.y, 480.0)
	portrait = rh > rw * 1.15
	if portrait:
		ui_scale = 1.0
		vw = rw
		vh = rh
	else:
		# لاندسكيب: مساحة تصميم ١٢٨٠×٧٢٠ بتتكبر بنسبة واحدة وتتوسّط
		ui_scale = minf(rw / 1280.0, rh / 720.0)
		vw = 1280.0
		vh = 720.0
	if portrait:
		mission_pos = Vector2(14, 140)
		mission_size = Vector2(vw - 28, 100)
		var mp_y := 236.0
		# على الطولي الكارت على قد المحتوى — مش شاشة سودا فاضية
		content_h = clampf(vh * 0.19, 430.0, 520.0)
		main_pos = Vector2(14, mp_y)
		main_size = Vector2(vw - 28, content_h + 254.0)
		var prog_h: float = clampf(vh * 0.2, 300.0, 380.0)
		prog_pos = Vector2(14, main_pos.y + main_size.y + 14)
		prog_size = Vector2(vw - 28, prog_h)
		# توسيط المجموعة في المساحة الفاضية
		var bottom := prog_pos.y + prog_size.y
		var shift := maxf(0.0, (vh - bottom) * 0.5 - 60.0)
		mission_pos.y += shift
		main_pos.y += shift
		prog_pos.y += shift
	else:
		mission_pos = Vector2(14, 132)
		mission_size = Vector2(252, 100)
		main_pos = Vector2(286, 20)
		main_size = Vector2(676, 566)
		prog_pos = Vector2(972, 20)
		prog_size = Vector2(294, 452)
		content_h = 312.0

# ------------------------------------------------------------------ helpers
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

func _glow_panel(parent: Node, pos: Vector2, sz: Vector2, radius: int, top_c: Color, bot_c: Color, edge: Color) -> Panel:
	var p := Panel.new()
	var sb := _style(top_c, radius, edge, 2)
	sb.bg_color = bot_c
	sb.shadow_color = Color(edge.r, edge.g, edge.b, 0.35)
	sb.shadow_size = 14
	p.add_theme_stylebox_override("panel", sb)
	p.position = pos
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(p)
	var sheen := Panel.new()
	sheen.add_theme_stylebox_override("panel", _style(Color(top_c.r, top_c.g, top_c.b, 0.55), radius - 2, Color(0, 0, 0, 0), 0))
	sheen.position = Vector2(2, 2)
	sheen.size = Vector2(sz.x - 4, 46)
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(sheen)
	return p

func _lbl(parent: Node, txt: String, f: Font, size: int, col: Color, pos: Vector2, sz: Vector2, rtl := true, align := HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	var l := Label.new()
	l.text = txt
	if f:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text_direction = Control.TEXT_DIRECTION_RTL if rtl else Control.TEXT_DIRECTION_LTR
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _body(parent: Node, txt: String, f: Font, size: int, col: Color, pos: Vector2, sz: Vector2) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.text = txt
	r.fit_content = false
	r.scroll_active = true
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f:
		r.add_theme_font_override("normal_font", f)
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_color_override("default_color", col)
	r.add_theme_constant_override("line_separation", 7)
	r.text_direction = Control.TEXT_DIRECTION_RTL
	r.position = pos
	r.size = sz
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r

func _python_chip(parent: Node, pos: Vector2, sz: float) -> Control:
	var chip := Panel.new()
	var sb := _style(Color("#123a63"), int(sz * 0.28), Color("#2f7bff"), 2)
	sb.shadow_color = Color(0.2, 0.5, 1.0, 0.35)
	sb.shadow_size = 8
	chip.add_theme_stylebox_override("panel", sb)
	chip.position = pos
	chip.size = Vector2(sz, sz)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(chip)
	var t := _lbl(chip, "py", font_b, int(sz * 0.46), Color("#cfe3ff"), Vector2(0, 0), Vector2(sz, sz), false, HORIZONTAL_ALIGNMENT_CENTER)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var dot := Panel.new()
	dot.add_theme_stylebox_override("panel", _style(Color("#ffd43b"), 4, Color(0, 0, 0, 0), 0))
	dot.position = Vector2(sz - 12, 4)
	dot.size = Vector2(8, 8)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(dot)
	return chip

func _btn(parent: Node, txt: String, pos: Vector2, sz: Vector2, bg: Color, edge: Color, fsize := 18, dark_text := false) -> Button:
	var b := Button.new()
	b.text = txt
	if font_b:
		b.add_theme_font_override("font", font_b)
	b.add_theme_font_size_override("font_size", fsize)
	var txt_col := Color("#10202c") if dark_text else Color("#ffffff")
	b.add_theme_color_override("font_color", txt_col)
	b.add_theme_color_override("font_hover_color", txt_col)
	b.add_theme_color_override("font_pressed_color", txt_col)
	b.add_theme_stylebox_override("normal", _style(bg, 12, edge, 2))
	b.add_theme_stylebox_override("hover", _style(bg.lightened(0.12), 12, edge.lightened(0.15), 2))
	b.add_theme_stylebox_override("pressed", _style(bg.darkened(0.15), 12, edge, 2))
	b.position = pos
	b.size = sz
	parent.add_child(b)
	return b

# ------------------------------------------------------------------ mission card
func _build_mission_card() -> void:
	var card := _glow_panel(self, mission_pos, mission_size, 16, Color("#173353"), Color("#0b1a2c"), Color("#3f9be0"))
	var chip := _lbl(card, "</>", font_b, 20, C_GOLD, Vector2(10, 8), Vector2(46, 30), false, HORIZONTAL_ALIGNMENT_CENTER)
	chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl(card, "مهمة التعلم", font_b, 19, C_GOLD, Vector2(60, 8), Vector2(mission_size.x - 160, 28))
	var body := _body(card, String(lesson.get("mission", "")), font_r, 13, Color("#d3e2f5"), Vector2(10, 40), Vector2(mission_size.x - 20, 28))
	body.scroll_active = false
	var reward := int(lesson.get("reward", 0))
	var gxp := int(lesson.get("xp", 0))
	_lbl(card, "المكافأة: +" + str(reward) + " جنيه · +" + str(gxp) + " XP", font_b, 12, C_GREEN, Vector2(10, 70), Vector2(mission_size.x - 20, 20))
	mission_count = _lbl(card, "(0/1)", font_b, 14, C_TXT, Vector2(mission_size.x - 76, 8), Vector2(64, 26), false, HORIZONTAL_ALIGNMENT_RIGHT)

# ------------------------------------------------------------------ main panel
func _build_main_panel() -> void:
	var panel := _glow_panel(ui, main_pos, main_size, 22, Color("#122c4c"), Color("#0a1729"), C_EDGE)
	var inner_w := main_size.x - pad * 2.0
	_python_chip(panel, Vector2(pad, 10), 44)
	_lbl(panel, String(lesson.get("title", "")), font_b, 23, C_TXT, Vector2(pad + 56, 8), Vector2(inner_w - 56, 30))
	_lbl(panel, "Python", font_m, 14, Color("#7fb6ff"), Vector2(pad + 52, 36), Vector2(120, 16), false, HORIZONTAL_ALIGNMENT_LEFT)

	var names := ["الشرح", "الكود", "التشغيل", "الاختبار", "المشروع"]
	var tw := (inner_w - 48.0) / 5.0
	for i in 5:
		var b := _btn(panel, String(names[i]), Vector2(pad + i * (tw + 10.0), 62), Vector2(tw, 38), Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.16), 15)
		b.pressed.connect(_on_tab_pressed.bind(i))
		tab_btns.append(b)

	var content := Control.new()
	content.position = Vector2(pad, 108)
	content.size = Vector2(inner_w, content_h)
	content.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(content)
	pages.append(_page_explain(content))
	pages.append(_page_code(content))
	pages.append(_page_run(content))
	pages.append(_page_quiz(content))
	pages.append(_page_project(content))

	# شريط المخرجات — ظاهر في كل التابات
	var strip_y := 108.0 + content_h + 8.0
	var strip := Panel.new()
	strip.add_theme_stylebox_override("panel", _style(C_CODE_BG, 10, Color(1, 1, 1, 0.10), 1))
	strip.position = Vector2(pad, strip_y)
	strip.size = Vector2(inner_w, 58)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(strip)
	_lbl(strip, "المخرجات", font_b, 13, Color("#7fb6ff"), Vector2(8, 4), Vector2(80, 18), false, HORIZONTAL_ALIGNMENT_LEFT)
	strip_status = _lbl(strip, "", font_b, 13, C_DIM, Vector2(inner_w - 300, 4), Vector2(292, 18), true, HORIZONTAL_ALIGNMENT_RIGHT)
	out_strip = RichTextLabel.new()
	out_strip.bbcode_enabled = true
	out_strip.fit_content = false
	out_strip.scroll_active = true
	out_strip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if font_m:
		out_strip.add_theme_font_override("normal_font", font_m)
	out_strip.add_theme_font_size_override("normal_font_size", 14)
	out_strip.add_theme_color_override("default_color", Color("#9fb3b8"))
	out_strip.text_direction = Control.TEXT_DIRECTION_LTR
	out_strip.position = Vector2(8, 24)
	out_strip.size = Vector2(inner_w - 16, 30)
	out_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out_strip.text = "المخرجات هتظهر هنا بعد ما تشغّل."
	strip.add_child(out_strip)

	# أزرار التشغيل والمسح
	var by := strip_y + 66.0
	var clear_w := 132.0
	run_btn = _btn(panel, "▶  تشغيل الكود", Vector2(pad, by), Vector2(inner_w - clear_w - 10.0, 58), Color("#1f9d45"), C_GREEN, 22)
	run_btn.pressed.connect(do_run)
	clear_btn = _btn(panel, "مسح الكود", Vector2(pad + inner_w - clear_w, by), Vector2(clear_w, 58), Color("#2a3d55"), Color("#7f93a8"), 16)
	clear_btn.pressed.connect(_on_clear_pressed)


# ------------------------------------------------------------------ الاختبار (٥ أسئلة)
var q_q_lbl: Label
var q_why_lbl: Label
var q_score_lbl: Label
var q_next_btn: Button
var q_btns: Array = []

func _page_quiz(parent: Node) -> Control:
	var page := Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(page)
	var w: float = parent.size.x

	q_score_lbl = _lbl(page, "", font_b, 14, C_DIM, Vector2(8, 2), Vector2(w - 16, 20))
	q_q_lbl = _lbl(page, "", font_b, 20, C_TXT, Vector2(8, 26), Vector2(w - 16, 70))
	q_q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q_q_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	var by := 104.0
	var bh := 62.0
	for i in 3:
		var b := _btn(page, "", Vector2(8, by + i * (bh + 10.0)), Vector2(w - 16, bh), Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.18), 17)
		var idx := i
		b.pressed.connect(func(): _quiz_pick(idx))
		q_btns.append(b)

	q_why_lbl = _lbl(page, "", font_r, 14, C_DIM, Vector2(8, by + 3 * (bh + 10.0) + 2), Vector2(w - 16, 44))
	q_why_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q_why_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	q_next_btn = _btn(page, "التالي ▸", Vector2(8, by + 3 * (bh + 10.0) + 52), Vector2(180, 44), Color("#1f9d45"), C_GREEN, 17)
	q_next_btn.visible = false
	q_next_btn.pressed.connect(_quiz_next)
	_quiz_render()
	return page

func _quiz_render() -> void:
	if q_q_lbl == null:
		return
	if quiz.is_empty():
		q_q_lbl.text = "مفيش أسئلة."
		return
	if q_i >= quiz.size():
		var ok := q_score >= 4
		q_q_lbl.text = "خلصت الاختبار — " + str(q_score) + " من " + str(quiz.size())
		q_score_lbl.text = "النتيجة: " + str(q_score) + "/" + str(quiz.size())
		q_why_lbl.text = "عدّيت ✓ — المشروع اتفتح ليك" if ok else "محتاج ٤ من ٥ — راجع الشرح وارجع تاني"
		q_why_lbl.add_theme_color_override("font_color", C_GREEN if ok else C_RED)
		for b in q_btns:
			(b as Button).visible = false
		q_next_btn.visible = false
		return
	var q: Dictionary = quiz[q_i]
	q_score_lbl.text = "سؤال " + str(q_i + 1) + " من " + str(quiz.size()) + "  ·  صح " + str(q_score)
	q_q_lbl.text = String(q["q"])
	q_why_lbl.text = ""
	q_next_btn.visible = false
	var opts: Array = q["opts"]
	for i in q_btns.size():
		var b: Button = q_btns[i]
		b.visible = i < opts.size()
		if i < opts.size():
			b.text = String(opts[i])
			b.disabled = false
			b.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.06), 12, Color(1, 1, 1, 0.18), 1))
			b.add_theme_color_override("font_color", C_TXT)
	q_locked = false

func _quiz_pick(idx: int) -> void:
	if q_locked or q_i >= quiz.size():
		return
	q_locked = true
	var q: Dictionary = quiz[q_i]
	var right := int(q["right"])
	if idx == right:
		q_score += 1
	for i in q_btns.size():
		var b: Button = q_btns[i]
		b.disabled = true
		var edge := Color(1, 1, 1, 0.10)
		if i == right:
			edge = C_GREEN
		elif i == idx:
			edge = C_RED
		b.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.04), 12, edge, 2))
	q_why_lbl.text = ("✓ صح — " if idx == right else "✗ غلط — ") + String(q.get("why", ""))
	q_why_lbl.add_theme_color_override("font_color", C_GREEN if idx == right else C_RED)
	q_next_btn.visible = true
	q_next_btn.text = "التالي ▸" if q_i < quiz.size() - 1 else "النتيجة"
	q_score_lbl.text = "سؤال " + str(q_i + 1) + " من " + str(quiz.size()) + "  ·  صح " + str(q_score)

func _quiz_next() -> void:
	q_i += 1
	_quiz_render()
	if q_i >= quiz.size() and not quiz_done:
		var ok := q_score >= 4
		if ok:
			quiz_done = true
			quiz_passed.emit(q_score)
			refresh()

# ------------------------------------------------------------------ المشروع
var proj_status: Label
var proj_btn_run: Button
var proj_btn_send: Button
var proj_ok := false

func _page_project(parent: Node) -> Control:
	var page := Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(page)
	var w: float = parent.size.x
	_lbl(page, String(project.get("title", "المشروع")), font_b, 20, C_GOLD, Vector2(8, 2), Vector2(w - 16, 26))
	var brief := _body(page, String(project.get("brief", "")), font_r, 14, Color("#d3e2f5"), Vector2(8, 30), Vector2(w - 16, 46))
	brief.scroll_active = false
	var ry := 80.0
	var reqs: Array = project.get("reqs", [])
	for r in reqs:
		_lbl(page, "• " + String(r), font_r, 13, Color("#cfe0f5"), Vector2(8, ry), Vector2(w - 16, 20))
		ry += 22.0
	_lbl(page, "تلميح: " + String(project.get("hint", "")), font_r, 13, C_DIM, Vector2(8, ry + 6), Vector2(w - 16, 20))
	proj_status = _lbl(page, "", font_b, 14, C_DIM, Vector2(8, ry + 32), Vector2(w - 16, 22))
	proj_btn_run = _btn(page, "▶  شغّل المشروع", Vector2(8, ry + 62), Vector2((w - 24) * 0.5, 48), Color("#1f9d45"), C_GREEN, 18)
	proj_btn_run.pressed.connect(project_run)
	proj_btn_send = _btn(page, "سلّم المشروع", Vector2(8 + (w - 24) * 0.5 + 8, ry + 62), Vector2((w - 24) * 0.5, 48), Color("#2a3d55"), Color("#7f93a8"), 18)
	proj_btn_send.pressed.connect(project_submit)
	return page

func project_run() -> Dictionary:
	var res := do_run()
	var want: Array = project.get("expected", [])
	var got: Array = res.get("output", [])
	var ok := bool(res.get("ok", false)) and got.size() == want.size()
	if ok:
		for i in want.size():
			if String(got[i]).strip_edges() != String(want[i]).strip_edges():
				ok = false
				break
	proj_ok = ok
	if proj_status != null:
		if ok:
			proj_status.text = "✓ مخرجات المشروع مطابقة — سلّمه"
			proj_status.add_theme_color_override("font_color", C_GREEN)
		else:
			proj_status.text = "✗ المخرجات مش مطابقة للمطلوب (" + str(got.size()) + "/" + str(want.size()) + " سطر)"
			proj_status.add_theme_color_override("font_color", C_RED)
	return res

func project_submit() -> void:
	if proj_done:
		return
	if not proj_ok:
		project_run()
		if not proj_ok:
			_show_toast("شغّل المشروع الأول — المخرجات لازم تطابق المطلوب", false)
			return
	proj_done = true
	if proj_status != null:
		proj_status.text = "✓ المشروع اتسجل في الـCV"
		proj_status.add_theme_color_override("font_color", C_GREEN)
	_show_toast("المشروع اتحفظ في الـCV ✓", true)
	project_submitted.emit(true, int(project.get("reward", 0)), int(project.get("xp", 0)))
	refresh()

# ------------------------------------------------------------------ pages
func _page_explain(parent: Node) -> Control:
	var page := Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(page)
	var pw: float = page.size.x if page.size.x > 0.0 else parent.size.x
	var left_w: float = minf(pw * 0.46, 420.0) if portrait else 300.0
	var gap := 16.0
	var right_x := left_w + gap
	var right_w: float = pw - right_x

	_lbl(page, String(lesson.get("explain_title", "")), font_b, 19, C_GOLD, Vector2(0, 0), Vector2(left_w, 26))
	var body := _body(page, String(lesson.get("explain_body", "")), font_r, 15, Color("#d6e4f7"), Vector2(0, 30), Vector2(left_w, 108))
	body.scroll_active = false

	var ex_h: float = minf(164.0, content_h - 148.0)
	var ex := Panel.new()
	ex.add_theme_stylebox_override("panel", _style(Color("#0a1a2e"), 12, Color("#2f7bff"), 1))
	ex.position = Vector2(0, 148)
	ex.size = Vector2(left_w, ex_h)
	ex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(ex)
	_lbl(ex, "مثال:", font_b, 16, C_GOLD, Vector2(10, 6), Vector2(left_w - 20, 22))
	var exbody := RichTextLabel.new()
	exbody.bbcode_enabled = true
	exbody.fit_content = false
	exbody.scroll_active = false
	exbody.autowrap_mode = TextServer.AUTOWRAP_OFF
	if font_m:
		exbody.add_theme_font_override("normal_font", font_m)
	exbody.add_theme_font_size_override("normal_font_size", 14)
	exbody.add_theme_color_override("default_color", C_TXT)
	exbody.text_direction = Control.TEXT_DIRECTION_LTR
	exbody.position = Vector2(12, 32)
	exbody.size = Vector2(left_w - 24, ex_h - 40)
	exbody.text = _bb(String(lesson.get("example", "")))
	exbody.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ex.add_child(exbody)

	var cv_h: float = minf(content_h, 420.0) if portrait else content_h
	var cview := Panel.new()
	cview.add_theme_stylebox_override("panel", _style(C_CODE_BG, 12, Color(1, 1, 1, 0.10), 1))
	cview.position = Vector2(right_x, 0)
	cview.size = Vector2(right_w, cv_h)
	cview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(cview)
	_lbl(cview, "app.py", font_m, 13, Color("#7f93a8"), Vector2(10, 6), Vector2(120, 18), false, HORIZONTAL_ALIGNMENT_LEFT)
	code_bb = RichTextLabel.new()
	code_bb.bbcode_enabled = true
	code_bb.fit_content = false
	code_bb.scroll_active = true
	code_bb.autowrap_mode = TextServer.AUTOWRAP_OFF
	if font_m:
		code_bb.add_theme_font_override("normal_font", font_m)
	code_bb.add_theme_font_size_override("font_size", 17)
	code_bb.add_theme_font_size_override("normal_font_size", 17)
	code_bb.add_theme_color_override("default_color", C_TXT)
	code_bb.text_direction = Control.TEXT_DIRECTION_LTR
	code_bb.position = Vector2(12, 30)
	code_bb.size = Vector2(right_w - 24, cv_h - 40)
	code_bb.text = _bb_numbered(String(lesson.get("example", "")))
	code_bb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cview.add_child(code_bb)
	return page

func _page_code(parent: Node) -> Control:
	var page := Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	page.visible = false
	parent.add_child(page)
	var pw: float = parent.size.x

	editor = CodeEdit.new()
	editor.text = String(lesson.get("starter", ""))
	_last_good = editor.text
	if font_m:
		editor.add_theme_font_override("font", font_m)
	editor.add_theme_font_size_override("font_size", 18)
	editor.add_theme_color_override("font_color", Color("#e6f0f2"))
	editor.add_theme_color_override("caret_color", Color("#8fd0c8"))
	editor.add_theme_color_override("background_color", C_CODE_BG)
	editor.add_theme_color_override("current_line_color", Color(1, 1, 1, 0.045))
	editor.add_theme_color_override("line_number_color", Color("#4a6079"))
	editor.position = Vector2(0, 0)
	editor.size = Vector2(pw, content_h - 30.0)
	editor.text_direction = Control.TEXT_DIRECTION_LTR
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.gutters_draw_line_numbers = true
	editor.indent_size = 4
	editor.syntax_highlighter = _make_highlighter()
	editor.text_changed.connect(_on_code_changed)
	page.add_child(editor)

	var hint := _lbl(page, "تلميح: " + String(lesson.get("hint", "")), font_r, 12, Color("#8fa8c8"), Vector2(0, content_h - 26.0), Vector2(minf(pw, 560.0), 22), false, HORIZONTAL_ALIGNMENT_LEFT)
	hint.clip_text = true
	return page

func _page_run(parent: Node) -> Control:
	var page := Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	page.visible = false
	parent.add_child(page)
	var pw: float = parent.size.x
	var bg := Panel.new()
	bg.add_theme_stylebox_override("panel", _style(C_CODE_BG, 12, Color(1, 1, 1, 0.10), 1))
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(bg)
	var title := _lbl(page, "نتيجة التشغيل", font_b, 16, Color("#7fb6ff"), Vector2(12, 6), Vector2(240, 22), false, HORIZONTAL_ALIGNMENT_LEFT)
	title.name = "Title"
	var log := RichTextLabel.new()
	log.name = "Log"
	log.bbcode_enabled = true
	log.fit_content = false
	log.scroll_active = true
	log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if font_m:
		log.add_theme_font_override("normal_font", font_m)
	log.add_theme_font_size_override("normal_font_size", 16)
	log.add_theme_color_override("default_color", Color("#cfd9e6"))
	log.text_direction = Control.TEXT_DIRECTION_LTR
	log.position = Vector2(12, 34)
	log.size = Vector2(pw - 24, content_h - 46)
	log.text = "[color=#8fa8c8]اضغط «تشغيل الكود» ونتيجة التشغيل هتظهر هنا.[/color]"
	log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(log)
	return page

func _make_highlighter() -> CodeHighlighter:
	var hl := CodeHighlighter.new()
	hl.number_color = Color("#ffb86b")
	hl.function_color = Color("#d2a8ff")
	hl.symbol_color = Color("#9fb3c8")
	hl.member_variable_color = Color("#e8f1ff")
	for k in KEYWORDS:
		hl.add_keyword_color(String(k), Color("#79c0ff"))
	hl.add_keyword_color("print", Color("#d2a8ff"))
	hl.add_color_region("\"", "\"", Color("#7ee787"), false)
	hl.add_color_region("'", "'", Color("#7ee787"), false)
	hl.add_color_region("#", "", Color("#6b7f99"), true)
	return hl

# ------------------------------------------------------------------ progress panel
func _build_progress_panel() -> void:
	var panel := _glow_panel(ui, prog_pos, prog_size, 22, Color("#122c4c"), Color("#0a1729"), C_EDGE)
	_lbl(panel, "تقدمك في الدورة", font_b, 19, C_GOLD, Vector2(14, 8), Vector2(prog_size.x - 28, 26))

	var ring_sz := 100.0
	var rx: float = (prog_size.x - ring_sz) * 0.5
	var ry := 44.0
	if portrait:
		rx = 34.0
		ry = 60.0
	ring = Ring.new()
	ring.position = Vector2(rx, ry)
	ring.size = Vector2(ring_sz, ring_sz)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(ring)
	ring_lbl = _lbl(panel, "0%", font_b, 22, C_TXT, Vector2(rx, ry), Vector2(ring_sz, ring_sz), false, HORIZONTAL_ALIGNMENT_CENTER)
	ring_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	course_rows = []
	var n := course.size()
	if portrait:
		var col_w: float = (prog_size.x - 190.0) / 2.0
		var y0 := 52.0
		for i in n:
			var col := i / 3
			var rowi := i % 3
			var x: float = 180.0 + float(1 - col) * col_w
			var y: float = y0 + float(rowi) * 62.0
			_add_course_row(panel, i, Vector2(x, y), col_w - 12.0)
	else:
		var y := 168.0
		for i in n:
			_add_course_row(panel, i, Vector2(10, y), prog_size.x - 24.0)
			y += 38.0

func _add_course_row(panel: Panel, i: int, pos: Vector2, w: float) -> void:
	var glyph := _lbl(panel, "—", font_b, 16, C_DIM, pos, Vector2(28, 30), false, HORIZONTAL_ALIGNMENT_CENTER)
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var name := _lbl(panel, String(course[i]), font_r, 15, C_DIM, Vector2(pos.x + 34, pos.y), Vector2(w - 34, 30))
	course_rows.append({"name": name, "glyph": glyph})

# ------------------------------------------------------------------ toast + confirm
func _build_toast() -> void:
	toast_pill = Panel.new()
	toast_pill.add_theme_stylebox_override("panel", _style(Color("#0d3320"), 14, C_GREEN, 2))
	var tw: float = minf(600.0, vw - 80.0)
	toast_pill.position = Vector2((vw - tw) * 0.5, vh - 96.0)
	toast_pill.size = Vector2(tw, 46)
	toast_pill.visible = false
	toast_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(toast_pill)
	toast_lbl = _lbl(toast_pill, "", font_b, 16, Color("#d8ffe8"), Vector2(0, 0), Vector2(tw, 46), true, HORIZONTAL_ALIGNMENT_CENTER)
	toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _show_toast(txt: String, ok := true) -> void:
	toast_pill.visible = true
	toast_lbl.text = txt
	toast_pill.add_theme_stylebox_override("panel", _style(Color("#0d3320") if ok else Color("#3a1418"), 14, C_GREEN if ok else C_RED, 2))
	toast_lbl.add_theme_color_override("font_color", Color("#d8ffe8") if ok else Color("#ffd9d9"))
	_toast_t = 3.2

func _build_confirm() -> void:
	confirm_layer = Control.new()
	confirm_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm_layer.visible = false
	confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(confirm_layer)
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, 0.6)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm_layer.add_child(veil)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _style(Color("#101d2e"), 18, C_EDGE, 2))
	var cw := 460.0
	card.position = Vector2((vw - cw) * 0.5, (vh - 190.0) * 0.5)
	card.size = Vector2(cw, 190)
	confirm_layer.add_child(card)
	_lbl(card, "متأكد إنك عايز تمسح الكود كله؟", font_b, 20, C_TXT, Vector2(16, 18), Vector2(cw - 32, 30))
	_lbl(card, "شغلك اللي كتبته هيتشال ومش هينفع ترجع فيه.", font_r, 14, Color("#93a9c7"), Vector2(16, 56), Vector2(cw - 32, 40))
	var yes := _btn(card, "امسح", Vector2(16, 118), Vector2(206, 52), Color("#a8242a"), C_RED, 18)
	yes.pressed.connect(_do_clear)
	var no := _btn(card, "إلغاء", Vector2(238, 118), Vector2(206, 52), Color("#2a3d55"), Color("#7f93a8"), 18)
	no.pressed.connect(func(): confirm_layer.visible = false)

func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0 and toast_pill != null:
			toast_pill.visible = false

# ------------------------------------------------------------------ tabs
func _on_tab_pressed(i: int) -> void:
	_set_tab(i)

func _set_tab(i: int) -> void:
	tab = i
	for k in pages.size():
		(pages[k] as Control).visible = (k == i)
	# أزرار التشغيل وشريط المخرجات بتوع تاب الكود — بتتشال من الشرح والاختبار
	if run_btn != null:
		run_btn.visible = (i == 1 or i == 2)
	if clear_btn != null:
		clear_btn.visible = (i == 1 or i == 2)
	if out_strip != null and out_strip.get_parent() != null:
		var st: Control = out_strip.get_parent() as Control
		if st != null:
			st.visible = (i != 3)
	for k in tab_btns.size():
		var b: Button = tab_btns[k]
		if k == i:
			b.add_theme_stylebox_override("normal", _style(Color("#1f5fbf"), 12, C_EDGE, 2))
			b.add_theme_stylebox_override("hover", _style(Color("#2a6ed6"), 12, C_EDGE, 2))
			b.add_theme_color_override("font_color", Color("#ffffff"))
		else:
			b.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.06), 12, Color(1, 1, 1, 0.16), 1))
			b.add_theme_stylebox_override("hover", _style(Color(1, 1, 1, 0.12), 12, Color(1, 1, 1, 0.24), 1))
			b.add_theme_color_override("font_color", C_TXT)

# ------------------------------------------------------------------ code
func _on_clear_pressed() -> void:
	confirm_layer.visible = true

func _do_clear() -> void:
	confirm_layer.visible = false
	editor.text = ""
	_last_good = ""
	_show_toast("اتمسح — ابدأ من جديد", true)

func _on_code_changed() -> void:
	if editor == null:
		return
	if editor.text.length() > 8000:
		editor.text = _last_good
		_show_toast("الكود أطول من المسموح (٨٠٠٠ حرف) — امسح شوية", false)
		return
	_last_good = editor.text

func do_run() -> Dictionary:
	if editor == null:
		return {}
	var runner = PyRunner.new()
	var res: Dictionary = runner.run(editor.text)
	ran_ok = bool(res["ok"])
	var lines: Array = res["output"]
	var page_log: RichTextLabel = pages[2].get_node("Log")
	if ran_ok:
		strip_status.text = "✓ اشتغل بدون أخطاء"
		strip_status.add_theme_color_override("font_color", C_GREEN)
		if lines.size() > 0:
			out_strip.text = "[color=#e8f1ff]" + _esc(String(lines[0])) + "[/color]"
			if lines.size() > 1:
				out_strip.text += "  [color=#93a9c7]…[/color]"
		else:
			out_strip.text = "[color=#93a9c7]مفيش طباعة[/color]"
		var bb := "[color=#7ee787]✓ الكود اشتغل بدون أخطاء[/color]\n\n"
		if lines.is_empty():
			bb += "[color=#93a9c7]مفيش طباعة — الكود اشتغل بس ماطبعش حاجة.[/color]"
		else:
			bb += "[color=#93a9c7]المخرجات:[/color]\n"
			for l in lines:
				bb += "[color=#e8f1ff]" + _esc(String(l)) + "[/color]\n"
		page_log.text = bb
		_show_toast("أحسنت! تم تشغيل الكود بنجاح ✓", true)
		refresh()
	else:
		var el := int(res["error_line"])
		var first := String(res["error"]).split("\n")
		var head := String(first[0]) if first.size() > 0 else ""
		var ar := String(first[1]) if first.size() > 1 else ""
		strip_status.text = "✗ خطأ في السطر " + str(el) if el > 0 else "✗ خطأ"
		strip_status.add_theme_color_override("font_color", C_RED)
		out_strip.text = "[color=#ff8a80]" + _esc(head) + "[/color]"
		var bb2 := "[color=#ff8a80]✗ " + _esc(head) + "[/color]\n"
		if el > 0:
			bb2 += "[color=#ffc940]السطر " + str(el) + "[/color]\n"
		bb2 += "[color=#ffd9d9]" + _esc(ar) + "[/color]\n"
		page_log.text = bb2
		_show_toast("الكود فيه خطأ — بص على السطر " + str(el) if el > 0 else "الكود فيه خطأ", false)
		refresh()
	return res

func _check_pass() -> bool:
	var runner = PyRunner.new()
	var res: Dictionary = runner.run(editor.text)
	if not bool(res["ok"]):
		return false
	var want: Array = lesson.get("expected", [])
	var got: Array = res["output"]
	if got.size() != want.size():
		return false
	for i in want.size():
		if String(got[i]).strip_edges() != String(want[i]).strip_edges():
			return false
	return true

func do_submit() -> void:
	if editor == null:
		return
	if not ran_ok:
		do_run()
		if not ran_ok:
			return
	if not _check_pass():
		_show_toast("المخرجات مش مطابقة للمطلوب — راجع التمرين", false)
		return
	if passed:
		return
	passed = true
	if done_flags.size() > 1:
		done_flags[1] = true
	refresh()
	_show_toast("تم! الدرس اتحفظ في الـCV ✓", true)
	submitted.emit(true, int(lesson.get("reward", 0)), int(lesson.get("xp", 0)))

# ------------------------------------------------------------------ refresh
func refresh() -> void:
	var total := course.size()
	var done := 0
	for f in done_flags:
		if bool(f):
			done += 1
	var pct := 0.0 if total == 0 else float(done) / float(total)
	if ring != null:
		ring.pct = pct
		ring.queue_redraw()
	if ring_lbl != null:
		ring_lbl.text = str(int(round(pct * 100.0))) + "%"
	for i in course_rows.size():
		var row: Dictionary = course_rows[i]
		var is_done: bool = bool(done_flags[i]) if i < done_flags.size() else false
		var is_cur := (i == 1)
		var nl: Label = row["name"]
		var gl: Label = row["glyph"]
		if is_done:
			gl.text = "✓"
			gl.add_theme_color_override("font_color", C_GREEN)
			nl.add_theme_color_override("font_color", Color("#cfe6ff"))
		elif is_cur:
			gl.text = "▸"
			gl.add_theme_color_override("font_color", C_GOLD)
			nl.add_theme_color_override("font_color", C_GOLD)
		else:
			gl.text = "—"
			gl.add_theme_color_override("font_color", Color("#54657d"))
			nl.add_theme_color_override("font_color", Color("#6d7f96"))
	if mission_count != null:
		mission_count.text = "(1/1)" if passed else "(0/1)"

# ------------------------------------------------------------------ coloring
func _esc(s: String) -> String:
	return s.replace("[", "[lb]")

func _bb_numbered(src: String) -> String:
	var lines := src.split("\n")
	var out := ""
	for i in lines.size():
		out += "[color=#4a6079]" + str(i + 1) + "[/color]  " + _bb_line(String(lines[i])) + "\n"
	return out

func _bb(src: String) -> String:
	var out := ""
	for l in src.split("\n"):
		out += _bb_line(String(l)) + "\n"
	return out

func _is_digit(c: String) -> bool:
	return c >= "0" and c <= "9"

func _is_letter(c: String) -> bool:
	if c.unicode_at(0) >= 128:
		return true
	return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or c == "_"

func _bb_line(s: String) -> String:
	var out := ""
	var i := 0
	var n := s.length()
	while i < n:
		var c := s[i]
		if c == "#":
			out += "[color=#6b7f99]" + _esc(s.substr(i)) + "[/color]"
			break
		if c == "\"" or c == "'":
			var q := c
			var j := i + 1
			while j < n and s[j] != q:
				if s[j] == "\\":
					j += 1
				j += 1
			out += "[color=#7ee787]" + _esc(s.substr(i, mini(j, n - 1) - i + 1)) + "[/color]"
			i = j + 1
			continue
		if _is_digit(c):
			var k := i
			while k < n and (_is_digit(s[k]) or s[k] == "."):
				k += 1
			out += "[color=#ffb86b]" + s.substr(i, k - i) + "[/color]"
			i = k
			continue
		if _is_letter(c):
			var w := i
			while w < n and _is_letter(s[w]):
				w += 1
			var word := s.substr(i, w - i)
			if word in KEYWORDS:
				out += "[color=#79c0ff]" + word + "[/color]"
			elif word == "print":
				out += "[color=#d2a8ff]" + word + "[/color]"
			elif word == "f":
				out += "[color=#ffd43b]f[/color]"
			else:
				out += "[color=#e8f1ff]" + word + "[/color]"
			i = w
			continue
		out += _esc(c)
		i += 1
	return out
