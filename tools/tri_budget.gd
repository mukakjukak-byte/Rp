extends SceneTree
## Сколько треугольников даёт каждая группа и каждая модель города (scenes/city/city.tscn).
func _init():
	var city: Node = load("res://scenes/city/city.tscn").instantiate()
	var per_key := {}
	var per_group := {}
	var cache := {}
	for g in city.get_children():
		for inst in g.get_children():
			var k: String = inst.scene_file_path.get_file().get_basename()
			if not cache.has(k):
				var n := 0
				for m in inst.find_children("*", "MeshInstance3D", true, false):
					var mesh: Mesh = (m as MeshInstance3D).mesh
					if mesh == null: continue
					for s in mesh.get_surface_count():
						var a := mesh.surface_get_arrays(s)
						n += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
				cache[k] = n
			per_key[k] = per_key.get(k, 0) + cache[k]
			per_group[g.name] = per_group.get(g.name, 0) + cache[k]
	print("GROUPS ", per_group)
	var ks := per_key.keys()
	ks.sort_custom(func(a, b): return per_key[a] > per_key[b])
	for k in ks.slice(0, 25):
		print("%-34s %7d  (x1 = %d)" % [k, per_key[k], cache[k]])
	quit()
