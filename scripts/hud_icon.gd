extends Control
# أيقونات مرسومة بالكود (مفيش خط أيقونات في المشروع)

var kind := "health"
var tint := Color("#e26060")

func setup(k: String, c: Color) -> void:
	kind = k
	tint = c
	queue_redraw()

func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := Vector2(size.x * 0.5, size.y * 0.5)
	var dark := Color(0.07, 0.13, 0.17)
	match kind:
		"health":
			var r := s * 0.21
			draw_circle(c + Vector2(-r * 0.82, -r * 0.55), r, tint)
			draw_circle(c + Vector2(r * 0.82, -r * 0.55), r, tint)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 1.72, -r * 0.20),
				c + Vector2(r * 1.72, -r * 0.20),
				c + Vector2(0, s * 0.44)]), tint)
		"energy":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(s * 0.08, -s * 0.46),
				c + Vector2(-s * 0.26, s * 0.06),
				c + Vector2(-s * 0.02, s * 0.06),
				c + Vector2(-s * 0.08, s * 0.46),
				c + Vector2(s * 0.28, -s * 0.06),
				c + Vector2(s * 0.02, -s * 0.06)]), tint)
		"mood":
			draw_circle(c, s * 0.42, tint)
			draw_circle(c + Vector2(-s * 0.15, -s * 0.11), s * 0.055, dark)
			draw_circle(c + Vector2(s * 0.15, -s * 0.11), s * 0.055, dark)
			draw_arc(c + Vector2(0, s * 0.02), s * 0.21, deg_to_rad(22), deg_to_rad(158), 16, dark, maxf(1.6, s * 0.07))
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var ang := -PI / 2.0 + float(i) * PI / 5.0
				var rr := s * (0.46 if i % 2 == 0 else 0.19)
				pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
			draw_colored_polygon(pts, tint)
		"quest":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -s * 0.46),
				c + Vector2(s * 0.42, 0),
				c + Vector2(0, s * 0.46),
				c + Vector2(-s * 0.42, 0)]), tint)
		"money":
			draw_circle(c, s * 0.44, tint)
			draw_circle(c, s * 0.29, tint.darkened(0.28))
			draw_circle(c, s * 0.13, tint)
		"task":
			draw_rect(Rect2(c + Vector2(-s * 0.30, -s * 0.36), Vector2(s * 0.60, s * 0.78)), tint, false, maxf(1.5, s * 0.07))
			draw_rect(Rect2(c + Vector2(-s * 0.14, -s * 0.45), Vector2(s * 0.28, s * 0.15)), tint)
			for k in 3:
				draw_line(c + Vector2(-s * 0.17, -s * 0.10 + k * s * 0.18), c + Vector2(s * 0.17, -s * 0.10 + k * s * 0.18), tint, maxf(1.2, s * 0.055))
		"code":
			draw_polyline(PackedVector2Array([c + Vector2(-s * 0.14, -s * 0.26), c + Vector2(-s * 0.38, 0), c + Vector2(-s * 0.14, s * 0.26)]), tint, maxf(1.6, s * 0.075))
			draw_polyline(PackedVector2Array([c + Vector2(s * 0.14, -s * 0.26), c + Vector2(s * 0.38, 0), c + Vector2(s * 0.14, s * 0.26)]), tint, maxf(1.6, s * 0.075))
			draw_line(c + Vector2(s * 0.06, -s * 0.34), c + Vector2(-s * 0.06, s * 0.34), tint, maxf(1.4, s * 0.06))
		"runner":
			# شخص بيجري: راس + جسم مايل + رجلين متفرقة + دراع
			var hd := s * 0.13
			draw_circle(c + Vector2(s * 0.10, -s * 0.30), hd, tint)
			draw_line(c + Vector2(s * 0.06, -s * 0.16), c + Vector2(-s * 0.06, s * 0.06), tint, s * 0.11)
			draw_line(c + Vector2(-s * 0.06, s * 0.06), c + Vector2(-s * 0.24, s * 0.30), tint, s * 0.09)
			draw_line(c + Vector2(-s * 0.06, s * 0.06), c + Vector2(s * 0.16, s * 0.26), tint, s * 0.09)
			draw_line(c + Vector2(s * 0.04, -s * 0.08), c + Vector2(s * 0.26, -s * 0.20), tint, s * 0.08)
			draw_line(c + Vector2(s * 0.04, -s * 0.08), c + Vector2(-s * 0.22, -s * 0.14), tint, s * 0.08)
		"run":
			draw_circle(c, s * 0.44, tint)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.13, -s * 0.24),
				c + Vector2(s * 0.26, 0),
				c + Vector2(-s * 0.13, s * 0.24)]), dark)
		"clock":
			draw_arc(c, s * 0.38, 0.0, TAU, 36, tint, maxf(1.6, s * 0.08))
			draw_line(c, c + Vector2(0, -s * 0.24), tint, maxf(1.6, s * 0.08))
			draw_line(c, c + Vector2(s * 0.20, s * 0.05), tint, maxf(1.6, s * 0.08))
		"check":
			draw_arc(c, s * 0.40, 0.0, TAU, 36, tint, maxf(1.8, s * 0.09))
			draw_polyline(PackedVector2Array([c + Vector2(-s * 0.20, s * 0.02), c + Vector2(-s * 0.04, s * 0.18), c + Vector2(s * 0.22, -s * 0.18)]), tint, maxf(1.8, s * 0.09))
		"calendar":
			draw_rect(Rect2(c + Vector2(-s * 0.34, -s * 0.30), Vector2(s * 0.68, s * 0.66)), tint, false, maxf(1.5, s * 0.07))
			draw_rect(Rect2(c + Vector2(-s * 0.34, -s * 0.30), Vector2(s * 0.68, s * 0.18)), tint)
			for k in 3:
				draw_circle(c + Vector2(-s * 0.18 + k * s * 0.18, s * 0.16), s * 0.045, tint)
		"bag":
			draw_rect(Rect2(c + Vector2(-s * 0.34, -s * 0.16), Vector2(s * 0.68, s * 0.52)), tint, false, maxf(1.5, s * 0.07))
			draw_arc(c + Vector2(0, -s * 0.16), s * 0.18, PI, TAU, 18, tint, maxf(1.5, s * 0.07))
			draw_line(c + Vector2(-s * 0.10, -s * 0.16), c + Vector2(-s * 0.10, s * 0.36), tint, maxf(1.2, s * 0.05))
			draw_line(c + Vector2(s * 0.10, -s * 0.16), c + Vector2(s * 0.10, s * 0.36), tint, maxf(1.2, s * 0.05))
		"laptop":
			draw_rect(Rect2(c + Vector2(-s * 0.32, -s * 0.32), Vector2(s * 0.64, s * 0.42)), tint, false, maxf(1.5, s * 0.07))
			draw_line(c + Vector2(-s * 0.44, s * 0.22), c + Vector2(s * 0.44, s * 0.22), tint, maxf(1.8, s * 0.09))
		"book":
			draw_rect(Rect2(c + Vector2(-s * 0.34, -s * 0.30), Vector2(s * 0.30, s * 0.62)), tint, false, maxf(1.5, s * 0.07))
			draw_rect(Rect2(c + Vector2(s * 0.04, -s * 0.30), Vector2(s * 0.30, s * 0.62)), tint, false, maxf(1.5, s * 0.07))
		"bed":
			draw_rect(Rect2(c + Vector2(-s * 0.42, -s * 0.02), Vector2(s * 0.84, s * 0.26)), tint)
			draw_rect(Rect2(c + Vector2(-s * 0.42, -s * 0.26), Vector2(s * 0.26, s * 0.22)), tint)
			draw_line(c + Vector2(-s * 0.42, s * 0.24), c + Vector2(-s * 0.42, s * 0.42), tint, maxf(1.5, s * 0.07))
			draw_line(c + Vector2(s * 0.42, s * 0.24), c + Vector2(s * 0.42, s * 0.42), tint, maxf(1.5, s * 0.07))
		"trophy":
			draw_rect(Rect2(c + Vector2(-s * 0.20, -s * 0.42), Vector2(s * 0.40, s * 0.34)), tint)
			draw_arc(c + Vector2(0, -s * 0.20), s * 0.22, 0.0, PI, 16, tint, maxf(1.5, s * 0.07))
			draw_rect(Rect2(c + Vector2(-s * 0.06, -s * 0.06), Vector2(s * 0.12, s * 0.22)), tint)
			draw_rect(Rect2(c + Vector2(-s * 0.22, s * 0.16), Vector2(s * 0.44, s * 0.12)), tint)
		"sit":
			draw_circle(c + Vector2(-s * 0.06, -s * 0.30), s * 0.13, tint)
			draw_line(c + Vector2(-s * 0.06, -s * 0.16), c + Vector2(-s * 0.06, s * 0.10), tint, maxf(1.8, s * 0.10))
			draw_line(c + Vector2(-s * 0.06, s * 0.10), c + Vector2(s * 0.24, s * 0.10), tint, maxf(1.8, s * 0.10))
			draw_line(c + Vector2(s * 0.24, s * 0.10), c + Vector2(s * 0.24, s * 0.40), tint, maxf(1.8, s * 0.10))
			draw_line(c + Vector2(-s * 0.06, s * 0.10), c + Vector2(-s * 0.06, s * 0.40), tint, maxf(1.8, s * 0.10))
		"eat":
			draw_arc(c + Vector2(0, s * 0.10), s * 0.30, 0.0, PI, 22, tint, maxf(1.6, s * 0.08))
			draw_line(c + Vector2(-s * 0.30, s * 0.10), c + Vector2(s * 0.30, s * 0.10), tint, maxf(1.6, s * 0.08))
			draw_line(c + Vector2(s * 0.34, -s * 0.34), c + Vector2(s * 0.34, s * 0.10), tint, maxf(1.4, s * 0.07))
			draw_line(c + Vector2(-s * 0.36, -s * 0.34), c + Vector2(-s * 0.36, s * 0.10), tint, maxf(1.4, s * 0.07))
		"drink":
			draw_rect(Rect2(c + Vector2(-s * 0.20, -s * 0.20), Vector2(s * 0.40, s * 0.54)), tint, false, maxf(1.6, s * 0.08))
			draw_line(c + Vector2(s * 0.06, -s * 0.20), c + Vector2(s * 0.24, -s * 0.42), tint, maxf(1.4, s * 0.07))
		"talk":
			draw_rect(Rect2(c + Vector2(-s * 0.40, -s * 0.34), Vector2(s * 0.52, s * 0.36)), tint, false, maxf(1.5, s * 0.07))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.24, s * 0.02), c + Vector2(-s * 0.24, s * 0.20), c + Vector2(-s * 0.06, s * 0.02)]), tint)
			draw_rect(Rect2(c + Vector2(-s * 0.02, -s * 0.06), Vector2(s * 0.40, s * 0.30)), tint, false, maxf(1.5, s * 0.07))
		"door":
			draw_rect(Rect2(c + Vector2(-s * 0.26, -s * 0.40), Vector2(s * 0.52, s * 0.80)), tint, false, maxf(1.6, s * 0.08))
			draw_circle(c + Vector2(s * 0.14, s * 0.02), s * 0.055, tint)
		"car":
			draw_rect(Rect2(c + Vector2(-s * 0.40, -s * 0.06), Vector2(s * 0.80, s * 0.24)), tint)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.24, -s * 0.06), c + Vector2(-s * 0.14, -s * 0.28), c + Vector2(s * 0.16, -s * 0.28), c + Vector2(s * 0.26, -s * 0.06)]), tint)
			draw_circle(c + Vector2(-s * 0.22, s * 0.22), s * 0.10, tint)
			draw_circle(c + Vector2(s * 0.22, s * 0.22), s * 0.10, tint)
		"bus":
			draw_rect(Rect2(c + Vector2(-s * 0.36, -s * 0.34), Vector2(s * 0.72, s * 0.58)), tint, false, maxf(1.6, s * 0.08))
			draw_line(c + Vector2(-s * 0.36, -s * 0.04), c + Vector2(s * 0.36, -s * 0.04), tint, maxf(1.4, s * 0.07))
			draw_circle(c + Vector2(-s * 0.20, s * 0.30), s * 0.07, tint)
			draw_circle(c + Vector2(s * 0.20, s * 0.30), s * 0.07, tint)
		"fuel":
			draw_rect(Rect2(c + Vector2(-s * 0.30, -s * 0.36), Vector2(s * 0.44, s * 0.72)), tint, false, maxf(1.6, s * 0.08))
			draw_arc(c + Vector2(s * 0.16, -s * 0.02), s * 0.18, -PI * 0.5, PI * 0.5, 14, tint, maxf(1.5, s * 0.07))
			draw_line(c + Vector2(s * 0.16, s * 0.16), c + Vector2(s * 0.16, s * 0.34), tint, maxf(1.5, s * 0.07))
		"hand":
			draw_arc(c, s * 0.40, 0.0, TAU, 30, tint, maxf(1.6, s * 0.08))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.10, -s * 0.26), c + Vector2(s * 0.24, 0), c + Vector2(-s * 0.10, s * 0.26)]), tint)
