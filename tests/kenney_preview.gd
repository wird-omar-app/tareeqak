extends SceneTree
# معاينة موديلات Kenney (CC0) على مقاس الشارع قبل الدمج
var cam: Camera3D

func _initialize() -> void:
	var root3 := Node3D.new()
	root.add_child(root3)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#9fc6e8")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#cfe2f2")
	e.ambient_light_energy = 0.9
	env.environment = e
	root3.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 38, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	root3.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#c8bda6")
	ground.material_override = gm
	root3.add_child(ground)

	var names := ["building-a", "building-b", "building-c", "building-d", "building-e", "building-f"]
	var x := -13.0
	for n in names:
		var ps: PackedScene = load("res://assets/city/%s.glb" % n)
		if ps == null:
			print("MISSING ", n)
			continue
		var inst := ps.instantiate()
		root3.add_child(inst)
		inst.position = Vector3(x, 0.0, -6.0)
		inst.scale = Vector3(8.5, 8.5, 8.5)
		var aabb: AABB = _aabb(inst)
		aabb.size *= 8.5
		print("%s  size=%.2f x %.2f x %.2f" % [n, aabb.size.x, aabb.size.y, aabb.size.z])
		x += maxf(aabb.size.x, 2.4) + 0.6
	# أثاث الشارع قدام المباني
	var props := [["light-curved", -9.0], ["detail-bench", -6.0], ["dumpster", -3.0], ["road-sign-stop", 0.0], ["traffic-light", 2.5]]
	for p in props:
		var ps2: PackedScene = load("res://assets/city/%s.glb" % p[0])
		if ps2 == null:
			continue
		var it := ps2.instantiate()
		root3.add_child(it)
		it.position = Vector3(float(p[1]) * 2.2, 0.0, 2.0)
		it.scale = Vector3(2.2, 2.2, 2.2)

	cam = Camera3D.new()
	cam.position = Vector3(-6.0, 4.0, 26.0)
	cam.fov = 62.0
	root3.add_child(cam)
	cam.look_at(Vector3(-6.0, 6.0, -6.0), Vector3.UP)
	cam.current = true

func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		var bb: AABB = mi.global_transform * mi.mesh.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out

func _process(delta: float) -> bool:
	if Engine.get_process_frames() > 8:
		root.get_viewport().get_texture().get_image().save_png("/downloads/shots/kenney_preview.png")
		print("saved")
		return true
	return false
