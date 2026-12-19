extends Control
# شاشة الراتب — كشف راتب الشهر: الشركة، المسمى، الصافي، التفصيل، يوم القبض.
# بتتبني من بيانات اللعبة (stats) وبتتظبط لوحدها على العرض والطول.

signal closed
signal claimed

const C_TXT := Color("#e8f1ff")
const C_DIM := Color("#93a9c7")
const C_GOLD := Color("#ffc940")
const C_GREEN := Color("#2fd36a")
const C_RED := Color("#ff7b7b")
const C_EDGE := Color("#3f9be0")

const MARK := "res://assets/brand/technova_mark_white.png"

var font_r: Font
var font_b: Font
var font_m: Font
var data: Dictionary = {}
var vw := 1280.0
var vh := 720.0
var portrait := false
var card_pos := Vector2.ZERO
var card_size := Vector2.ZERO
var claim_btn: Button
var status_lbl: Label

func build(d: Dictionary, fr: Font, fb: Font, fm: Font) -> void:
	data = d
	font_r = fr
	font_b = fb
	font_m = fm
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	_compute()

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.09, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var card := Panel.new()
	var sb := _style(Color("#0b1a2c"), 22, C_EDGE, 2)
	sb.shadow_color = Color(0.25, 0.6, 0.9, 0.30)
	sb.shadow_size = 20
	card.add_theme_stylebox_override("panel", sb)
	card.position = card_pos
	card.size = card_size
	add_child(card)

	# شريط علوي
	var head := Panel.new()
	head.add_theme_stylebox_override("panel", _style(Color("#12304f"), 20, Color(0, 0, 0, 0), 0))
	head.position = Vector2(2, 2)
	head.size = Vector2(card_size.x - 4, 96)
	card.add_child(head)

	var logo := TextureRect.new()
	var tex: Texture2D = load(MARK)
	if tex != null:
		logo.texture = tex
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(18, 18)
	logo.size = Vector2(62, 62)
	head.add_child(logo)

	var lx := card_size.x - 24 - 320
	_lbl(head, "كشف الراتب", font_b, 30, C_GOLD, Vector2(lx, 12), Vector2(320, 40))
	_lbl(head, String(data.get("company", "")), font_b, 16, C_TXT, Vector2(lx, 52), Vector2(320, 22))
	_lbl(head, String(data.get("month", "")), font_r, 14, C_DIM, Vector2(lx, 74), Vector2(320, 18))

	# الصافي
	var y := 112.0
	_lbl(card, "صافي الراتب الشهري", font_r, 16, C_DIM, Vector2(card_size.x - 24 - 320, y), Vector2(320, 24))
	_lbl(card, String(data.get("salary", "")), font_b, 52, Color("#ffffff"), Vector2(card_size.x - 24 - 320, y + 22), Vector2(320, 66))
	_lbl(card, String(data.get("title", "")), font_b, 15, C_GREEN, Vector2(24, y + 30), Vector2(300, 24), true, HORIZONTAL_ALIGNMENT_LEFT)

	# خط فاصل
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.10)
	sep.position = Vector2(24, y + 100)
	sep.size = Vector2(card_size.x - 48, 1)
	card.add_child(sep)

	# التفصيل
	var rows: Array = data.get("rows", [])
	var ry := y + 116.0
	for r in rows:
		var rd: Dictionary = r
		var col: Color = rd.get("col", C_TXT)
		_lbl(card, String(rd.get("label", "")), font_r, 17, C_DIM, Vector2(card_size.x - 24 - 340, ry), Vector2(340, 26))
		_lbl(card, String(rd.get("value", "")), font_b, 18, col, Vector2(24, ry), Vector2(300, 26), true, HORIZONTAL_ALIGNMENT_LEFT)
		ry += 40.0

	# شريط الحالة (يوم القبض)
	var strip := Panel.new()
	strip.add_theme_stylebox_override("panel", _style(Color("#12283f"), 12, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.45), 1))
	strip.position = Vector2(24, ry + 12)
	strip.size = Vector2(card_size.x - 48, 46)
	card.add_child(strip)
	status_lbl = _lbl(strip, String(data.get("status", "")), font_b, 16, C_GOLD, Vector2(14, 10), Vector2(card_size.x - 76, 26))
	ry += 74.0

	# أزرار
	var bw := 220.0
	var bh := 52.0
	var by := card_size.y - bh - 24
	claim_btn = _btn(card, String(data.get("claim_label", "استلم الراتب")), Vector2(card_size.x - 24 - bw, by), Vector2(bw, bh), C_GOLD, Color("#ffe08a"), 20, true)
	claim_btn.disabled = not bool(data.get("can_claim", false))
	if claim_btn.disabled:
		claim_btn.add_theme_stylebox_override("disabled", _style(Color("#3a3f4a"), 12, Color("#5a616e"), 1))
		claim_btn.add_theme_color_override("font_disabled_color", Color("#9aa4b2"))
	claim_btn.pressed.connect(_on_claim)

	var close_btn := _btn(card, "إغلاق", Vector2(24, by), Vector2(bw, bh), Color("#1b3350"), C_EDGE, 19, false)
	close_btn.pressed.connect(func():
		closed.emit())

func _compute() -> void:
	var vs := get_viewport_rect().size
	vw = maxf(vs.x, 320.0)
	vh = maxf(vs.y, 480.0)
	portrait = vh > vw * 1.15
	if portrait:
		card_size = Vector2(vw - 28.0, minf(vh - 120.0, 600.0))
		card_pos = Vector2(14, (vh - card_size.y) * 0.5)
	else:
		card_size = Vector2(minf(880.0, vw - 80.0), minf(560.0, vh - 90.0))
		card_pos = Vector2((vw - card_size.x) * 0.5, (vh - card_size.y) * 0.5)

func _on_claim() -> void:
	if claim_btn != null:
		claim_btn.disabled = true
	claimed.emit()

func set_status(txt: String, can_claim: bool) -> void:
	if status_lbl != null:
		status_lbl.text = txt
	if claim_btn != null:
		claim_btn.disabled = not can_claim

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
