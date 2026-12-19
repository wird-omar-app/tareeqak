extends SceneTree

func _init() -> void:
	var ps: PackedScene = load("res://assets/models/player.glb")
	if ps == null:
		print("LOAD FAILED")
		quit(1)
		return
	var n = ps.instantiate()
	print("root: ", n.name, " class=", n.get_class())
	for a in n.find_children("*", "AnimationPlayer", true, false):
		print("AnimationPlayer: ", a.name, " anims=", (a as AnimationPlayer).get_animation_list())
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mm := m as MeshInstance3D
		print("mesh ", mm.name, " parent=", mm.get_parent().name, " size=", mm.get_aabb().size)
	var sk: Array = n.find_children("*", "Skeleton3D", true, false)
	print("skeletons: ", sk.size())
	if sk.size() > 0:
		print("bones: ", (sk[0] as Skeleton3D).get_bone_count())
	n.free()
	quit(0)
