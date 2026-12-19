extends SceneTree
var t := 0.0
var m
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if t > 1.4:
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/s-start-icon.png")
		print("shot start")
		return true
	return false
