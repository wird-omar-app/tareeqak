extends SceneTree
var m
func _initialize() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()
func _run() -> void:
	for i in 40: await process_frame
	m._dismiss_start(true)
	m._go_to("street")
	for i in 20: await process_frame
	if m.apt_building == null:
		print("APT=null"); quit(0); return
	var a: Node3D = m.apt_building
	var mn := Vector3(1e9,1e9,1e9); var mx := -mn
	for mi in a.find_children("*","MeshInstance3D",true,false):
		var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		mn = mn.min(ab.position); mx = mx.max(ab.end)
	print("APT_BOUNDS min=", mn, " max=", mx)
	print("APT_POS=", a.global_position)
	quit(0)
