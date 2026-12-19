extends SceneTree
var m
var t := 0.0
var started := false
var stage := 0

func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)

func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/downloads/shots/" + n)
	print("shot ", n)

func _process(delta: float) -> bool:
	t += delta
	if not started and t > 0.4:
		started = true
		m.autopilot = true
		m._dismiss_start(true)
	if started and stage == 0 and t > 1.6:
		stage = 1
		_shot("h1-hud.png")
		m.task_index = 0
		m._open_work()
	if started and stage == 1 and t > 2.6:
		stage = 2
		_shot("m1-wrap.png")
		m.work_layer.queue_free()
		m.work_layer = null
		m.task_index = 1
		m._open_work()
	if started and stage == 2 and t > 3.6:
		stage = 3
		_shot("m2-wrap.png")
		return true
	return false
