extends SceneTree
## Разовая подготовка: каждая деталь паков -> отдельная сцена res://assets/parts/<key>.tscn
## (меши и материалы сохраняются в .res, коллизия — коробка/цилиндр по габаритам).
## Запуск: godot --headless -s tools/bake_kit.gd

const OUT := "res://assets/parts"
var _mat_cache := {}
var sizes := {}

func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _go():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "/meshes"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "/materials"))
	var cat: Dictionary = load("res://tools/kit_catalog.gd").CATALOG
	for f in DirAccess.get_files_at(OUT + "/meshes"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT + "/meshes/" + f))
	for pack in cat.packs:
		var root: Node3D = (load(cat.packs[pack]) as PackedScene).instantiate()
		var rn := root.find_child("RootNode", true, false)
		if rn == null:
			rn = root.find_child("GLTF_SceneRootNode", true, false)
		_find_pieces(root, rn, pack, cat.pieces, 0)
		root.free()
	var f := FileAccess.open(OUT + "/sizes.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(sizes, "\t"))
	print("baked ", sizes.size())
	quit()

## Деталь ищется по имени на любой глубине (в паках узлы вложены по-разному).
func _find_pieces(root: Node, n: Node, pack: String, pieces: Dictionary, depth: int) -> void:
	for c in n.get_children():
		var key: String = pack + "_" + str(c.name).replace(" ", "_")
		if pieces.has(key):
			if not sizes.has(key):
				_bake(root, c, key, pieces[key].get("s", 1.0), pieces[key])
		elif depth < 5:
			_find_pieces(root, c, pack, pieces, depth + 1)

## Упрощённая копия сетки: оставляет примерно долю ratio треугольников (для машин и деревьев,
## которых в городе сотни). Берётся ближайший по размеру LOD, который строит сам Godot.
func _simplify(mesh: ArrayMesh, ratio: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
		im.generate_lods(60.0, 90.0, [])
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var full := idx.size()
		var best := idx
		for l in im.get_surface_lod_count(0):
			var li := im.get_surface_lod_indices(0, l)
			if li.size() >= full * ratio * 0.6 and li.size() < best.size():
				best = li
		arr[Mesh.ARRAY_INDEX] = best
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(s, mesh.surface_get_material(s))
	return out

func _xform_to(root: Node, n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur := n
	while cur != root and cur != null:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

func _mat(m: Material) -> Material:
	if m == null:
		return null
	if _mat_cache.has(m):
		return _mat_cache[m]
	var d: Material = m.duplicate()
	if d is BaseMaterial3D:
		var bm := d as BaseMaterial3D
		bm.roughness = maxf(bm.roughness, 0.75)
		bm.metallic = minf(bm.metallic, 0.1)
		bm.metallic_specular = 0.3
	var path := OUT + "/materials/m%d.tres" % _mat_cache.size()
	ResourceSaver.save(d, path)
	var loaded := load(path)
	_mat_cache[m] = loaded
	return loaded

func _bake(root: Node, piece: Node, key: String, scale: float, opts: Dictionary) -> void:
	var meshes := []
	var aabb := AABB()
	var first := true
	for m in piece.find_children("*", "MeshInstance3D", true, false):
		var t := _xform_to(root, m)
		meshes.append([m, t])
		var a: AABB = t * (m as MeshInstance3D).get_aabb()
		aabb = a if first else aabb.merge(a)
		first = false
	var bottom := Vector3(aabb.get_center().x, aabb.position.y, aabb.get_center().z)
	var norm := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -bottom)
	var size := (norm * aabb).size.abs()
	var top := Node3D.new()
	top.name = key
	var i := 0
	for pair in meshes:
		var src: MeshInstance3D = pair[0]
		var mesh: ArrayMesh = src.mesh.duplicate()
		if opts.has("lod"):
			mesh = _simplify(mesh, opts["lod"])
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s, _mat(src.mesh.surface_get_material(s)))
		var mpath := OUT + "/meshes/%s_%d.res" % [key, i]
		ResourceSaver.save(mesh, mpath)
		var mi := MeshInstance3D.new()
		mi.name = "Mesh%d" % i
		mi.mesh = load(mpath)
		mi.transform = norm * pair[1]
		var vis: float = opts.get("vis", 0.0)
		if vis > 0.0:
			mi.visibility_range_end = vis
			mi.visibility_range_end_margin = 10.0
		if opts.get("noshadow", false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		top.add_child(mi)
		mi.owner = top
		i += 1
	var col: String = opts.get("col", "box")
	if col != "none":
		var body := StaticBody3D.new()
		body.name = "Body"
		top.add_child(body)
		body.owner = top
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		if col == "box":
			var bs := BoxShape3D.new()
			bs.size = size
			cs.shape = bs
			cs.position = Vector3(0, size.y * 0.5, 0)
		else:
			var cy := CylinderShape3D.new()
			cy.radius = opts.get("r", 0.2)
			cy.height = size.y
			cs.shape = cy
			cs.position = Vector3(0, size.y * 0.5, 0)
		body.add_child(cs)
		cs.owner = top
	var ps := PackedScene.new()
	ps.pack(top)
	ResourceSaver.save(ps, OUT + "/" + key + ".tscn")
	sizes[key] = [snappedf(size.x, 0.01), snappedf(size.y, 0.01), snappedf(size.z, 0.01)]
	top.free()
