extends SceneTree
## Склейка города для телефона: все неподвижные модели из scenes/city/city.tscn
## объединяются в крупные сетки (квадраты 96x96 м, по одному куску на материал),
## коллизии — в одно тело на квадрат. Тысячи объектов -> пара сотен вызовов отрисовки.
## Результат: scenes/city/city_baked.scn (его загружает игра).
## Запуск: godot --headless -s tools/bake_city.gd
const SRC := "res://scenes/city/city.tscn"
const OUT := "res://scenes/city/city_baked.scn"
const CHUNK := 96.0
const SMALL_VIS := 140.0   # мелочь (машины, фонари, урны) дальше не рисуется
const KEEP := ["Ground", "Spawn", "Hills"]
const NO_WINDOWS := ["carto_Cube_021", "carto_Cube_022"]   # заправка и остановка — без окон
const BUILDING_SHADER := preload("res://assets/shaders/building.gdshader")
const SMALL_GROUPS := ["Props", "Vehicles", "Lamps"]   # мелочь: без теней и не видна издалека

func _init() -> void:
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _go() -> void:
	var src: Node3D = load(SRC).instantiate()
	root.add_child(src)
	var out := Node3D.new()
	out.name = "City"
	# земля, точка появления и холмы остаются как есть
	for n in KEEP:
		var node := src.get_node(n)
		var copy: Node
		if n == "Ground":
			copy = Node3D.new()
			copy.name = "Ground"
			copy.set_script(node.get_script())
			copy.set("pier_center", node.get("pier_center"))
		else:
			copy = node.duplicate()
		out.add_child(copy)
	var groups := {}    # ключ -> SurfaceTool
	var gmeta := {}     # ключ -> [material, shadow, small, chunk]
	var bodies := {}    # chunk -> StaticBody3D
	var n_inst := 0
	for g in src.get_children():
		if g.name in KEEP:
			continue
		for inst in g.get_children():
			n_inst += 1
			var is_bld: bool = g.name == "Buildings" and inst.scene_file_path.contains("/carto_Cube_0") \
				and not inst.scene_file_path.get_file().get_basename() in NO_WINDOWS
			var is_tower: bool = g.name == "Buildings" and inst.scene_file_path.get_file().begins_with("neon_Cube")
			if is_bld:
				_add_building(inst, groups, gmeta)
			elif is_tower:
				_add_building(inst, groups, gmeta, true)
			else:
				var tint := -1
				if g.name == "Buildings" and inst.scene_file_path.get_file().begins_with("mega_"):
					# свой цвет каждому дому мегапака (по положению — стабильно между запусками)
					var hp: Vector3 = (inst as Node3D).position
					tint = absi(int(hp.x * 7.0) * 31 + int(hp.z * 7.0) * 17) % PALETTE.size()
				for mi in inst.find_children("*", "MeshInstance3D", true, false):
					_add_mesh(mi as MeshInstance3D, groups, gmeta, String(g.name) in SMALL_GROUPS, tint,
						g.name == "Buildings" or g.name == "Landmarks")
			for cs in inst.find_children("*", "CollisionShape3D", true, false):
				var c := cs as CollisionShape3D
				var p: Vector3 = c.global_position
				var ck := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
				if not bodies.has(ck):
					var b := StaticBody3D.new()
					b.name = "Col_%d_%d" % [ck.x + 10, ck.y + 10]
					bodies[ck] = b
				var nc := CollisionShape3D.new()
				nc.shape = c.shape
				nc.transform = c.global_transform
				bodies[ck].add_child(nc)
	var meshes := Node3D.new()
	meshes.name = "Meshes"
	out.add_child(meshes)
	var n := 0
	for key in groups:
		var st: SurfaceTool = groups[key]
		var meta: Array = gmeta[key]
		var am := st.commit()
		am.surface_set_material(0, meta[0])
		var m := MeshInstance3D.new()
		m.name = "M%d" % n
		n += 1
		m.mesh = am
		m.cast_shadow = meta[1]
		if meta[2]:
			m.visibility_range_end = SMALL_VIS
			m.visibility_range_end_margin = 10.0
		meshes.add_child(m)
	var cols := Node3D.new()
	cols.name = "Collision"
	out.add_child(cols)
	for ck in bodies:
		cols.add_child(bodies[ck])
	_own(out, out)
	var ps := PackedScene.new()
	ps.pack(out)
	var err := ResourceSaver.save(ps, OUT, ResourceSaver.FLAG_COMPRESS)
	print("объектов: %d -> кусков сетки: %d (материалов %d), тел коллизии: %d, сохранено: %s" % [n_inst, n, _mats.size(), bodies.size(), error_string(err)])
	quit()

