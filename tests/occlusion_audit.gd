extends SceneTree
# جرد التغطية: لكل يافطة، بنبصّ عليها من ٣ زوايا كاميرا شائعة (خلف اللاعب، ارتفاع ١٫٦)
# وبنشوف هل في جسم تاني بيقطع خط النظر قبلها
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
		_audit()
		quit(0)
		return true
	return false
func _audit() -> void:
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var bad := 0
	var total := 0
	for n in m.world.find_children("*", "Label3D", true, false):
		var l := n as Label3D
		if l.text.strip_edges() == "":
			continue
		total += 1
		var p: Vector3 = l.global_position
		var view_z: float = p.z - 7.0 if p.z > 0.0 else p.z + 7.0
		var hits := []
		for dx in [-5.0, 0.0, 5.0]:
			var from := Vector3(p.x + dx, 1.6, view_z)
			var to := p + Vector3(0, 0, 0.35 * signf(p.z))
			var q := PhysicsRayQueryParameters3D.create(from, to)
			var hit: Dictionary = space.intersect_ray(q)
			if hit.is_empty():
				continue
			var hp: Vector3 = hit["position"]
			# بنهمل حيطة اليافطة نفسها (أقل من 1.2م) والعربيات البعيدة (أكتر من 4م)
			var dsign: float = hp.distance_to(p)
			if dsign > 1.2 and dsign < 4.0 and from.distance_to(hp) < from.distance_to(to) - 0.5:
				hits.append("%.1f_من_اليافطة @%s" % [dsign, str(hp.round())])
		if hits.size() > 0:
			bad += 1
			print("OCCLUDED «%s» pos=%s <- %s" % [l.text, str(p.round()), ", ".join(hits)])
	print("OCCLUSION total=%d blocked=%d" % [total, bad])
