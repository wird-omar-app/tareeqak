extends SceneTree
var m
var t := 0.0
var st := 0
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
func _probe(name: String, p: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.15
	q.shape = sp
	q.transform = Transform3D(Basis(), p)
	q.collide_with_bodies = true
	var hits: Array = space.intersect_shape(q, 8)
	print("PROBE %s hits=%d" % [name, hits.size()])
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.0:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 3.5:
		m._go_to("home")
		st = 2
	elif st == 2 and t > 6.5:
		var bodies := 0
		for c in m.world.get_children():
			if c is StaticBody3D:
				bodies += 1
		print("HOME StaticBody3D=%d" % bodies)
		_probe("bed", Vector3(-2.4, 0.4, -2.15))
		_probe("desk", Vector3(-2.95, 0.4, 0.15))
		_probe("wardrobe", Vector3(3.15, 1.0, 0.55))
		_probe("sofa", Vector3(0.0, 0.35, 2.10))
		_probe("table", Vector3(-1.30, 0.25, 1.35))
		_probe("nightstand", Vector3(-3.05, 0.30, -0.95))
		_probe("spawn", Vector3(0.6, 0.9, 0.35))
		_probe("free_floor", Vector3(1.8, 0.9, -1.5))
		print("DONE")
		return true
	return false