## Пары (стены, отделка) для домов мегапака; первая — родные бело-красные.
const PALETTE := [
	[Color(1, 1, 1), Color(0.86, 0.25, 0.17)],
	[Color(1.0, 0.87, 0.64), Color(0.10, 0.58, 0.64)],
	[Color(0.74, 0.95, 0.80), Color(0.24, 0.58, 0.34)],
	[Color(0.70, 0.83, 1.0), Color(0.26, 0.42, 0.85)],
	[Color(1.0, 0.78, 0.66), Color(0.60, 0.34, 0.22)],
	[Color(0.85, 0.77, 1.0), Color(0.55, 0.32, 0.75)],
	[Color(1.0, 0.93, 0.56), Color(0.95, 0.50, 0.15)],
]
var _tinted := {}
func _tint(mat: Material, idx: int, facade := false) -> Material:
	if (idx <= 0 and not facade) or not (mat is ShaderMaterial):
		return mat
	var k := "%d_%d_%d" % [mat.get_instance_id(), idx, int(facade)]
	if not _tinted.has(k):
		var m: ShaderMaterial = mat.duplicate()
		if idx > 0:
			m.set_shader_parameter("recolor", true)
			m.set_shader_parameter("wall_tint", PALETTE[idx][0])
			m.set_shader_parameter("trim_tint", PALETTE[idx][1])
		m.set_shader_parameter("facade", facade)
		_tinted[k] = m
	return _tinted[k]

