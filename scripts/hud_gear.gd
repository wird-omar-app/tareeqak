extends Control
# ترس الإعدادات: حلقة + ٨ سنانة + خرم في النص

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var s := minf(size.x, size.y)
	var tint := Color(1, 1, 1, 0.92)
	var r_out := s * 0.30
	var r_in := s * 0.13
	# سنانة الترس
	for i in 8:
		var a := TAU * float(i) / 8.0
		draw_set_transform(c, a, Vector2.ONE)
		draw_rect(Rect2(Vector2(-s * 0.055, -s * 0.40), Vector2(s * 0.11, s * 0.13)), tint)
	draw_set_transform(c, 0.0, Vector2.ONE)
	# الحلقة
	draw_arc(Vector2.ZERO, r_out, 0.0, TAU, 32, tint, s * 0.14, true)
	# الخرم
	draw_circle(Vector2.ZERO, r_in * 0.85, Color(0.10, 0.14, 0.24, 1.0))
