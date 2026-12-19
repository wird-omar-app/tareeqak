extends SceneTree
var m
var t := 0.0
var done := false
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
func _process(delta: float) -> bool:
	t += delta
	if t > 1.0 and not done:
		done = true
		for node in m.world.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			var nm := String(mi.name)
			if mi.mesh == null: continue
			var names := []
			for si in mi.mesh.get_surface_count():
				var mm = mi.mesh.surface_get_material(si)
				names.append(String(mm.resource_name) if mm else "-")
			print("MESH ", nm, " parent=", mi.get_parent().name, " surfaces=", names)
		print("DONE")
		return true
	return false
