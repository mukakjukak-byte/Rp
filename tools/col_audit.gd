extends SceneTree
## Проверка коллизий: для каждого объекта города (кроме мелочей) — есть ли твёрдое тело в его середине.

func _init() -> void:
	var src: Node3D = load("res://scenes/city/city.tscn").instantiate()
	var city: Node3D = load("res://scenes/city/city_baked.scn").instantiate()
	root.add_child(city)
	await physics_frame
	await physics_frame
	var space := city.get_world_3d().direct_space_state
	var miss := {}
	var total := {}
	for g in src.get_children():
		for inst in g.get_children():
			if not inst is Node3D:
				continue
			var key := String(g.name)
			total[key] = total.get(key, 0) + 1
			var p: Vector3 = (inst as Node3D).position + Vector3(0, 1.0, 0)
			var q := PhysicsShapeQueryParameters3D.new()
			var sh := SphereShape3D.new()
			sh.radius = 0.6
			q.shape = sh
			q.transform = Transform3D(Basis(), p)
			if space.intersect_shape(q, 1).is_empty():
				miss[key] = miss.get(key, 0) + 1
				if key == "Buildings" or key == "Vehicles":
					var f := String(inst.scene_file_path.get_file())
					miss[key + ":" + f] = miss.get(key + ":" + f, 0) + 1
	for k in total:
		print("%s: %d из %d без коллизии" % [k, miss.get(k, 0), total[k]])
	for k in miss:
		if ":" in k:
			print("  ", k, " ", miss[k])
	quit()
