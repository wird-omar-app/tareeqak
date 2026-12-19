extends Node

var frames := 0
var hidden_for_map: Array[MeshInstance3D] = []

func _ready() -> void:
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	add_child(main_scene.instantiate())

func _process(_delta: float) -> void:
	frames += 1
	if frames == 20:
		# شيل السقف
		for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			if n.position.y > 2.7 and n.position.y < 3.1:
				n.visible = false
				hidden_for_map.append(n)
		var c := Camera3D.new()
		c.fov = 62.0
		c.near = 0.05
		c.far = 100.0
		get_tree().root.add_child(c)
		c.global_position = Vector3(0.0, 9.4, 0.25)
		c.global_rotation = Vector3(-PI / 2.0, 0.0, 0.0)
		c.make_current()
	if frames == 30:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png("/downloads/shots/17-map.png")
		print("map shot saved")
		for n in hidden_for_map:
			n.visible = true
		# لقطة المكتب
		var d := Camera3D.new()
		d.fov = 65.0
		get_tree().root.add_child(d)
		d.look_at_from_position(Vector3(-1.15, 1.45, 1.05), Vector3(-3.0, 0.85, -0.1), Vector3.UP)
		d.make_current()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img2 := get_viewport().get_texture().get_image()
		img2.save_png("/downloads/shots/20-desk.png")
		print("desk shot saved")
		d.look_at_from_position(Vector3(2.0, 1.42, -0.4), Vector3(0.0, 0.52, 2.19), Vector3.UP)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/downloads/shots/29-sofa-v18.png")
		print("sofa shot saved")
		get_tree().quit()
