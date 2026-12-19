extends SceneTree
# كادر شاشة البداية بعد توضيح أرقام السوق
var m
var t := 0.0
func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if t > 2.2:
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/start_sal_land.png")
		print("shot start_sal")
		quit(0)
		return true
	return false
