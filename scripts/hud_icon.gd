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
