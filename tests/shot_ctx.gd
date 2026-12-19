extends SceneTree
var m
var t := 0.0
var stage := 0

func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _place(target: Vector3, name: String) -> void:
	m.player.global_position = target + Vector3(0, 0.86, 1.5)
	m.player.rotation.y = 0.0
	m.player.velocity = Vector3.ZERO

func _process(delta: float) -> bool:
	t += delta
	if stage == 0 and t > 0.5:
		stage = 1
		m.autopilot = true
		m._dismiss_start(true)
		_place(Vector3(-2.4, 0.6, -2.15), "bed")
	if stage == 1 and t > 1.4:
		stage = 2
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/c1-sleep.png")
		print("shot sleep target=", m.near_target)
		_place(Vector3(-1.5, 0.75, 2.30), "couch")
	if stage == 2 and t > 2.2:
		stage = 3
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/c2-sit.png")
		print("shot sit target=", m.near_target)
		m._go_to("street")
	if stage == 3 and t > 3.6:
		stage = 4
		_place(Vector3(14.0, 1.0, -2.6), "dealer")
	if stage == 4 and t > 4.4:
		stage = 5
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/c3-dealer.png")
		print("shot dealer target=", m.near_target)
		return true
	return false
