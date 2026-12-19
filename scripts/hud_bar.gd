extends Control
# شريط أنيق بتدرّج لوني بدل الـProgressBar المسطّح

var ratio := 1.0
var col_a := Color("#e26060")
var col_b := Color("#f08a8a")
var bg_col := Color(1, 1, 1, 0.24)

func setup(a: Color, b: Color) -> void:
	col_a = a
	col_b = b
	queue_redraw()

func set_ratio(v: float) -> void:
	ratio = clampf(v, 0.0, 1.0)
	queue_redraw()

func _draw() -> void:
	var h := size.y
	var r := h * 0.5
	draw_circle(Vector2(r, r), r, bg_col)
	draw_circle(Vector2(size.x - r, r), r, bg_col)
	draw_rect(Rect2(r, 0, maxf(0.0, size.x - h), h), bg_col)
	if ratio <= 0.001:
		return
	var w := maxf(h, size.x * ratio)
	var slices := 18
	for i in slices:
		var t0 := float(i) / float(slices)
		var t1 := float(i + 1) / float(slices)
		var c := col_a.lerp(col_b, (t0 + t1) * 0.5)
		draw_rect(Rect2(w * t0, 0, w * (t1 - t0) + 0.6, h), c)
	draw_circle(Vector2(r, r), r, col_a)
	draw_circle(Vector2(w - r, r), r, col_b)
