extends SceneTree
var m
var t := 0.0
var st := 0
var vp: SubViewport
var jobs := [
	["res://assets/people/casual_2.glb", "/downloads/shots/portrait_player.png", 1.665],
	["res://assets/people/woman_formal.glb", "/downloads/shots/portrait_manager.png", 1.664],
]
func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	m = ps.instantiate()
	root.add_child(m)
	vp = SubViewport.new()
	vp.size = Vector2i(512, 512)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dfe7ef")
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, -38, 0)
	sun.light_energy = 1.25
	sun.light_color = Color("#fff4e6")
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, 150, 0)
	fill.light_energy = 0.45
	fill.light_color = Color("#dfe7ef")
	vp.add_child(fill)
func _process(delta: float) -> bool:
	t += delta
	if st >= jobs.size() * 2:
		print("DONE")
		return true
	var idx := st / 2
	var j: Array = jobs[idx]
	if st % 2 == 0:
		if t > 0.35:
			var node := (load(String(j[0])) as PackedScene).instantiate() as Node3D
			vp.add_child(node)
			m._blank_face(node)
			var y := float(j[2])
			var cam := Camera3D.new()
			cam.fov = 25.0
			vp.add_child(cam)
			cam.look_at_from_position(Vector3(0.0, y + 0.03, 0.97), Vector3(0.0, y - 0.02, 0.05), Vector3.UP)
			cam.current = true
			st += 1
			t = 0.0
	else:
		if t > 0.35:
			vp.get_texture().get_image().save_png(String(j[1]))
			print("saved ", j[1])
			for c in vp.get_children():
				if c is Node3D and not (c is DirectionalLight3D) and not (c is WorldEnvironment):
					c.queue_free()
			st += 1
			t = 0.0
	return false
