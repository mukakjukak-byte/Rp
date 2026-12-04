extends SceneTree
func _init():
	var out := OS.get_cmdline_user_args()[0]
	var root: Node = load("res://assets/models/characters/man.glb").instantiate()
	var info := {}
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
			var arr := mi.mesh.surface_get_arrays(s)
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var mn := Vector2(1e9, 1e9); var mx := Vector2(-1e9, -1e9)
			for u in uv:
				mn = mn.min(u); mx = mx.max(u)
			var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var vc: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var tex := mat.albedo_texture
			var sz := Vector2i.ZERO
			if tex:
				var img := tex.get_image()
				if img.is_compressed(): img.decompress()
				sz = img.get_size()
				img.save_png(out + "/" + mat.resource_name + ".png")
			info[mat.resource_name] = {"node": String(mi.name), "uvmin": [mn.x, mn.y], "uvmax": [mx.x, mx.y], "tex": [sz.x, sz.y],
				"verts": vc, "bones_per_vert": w.size() / maxi(vc, 1), "xf": str(mi.transform), "color": str(mat.albedo_color),
				"transp": mat.transparency, "fmt": mi.mesh.surface_get_format(s)}
	var f := FileAccess.open(out + "/info.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(info, "  "))
	quit()