func _add_mesh(mi: MeshInstance3D, groups: Dictionary, gmeta: Dictionary, small: bool, tint := -1, facade := false) -> void:
	if mi.mesh == null or not mi.is_visible_in_tree():
		return
	var xf: Transform3D = mi.global_transform
	var p := xf.origin
	var ck := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	# тени отбрасывают только здания и деревья: мелочь без тени экономит целый проход отрисовки
	var shadow := mi.cast_shadow if not small else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mesh: Mesh = mi.mesh
	if mesh is PrimitiveMesh:
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (mesh as PrimitiveMesh).get_mesh_arrays())
		mesh = am
	for s in mesh.get_surface_count():
		if (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var mat: Material = _tint(Toon.material(_canon(mi.get_active_material(s))), tint, facade)
		var key := "%d_%d_%d_%d_%d" % [ck.x, ck.y, mat.get_instance_id() if mat else 0, shadow, int(small)]
		if not groups.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = st
			gmeta[key] = [mat, shadow, small, ck]
		(groups[key] as SurfaceTool).append_from(mesh, s, xf)

var _bmats := {}
## Материал здания: та же текстура, но шейдер с окнами на глухих стенах.
func _building_mat(m: Material) -> Material:
	if not (m is BaseMaterial3D):
		return m
	if not _bmats.has(m):
		var b := m as BaseMaterial3D
		var sm := ShaderMaterial.new()
		sm.shader = BUILDING_SHADER
		sm.set_shader_parameter("albedo_tex", b.albedo_texture)
		sm.set_shader_parameter("albedo_color", b.albedo_color)
		sm.set_shader_parameter("roughness", b.roughness)
		sm.set_shader_parameter("toon_spec", 0.0)
		_bmats[m] = sm
	return _bmats[m]

## Здание: находим глухие стены (без картинки фасада — UV стянуты в точку, вертикальные,
## большие) и размечаем их для шейдера: COLOR = (0.5+высота_окна/2, верх/64, этаж/4, (сдвиг+2)/4),
## UV2 = (вдоль стены, длина). Все части здания разбираются вместе: карнизы и пояски часто
## отдельные куски модели, а окна должны их обходить.
func _add_building(inst: Node, groups: Dictionary, gmeta: Dictionary, tower := false) -> void:
	var wv := PackedVector3Array()   # все треугольники здания (мир), по 3 вершины
	var wuv := PackedVector2Array()
	var tmat := []                   # материал каждого треугольника
	var tshadow := []
	var ck := Vector2i.ZERO
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var xf: Transform3D = mi.global_transform
		ck = Vector2i(floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK))
		for s in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			if idx.is_empty():
				idx = PackedInt32Array(range(v.size()))
			if uv.is_empty():
				uv.resize(v.size())
			var mat := _building_mat(_canon(mi.get_active_material(s)))
			for i in idx:
				wv.append(xf * v[i]); wuv.append(uv[i])
			for t in idx.size() / 3:
				tmat.append(mat); tshadow.append(mi.cast_shadow)
	var tri := wv.size() / 3
	var wn := PackedVector3Array(); wn.resize(wv.size())
	var plane_key := []
	var fine := {}     # точная плоскость (шаг 5 см) -> [площадь, min y, max y, d, нормаль]
	var planes := {}   # ключ -> [площадь, min вдоль, max вдоль, min y, max y, касательная, нормаль, d, этаж, сдвиг]
	for t in tri:
		var a := wv[t * 3]; var b := wv[t * 3 + 1]; var c := wv[t * 3 + 2]
		var cr := (b - a).cross(c - a)
		var area := cr.length() * 0.5
		var n := cr.normalized() if area > 1e-8 else Vector3.UP
		wn[t * 3] = n; wn[t * 3 + 1] = n; wn[t * 3 + 2] = n
		var u0 := wuv[t * 3]; var u1 := wuv[t * 3 + 1]; var u2 := wuv[t * 3 + 2]
		var uvarea := absf((u1 - u0).cross(u2 - u0)) * 0.5
		var key := ""
		if absf(n.y) < 0.15 and area > 1e-4 and uvarea / area < 1e-6:
			key = "%d_%d_%d" % [roundi(n.x * 20), roundi(n.z * 20), roundi(n.dot(a) / 0.05)]
			if not fine.has(key):
				fine[key] = [0.0, INF, -INF, n.dot(a), n]
			var fg: Array = fine[key]
			fg[0] += area
			fg[1] = minf(fg[1], minf(a.y, minf(b.y, c.y))); fg[2] = maxf(fg[2], maxf(a.y, maxf(b.y, c.y)))
		plane_key.append(key)
	# 2-й проход: высокие полосы на глубине < 0.35 м от главной стены — та же стена;
	# низкие полосы (карнизы, пояски) окон не получают, окна их обходят
	var fkeys := fine.keys()
	fkeys.sort_custom(func(x, y): return fine[x][0] > fine[y][0])
	var fine_to := {}
	var short_fine := []
	for fk in fkeys:
		var fg: Array = fine[fk]
		if fg[2] - fg[1] < 1.5:
			short_fine.append(fk)
			continue
		var nk: String = fk.rsplit("_", true, 1)[0]
		var target := ""
		for k2 in planes:
			if k2.begins_with(nk + "|") and absf(float(planes[k2][7]) - float(fg[3])) < 0.35:
				target = k2
				break
		if target == "":
			target = "%s|%d" % [nk, planes.size()]
			var nn: Vector3 = fg[4]
			planes[target] = [0.0, INF, -INF, INF, -INF, Vector3.UP.cross(nn).normalized(), nn, fg[3], 3.0, 0.0]
		fine_to[fk] = target
	# низкие полосы в той же плоскости, что и стена (нарисованные панели), рисуют те же окна,
	# иначе две совпадающие поверхности мерцают; но окна их всё равно обходят
	var is_short := {}
	for fk in short_fine:
		var fg: Array = fine[fk]
		var nk: String = fk.rsplit("_", true, 1)[0]
		for k2 in planes:
			if k2.begins_with(nk + "|") and absf(float(planes[k2][7]) - float(fg[3])) < 0.06:
				fine_to[fk] = k2
				is_short[fk] = true
				break
	var tshort := []
	for t in tri:
		var fk: String = plane_key[t]
		tshort.append(is_short.has(fk))
		plane_key[t] = fine_to.get(fk, "")
		if plane_key[t] == "":
			continue
		var pl: Array = planes[plane_key[t]]
		var a := wv[t * 3]; var b := wv[t * 3 + 1]; var c := wv[t * 3 + 2]
		pl[0] += ((b - a).cross(c - a)).length() * 0.5
		var tg: Vector3 = pl[5]
		for q in [a, b, c]:
			var al: float = q.dot(tg)
			pl[1] = minf(pl[1], al); pl[2] = maxf(pl[2], al)
			pl[3] = minf(pl[3], q.y); pl[4] = maxf(pl[4], q.y)
	# этажи для каждой стены: высота этажа и сдвиг, при которых окна не задевают выступы
	for key in planes:
		var pl: Array = planes[key]
		if pl[0] <= 6.0:
			continue
		var forb := []
		for t in tri:
			var c := (wv[t * 3] + wv[t * 3 + 1] + wv[t * 3 + 2]) / 3.0
			var dist: float = (pl[6] as Vector3).dot(c) - pl[7]
			var al: float = c.dot(pl[5])
			if (plane_key[t] == key and not tshort[t]) or dist < -0.35 or dist > 1.5 or al < pl[1] - 0.3 or al > pl[2] + 0.3:
				continue
			var y0 := minf(wv[t * 3].y, minf(wv[t * 3 + 1].y, wv[t * 3 + 2].y))
			var y1 := maxf(wv[t * 3].y, maxf(wv[t * 3 + 1].y, wv[t * 3 + 2].y))
			if y1 - y0 < 1.5:
				forb.append(Vector2(y0 - 0.08, y1 + 0.08))
		if OS.get_environment("BAKE_DEBUG") == String(inst.name):
			print(key, " forb: ", forb)
		var best := INF
		for fhi in range(26, 38):
			var fh := fhi * 0.1
			for ws: float in [1.0, 0.85, 0.7, 0.6]:
				var hh: float = 0.25 * fh * ws
				for offi in range(-2, 13):
					var off := offi * 0.1
					var score: float = absf(fh - 3.0) * 0.3 + (1.0 - ws) * 0.6
					var k := 0
					while off + k * fh + 0.54 * fh + hh + 0.12 < pl[4] - 0.3:
						var w0 := off + k * fh + 0.54 * fh - hh - 0.25
						var w1 := off + k * fh + 0.54 * fh + hh + 0.12
						for f in forb:
							score += maxf(0.0, minf(w1, f.y) - maxf(w0, f.x)) * 3.0
						k += 1
					if k == 0:
						continue
					if score < best:
						best = score
						pl[8] = fh
						pl[9] = off
						pl.resize(11)
						pl[10] = ws
		if pl.size() < 11:
			pl.append(1.0)
	# вывод: по куску сетки на материал
	var outs := {}
	for t in tri:
		var mat: Material = tmat[t]
		if not outs.has(mat):
			outs[mat] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedColorArray(), tshadow[t]]
		var o: Array = outs[mat]
		var key: String = plane_key[t]
		var pl: Array = planes[key] if key != "" else []
		var ok: bool = key != "" and pl[0] > 6.0 and pl[4] - pl[3] > 2.5 and pl[2] - pl[1] > 2.0
		var glass: bool = tower and absf(wn[t * 3].y) < 0.15
		for k in 3:
			var i := t * 3 + k
			o[0].append(wv[i]); o[1].append(wn[i]); o[2].append(wuv[i])
			if glass:
				o[3].append(Vector2.ZERO)
				o[4].append(Color(0.25, 0, 0, 1))
			elif ok and not tower:
				o[3].append(Vector2(wv[i].dot(pl[5]) - pl[1], pl[2] - pl[1]))
				o[4].append(Color(0.5 + 0.5 * pl[10], pl[4] / 64.0, pl[8] / 4.0, (pl[9] + 2.0) / 4.0))
			else:
				o[3].append(Vector2.ZERO)
				o[4].append(Color(0, 0, 0, 1))
	for mat in outs:
		var o: Array = outs[mat]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = o[0]; arr[Mesh.ARRAY_NORMAL] = o[1]
		arr[Mesh.ARRAY_TEX_UV] = o[2]; arr[Mesh.ARRAY_TEX_UV2] = o[3]; arr[Mesh.ARRAY_COLOR] = o[4]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var key := "b_%d_%d_%d" % [ck.x, ck.y, mat.get_instance_id()]
		if not groups.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = st
			gmeta[key] = [mat, o[5], false, ck]
		(groups[key] as SurfaceTool).append_from(am, 0, Transform3D.IDENTITY)

var _mats := {}
## Одинаковые материалы (та же текстура, цвет, прозрачность) -> один объект, чтобы склеивать больше.
func _canon(m: Material) -> Material:
	if not (m is BaseMaterial3D):
		return m
	var b := m as BaseMaterial3D
	var tex := b.albedo_texture.resource_path if b.albedo_texture else ""
	if tex == "" and b.albedo_texture:
		tex = str(b.albedo_texture.get_instance_id())
	var sig := "%s|%s|%d|%d|%d|%.2f|%.2f|%s|%d" % [tex, b.albedo_color.to_html(), b.transparency, b.cull_mode, b.shading_mode,
		b.roughness, b.metallic, b.emission.to_html() if b.emission_enabled else "-", int(b.vertex_color_use_as_albedo)]
	if not _mats.has(sig):
		_mats[sig] = m
	return _mats[sig]

func _own(n: Node, owner_node: Node) -> void:
	for c in n.get_children():
		c.owner = owner_node
		if c.scene_file_path == "":
			_own(c, owner_node)
