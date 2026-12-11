extends SceneTree
## Запекание персонажа для телефона: 22 меша и 22 материала man.glb -> один скинованный меш
## на 2 вызова отрисовки (непрозрачное тело + волосы/ресницы с вырезом по альфе) и один атлас.
## Язык, зубы и роговицы (их не видно) выбрасываются. Генерируются LOD.
## Сначала: godot -s tools/char_dump.gd -- <dir> и python3 tools/char_atlas.py <dir>.
## Запуск: godot --headless -s tools/bake_character.gd

const SRC := "res://assets/models/characters/man.glb"
const OUT := "res://assets/models/characters/man_toon.scn"
const ATLAS := "res://assets/models/characters/man_atlas.png"
const RECTS := "res://assets/models/characters/man_atlas.json"
const DROP := ["Std_Tongue", "Std_Upper_Teeth", "Std_Lower_Teeth", "Std_Cornea_L", "Std_Cornea_R"]
const CUTOUT := ["Classic_Taper", "Classic_Taper_Scalp", "Std_Eyelash"]
## Кожа под одеждой: треугольник выбрасывается, если над всеми его вершинами (по нормали, до REACH см)
## лежит одежда или обувь — иначе при ходьбе кожа проступает сквозь штаны, рубашку и ботинки.
const SKIN := ["Std_Skin_Body", "Std_Skin_Arm", "Std_Skin_Leg", "Std_Nails"]
const CLOTH := ["lambert3SG", "lambert4", "lambert5", "Laces", "BackShoe", "FrontShoe", "Sole"]
const REACH := 6.0
const CELL := 4.0
var _ctri := PackedVector3Array()
var _grid := {}

func _init() -> void:
	var rects: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RECTS))
	var root: Node3D = (load(SRC) as PackedScene).instantiate()
	var skel := root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	# два набора массивов: 0 — непрозрачное, 1 — вырез
	var acc := [_empty(), _empty()]
	var bind_index := {}       # имя кости -> индекс в новом Skin
	var skin := Skin.new()
	var tris := 0
	var culled := 0
	_cloth_index(meshes)
	for m in meshes:
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			var mname := mat.resource_name if mat else ""
			if mname in DROP:
				continue
			if not rects.has(mname):
				push_error("нет в атласе: " + mname)
				continue
			var r: Array = rects[mname]
			var arr := mi.mesh.surface_get_arrays(s)
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var umin := 1e9
			for u in uv:
				umin = minf(umin, u.x)
			var uoff := floorf(umin)    # UDIM: тело в U 1–2, руки 2–3 и т.д.
			var nuv := PackedVector2Array()
			nuv.resize(uv.size())
			for i in uv.size():
				var f := Vector2(clampf(uv[i].x - uoff, 0.0, 1.0), clampf(uv[i].y, 0.0, 1.0))
				nuv[i] = Vector2(r[0] + f.x * r[2], r[1] + f.y * r[3])
			# кости: индексы привязок этого меша -> общий Skin
			var sk := mi.skin
			var remap := PackedInt32Array()
			for b in sk.get_bind_count():
				var bn := sk.get_bind_name(b)
				if bn == &"":
					bn = skel.get_bone_name(sk.get_bind_bone(b))
				if not bind_index.has(bn):
					bind_index[bn] = skin.get_bind_count()
					skin.add_named_bind(bn, sk.get_bind_pose(b))
				remap.append(bind_index[bn])
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			for i in bones.size():
				bones[i] = remap[bones[i]]
			var dst: Dictionary = acc[1 if mname in CUTOUT else 0]
			var base: int = dst.v.size()
			dst.v.append_array(arr[Mesh.ARRAY_VERTEX])
			dst.n.append_array(arr[Mesh.ARRAY_NORMAL])
			var tan = arr[Mesh.ARRAY_TANGENT]
			if tan == null or (tan as PackedFloat32Array).size() == 0:
				tan = PackedFloat32Array()
				(tan as PackedFloat32Array).resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4)
			dst.t.append_array(tan)
			dst.uv.append_array(nuv)
			dst.b.append_array(bones)
			dst.w.append_array(arr[Mesh.ARRAY_WEIGHTS])
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var hidden := PackedByteArray()
			if mname in SKIN:
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				hidden.resize(vs.size())
				for i in vs.size():
					hidden[i] = 1 if _covered(mi.transform * vs[i], (mi.transform.basis * ns[i]).normalized()) else 0
			for t in range(0, idx.size(), 3):
				if not hidden.is_empty() and hidden[idx[t]] and hidden[idx[t + 1]] and hidden[idx[t + 2]]:
					culled += 1
					continue
				for q in 3:
					dst.i.append(idx[t + q] + base)
			tris += idx.size() / 3
	var tex := load(ATLAS) as Texture2D
	var body := ShaderMaterial.new()
	body.shader = load("res://assets/shaders/toon_char.gdshader")
	body.set_shader_parameter("albedo_tex", tex)
	body.set_shader_parameter("toon_rim", 0.3)
	body.resource_name = "char_body"
	var hair := ShaderMaterial.new()
	hair.shader = load("res://assets/shaders/toon_cutout.gdshader")
	hair.set_shader_parameter("albedo_tex", tex)
	hair.resource_name = "char_hair"
	var im := ImporterMesh.new()
	var mats := [body, hair]
	var names := ["body", "hair"]
	for k in 2:
		var d: Dictionary = acc[k]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = d.v
		a[Mesh.ARRAY_NORMAL] = d.n
		a[Mesh.ARRAY_TANGENT] = d.t
		a[Mesh.ARRAY_TEX_UV] = d.uv
		a[Mesh.ARRAY_BONES] = d.b
		a[Mesh.ARRAY_WEIGHTS] = d.w
		a[Mesh.ARRAY_INDEX] = d.i
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mats[k], names[k])
	# LOD: кости в позе покоя, чтобы упрощение учитывало скиннинг
	var bone_xf := []
	for b in skin.get_bind_count():
		bone_xf.append(skin.get_bind_pose(b).affine_inverse())
	im.generate_lods(25.0, 60.0, bone_xf)
	var mesh := im.get_mesh()
	# заменяем все меши одним
	var keep := meshes[0] as MeshInstance3D
	var parent := keep.get_parent()
	for m in meshes:
		if m != keep:
			m.get_parent().remove_child(m)
			m.free()
	keep.name = "Body"
	keep.mesh = mesh
	keep.skin = skin
	keep.skeleton = keep.get_path_to(skel)
	for k in mesh.get_surface_count():
		keep.set_surface_override_material(k, null)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err == OK:
		err = ResourceSaver.save(ps, OUT, ResourceSaver.FLAG_COMPRESS)
	print("персонаж: треугольников %d, поверхностей %d, костей в Skin %d, сохранено %s (%s)" % [tris, mesh.get_surface_count(), skin.get_bind_count(), OUT, error_string(err)])
	print("родитель меша: ", parent.name, " скелет: ", keep.skeleton)
	print("кожи под одеждой выброшено: %d треугольников" % culled)
	quit()

