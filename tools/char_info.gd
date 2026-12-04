extends SceneTree
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	var inst: Node3D = load("res://assets/models/characters/man.glb").instantiate()
	root.add_child(inst)
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	print("skeleton path ", inst.get_path_to(sk), " global ", sk.global_transform)
	var ab := AABB(); var f := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = m.global_transform * m.get_aabb()
		print(m.name, " ", m.get_aabb().size, " skin:", m.skin != null, " surf:", m.mesh.get_surface_count(), " mat:", m.mesh.surface_get_material(0).resource_name if m.mesh.surface_get_material(0) else "")
		if f: ab = a; f = false
		else: ab = ab.merge(a)
	print("AABB ", ab)
	for n in ["CC_Base_Hip_02","CC_Base_Pelvis_03","CC_Base_L_Thigh_04","CC_Base_L_Calf_05","CC_Base_L_Foot_06","CC_Base_Waist_033","CC_Base_Spine01_034","CC_Base_Head_038","CC_Base_L_Upperarm_050","CC_Base_L_Forearm_051","CC_Base_L_Hand_055","CC_Base_R_Upperarm_078"]:
		var i := sk.find_bone(n)
		var g := sk.global_transform * sk.get_bone_global_rest(i)
		print(n, " i=", i, " world_pos=", g.origin.snapped(Vector3.ONE*0.01))
	quit()
