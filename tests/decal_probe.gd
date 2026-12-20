extends SceneTree
var m
var t := 0.0
var st := 0
func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if st == 0 and t > 1.5:
		m.autopilot = false
		m._dismiss_start(true)
		m._go_to("street")
		st = 1
	elif st == 1 and t > 2.8:
		for c in m.world.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			var mat: Material = mi.material_override
			if not (mat is StandardMaterial3D):
				continue
			var sm := mat as StandardMaterial3D
			var col := sm.albedo_color
			var lum := (col.r + col.g + col.b) / 3.0
			var ab: AABB = mi.get_aabb()
			var gp: Vector3 = mi.global_position
			if lum < 0.34 and gp.y < 0.2 and ab.size.y < 0.12 and maxf(ab.size.x, ab.size.z) > 1.2:
				print("DECAL pos=%s size=%s col=%s" % [str(gp.round()), str(ab.size.round()), col.to_html(false)])
		quit(0)
		return true
	return false
