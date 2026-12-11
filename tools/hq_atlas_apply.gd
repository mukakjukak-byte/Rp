extends SceneTree
## Второй шаг tools/hq_atlas.gd (после импорта атласа): UV зданий -> клетки атласа, общий материал.
const ATLAS := "res://assets/textures/hq_atlas.png"
const MAT := "res://assets/parts/materials/hq_atlas.tres"
const N := 4096.0
const CELLS := {
	"hospital": [0, 0, 2048], "police_station": [2048, 0, 2048], "usb_hq": [0, 2048, 2048],
	"villa_1": [2048, 2048, 1024], "villa_2": [3072, 2048, 1024], "villa_3": [2048, 3072, 1024],
}

func _init() -> void:
	var mat: StandardMaterial3D
	if ResourceLoader.exists(MAT):
		mat = load(MAT)
	else:
		mat = StandardMaterial3D.new()
		mat.albedo_texture = load(ATLAS)
		mat.resource_name = "hq_atlas"
		ResourceSaver.save(mat, MAT)
		mat = load(MAT)
	for k in CELLS:
		var path := "res://assets/parts/%s.tscn" % k
		var root: Node = (load(path) as PackedScene).instantiate()
		var c: Array = CELLS[k]
		var off := Vector2(c[0], c[1]) / N
		var sc := float(c[2]) / N
		var done := false
		var umin := Vector2(INF, INF); var umax := -umin
		for m in root.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var src: ArrayMesh = mi.mesh
			var out := ArrayMesh.new()
			for s in src.get_surface_count():
				var sm := mi.get_active_material(s)
				if sm == mat:
					done = true
				var arr := src.surface_get_arrays(s)
				if not done:
					var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
					for i in uv.size():
						umin = umin.min(uv[i]); umax = umax.max(uv[i])
						uv[i] = off + uv[i].clamp(Vector2.ZERO, Vector2.ONE) * sc
					arr[Mesh.ARRAY_TEX_UV] = uv
				out.add_surface_from_arrays(src.surface_get_primitive_type(s), arr)
				out.surface_set_material(s, mat)
			if done:
				break
			mi.mesh = out
			mi.material_override = null
			for s in out.get_surface_count():
				mi.set_surface_override_material(s, null)
		if done:
			print(k, ": уже в атласе")
			root.free()
			continue
		print("%s: UV %s..%s" % [k, umin, umax])
		var ps := PackedScene.new()
		ps.pack(root)
		print(k, " -> ", error_string(ResourceSaver.save(ps, path)))
		root.free()
	quit()