## Треугольники одежды в сетку ячеек CELL см (по их рамкам).
func _cloth_index(meshes: Array) -> void:
	for m in meshes:
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat == null or not (mat.resource_name in CLOTH):
				continue
			var arr := mi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for t in range(0, idx.size(), 3):
				var a := mi.transform * vs[idx[t]]
				var b := mi.transform * vs[idx[t + 1]]
				var c := mi.transform * vs[idx[t + 2]]
				var k := _ctri.size() / 3
				_ctri.append_array([a, b, c])
				var lo := (a.min(b).min(c) / CELL).floor()
				var hi := (a.max(b).max(c) / CELL).floor()
				for x in range(int(lo.x), int(hi.x) + 1):
					for y in range(int(lo.y), int(hi.y) + 1):
						for z in range(int(lo.z), int(hi.z) + 1):
							var key := Vector3i(x, y, z)
							if not _grid.has(key):
								_grid[key] = PackedInt32Array()
							_grid[key].append(k)
	print("одежда: треугольников %d, ячеек %d" % [_ctri.size() / 3, _grid.size()])

## Есть ли одежда над точкой кожи: луч по нормали (с небольшим запасом внутрь) до REACH.
func _covered(p: Vector3, n: Vector3) -> bool:
	var from := p - n * 0.3
	var to := p + n * REACH
	var lo := (from.min(to) / CELL).floor()
	var hi := (from.max(to) / CELL).floor()
	var seen := {}
	for x in range(int(lo.x), int(hi.x) + 1):
		for y in range(int(lo.y), int(hi.y) + 1):
			for z in range(int(lo.z), int(hi.z) + 1):
				var key := Vector3i(x, y, z)
				if not _grid.has(key):
					continue
				for k in _grid[key]:
					if seen.has(k):
						continue
					seen[k] = true
					var hit = Geometry3D.segment_intersects_triangle(from, to, _ctri[k * 3], _ctri[k * 3 + 1], _ctri[k * 3 + 2])
					if hit != null:
						return true
	return false

func _empty() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(),
		"uv": PackedVector2Array(), "b": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array()}
