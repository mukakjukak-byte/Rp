extends SceneTree
## Список деталей пака (как их видит Godot): путь, габариты, треугольники.
## godot --headless -s tools/kit_list.gd -- res://...glb [глубина]
func _init():
	var args := OS.get_cmdline_user_args()
	var root: Node3D = (load(args[0]) as PackedScene).instantiate()
	var rn := root.find_child("RootNode", true, false)
	if rn == null:
		rn = root.find_child("GLTF_SceneRootNode", true, false)
	_walk(root, rn, "", int(args[1]) if args.size() > 1 else 1)
	root.free()
	quit()

func _walk(root: Node, n: Node, prefix: String, depth: int) -> void:
	for c in n.get_children():
		var ab := AABB(); var first := true; var tris := 0
		for m in c.find_children("*", "MeshInstance3D", true, false):
			var t := Transform3D.IDENTITY
			var cur: Node = m
			while cur != root:
				if cur is Node3D: t = (cur as Node3D).transform * t
				cur = cur.get_parent()
			var mesh: Mesh = (m as MeshInstance3D).mesh
			if mesh == null: continue
			var a: AABB = t * mesh.get_aabb()
			ab = a if first else ab.merge(a)
			first = false
			for s in mesh.get_surface_count():
				var arr := mesh.surface_get_arrays(s)
				tris += (arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size()) / 3
		if c is MeshInstance3D and c.get_child_count() == 0 and first:
			pass
		print("%s%s\tsize=(%.2f,%.2f,%.2f)\tc=(%.1f,%.1f)\ttris=%d" % [prefix, c.name, ab.size.x, ab.size.y, ab.size.z, ab.get_center().x, ab.get_center().z, tris])
		if depth > 1:
			_walk(root, c, prefix + str(c.name) + "/", depth - 1)
