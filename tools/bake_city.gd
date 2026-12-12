extends SceneTree
## Склейка города для телефона: все неподвижные модели из scenes/city/city.tscn
## объединяются в крупные сетки (квадраты 64x64 м, по одному куску на материал),
## коллизии — в одно тело на квадрат. Тысячи объектов -> пара сотен вызовов отрисовки.
## Результат: scenes/city/city_baked.scn (его загружает игра).
## Запуск: godot --headless -s tools/bake_city.gd
var SRC := OS.get_environment("MC_SRC") if OS.get_environment("MC_SRC") != "" else "res://scenes/city/city.tscn"
var OUT := OS.get_environment("MC_OUT") if OS.get_environment("MC_OUT") != "" else "res://scenes/city/city_baked.scn"
const CHUNK := 64.0   # кусок поменьше: телефон точнее отсекает невидимое и не попавшее в тени
const SMALL_VIS := 105.0   # мелочь (машины, фонари, урны) дальше не рисуется
const KEEP := ["Ground", "Spawn", "Hills"]
const NO_WINDOWS := ["carto_Cube_021", "carto_Cube_022"]   # заправка и остановка — без окон
const BUILDING_SHADER := preload("res://assets/shaders/building.gdshader")
const HQ := ["police_station", "hospital", "usb_hq", "villa_1", "villa_2", "villa_3"]   # tools/hq: остаются отдельными сценами
const SMALL_GROUPS := ["Props", "Vehicles", "Lamps", "Bushes"]
const BGEN := preload("res://tools/city2/bgen.gd")   # свои здания нового города (группа BGen, описание в metadata/bgen)
## Лёгкие предметы, которые не склеиваются: в игре они становятся физическими телами (scripts/world/physics_props.gd).
const DYNAMIC := ["neon_Can", "carto_crate_03", "carto_Cube", "carto_Cylinder_002", "carto_Cylinder_005",
	"mega_trashcontainer01_242", "mega_trashcontainer02_245", "cone", "ball", "beachball"]   # мелочь: без теней и не видна издалека
const TOON_SHADER := preload("res://assets/shaders/toon.gdshader")
const TOON_DOUBLE := preload("res://assets/shaders/toon_double.gdshader")
## Атлас: все текстуры и цвета склеенного города в одной картинке -> несколько общих материалов.
const ATLAS_PNG := "res://assets/textures/city_atlas.png"
const ATLAS_W := 4096
const MAX_TEX := 512        # текстуры моделей уменьшаются до 512 px (мультяшным плоским текстурам хватает)
const PAD := 8              # поля против протекания мип-мапов
const SW := 16              # ячейка однотонной «плашки»
const SW_Y0 := 3840         # плашки лежат в нижней полосе атласа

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
	var dyn := Node3D.new()
	dyn.name = "Dynamic"
	out.add_child(dyn)
	var fx := Node3D.new()
	fx.name = "FX"
	out.add_child(fx)
	var hq_node := Node3D.new()
	hq_node.name = "HQ"
	out.add_child(hq_node)
	var holes: Array[Rect2] = []
	var occ := Node3D.new()   # заслоны: дома закрывают то, что за ними, — телефон это не рисует
	occ.name = "Occluders"
	out.add_child(occ)
	var drive := Node3D.new()   # точки машин, в которые можно сесть (их создаёт world.gd из assets/vehicles)
	drive.name = "Drive"
	out.add_child(drive)
	for g in src.get_children():
		if g.name in KEEP:
			continue
		for inst in g.get_children():
			n_inst += 1
			if g.name == "DriveCars":
				var mk := Marker3D.new()
				mk.name = "Car%d" % drive.get_child_count()
				mk.transform = (inst as Node3D).transform
				mk.set_meta("car", inst.scene_file_path.get_file().get_basename())
				drive.add_child(mk)
				continue
			if inst.scene_file_path.get_file().get_basename() in HQ:
				# большие госздания не склеиваются: своя текстура 2048 (в атласе было бы 512) и дыра в земле над спуском
				var hq_inst: Node3D = inst.duplicate()
				hq_node.add_child(hq_inst)
				for hm in hq_inst.find_children("*", "MeshInstance3D", true, false):
					(hm as MeshInstance3D).mesh = _mesh_lods((hm as MeshInstance3D).mesh)   # вилла — 14 тыс. треугольников: вдали проще
				var hr: Rect2 = inst.get_meta("ground_hole", Rect2()) if inst.has_meta("ground_hole") else Rect2()
				if hr.has_area():
					var xf: Transform3D = (inst as Node3D).transform
					var a := xf * Vector3(hr.position.x, 0, hr.position.y)
					var b := xf * Vector3(hr.end.x, 0, hr.end.y)
					holes.append(Rect2(minf(a.x, b.x), minf(a.z, b.z), absf(b.x - a.x), absf(b.z - a.z)))
				continue
			if g.name == "BGen":
				_add_bgen(inst as Node3D, groups, gmeta, bodies, occ)
				continue
			if inst.scene_file_path.get_file().get_basename() in DYNAMIC:
				dyn.add_child(inst.duplicate())
				continue
			if inst.scene_file_path.get_file().get_basename() == "fountain":
				var mk := Marker3D.new()   # точка для струи воды (scripts/world/city_life.gd)
				mk.name = "Fountain%d" % fx.get_child_count()
				mk.transform = (inst as Node3D).transform
				fx.add_child(mk)
			var is_bld: bool = g.name == "Buildings" and inst.scene_file_path.contains("/carto_Cube_0") \
				and not inst.scene_file_path.get_file().get_basename() in NO_WINDOWS
			var is_tower: bool = g.name == "Buildings" and inst.scene_file_path.get_file().begins_with("neon_Cube")
			var rp := _repaint_rule(inst.scene_file_path.get_file().get_basename()) if g.name == "Buildings" else {}
			if not rp.is_empty():
				# паки с плоскими цветами: перекраска в общий мультяшный стиль (стёкла, окна, двери по росту)
				var hp: Vector3 = (inst as Node3D).position
				if rp.get("tint", false):
					rp["tint_idx"] = absi(int(hp.x * 7.0) * 31 + int(hp.z * 7.0) * 17) % PALETTE.size()
				_add_building(inst, groups, gmeta, false, rp)
			elif is_bld:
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
						g.name == "Buildings" or g.name == "Landmarks", g.name == "Trees" or g.name == "Bushes")
			if g.name == "Buildings":
				_occluder(inst, occ)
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
	(out.get_node("Ground")).set("holes", holes)
	print("госзданий: %d, дыр в земле: %s" % [hq_node.get_child_count(), holes])
	var meshes := Node3D.new()
	meshes.name = "Meshes"
	out.add_child(meshes)
	var n := 0
	for key in groups:
		var st: SurfaceTool = groups[key]
		var meta: Array = gmeta[key]
		st.index()
		var am := _with_lods(st.commit(), meta[0])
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
	_save_atlas()
	_own(out, out)
	var ps := PackedScene.new()
	ps.pack(out)
	var err := ResourceSaver.save(ps, OUT, ResourceSaver.FLAG_COMPRESS)
	print("физических предметов: %d" % dyn.get_child_count())
	print("заслонов: %d" % occ.get_child_count())
	print("своих зданий/заборов: %d, треугольников %d" % [_bgen_n, _bgen_tris])
	print("LOD: треугольников %d -> самый простой уровень %d" % [_lod_tris[0], _lod_tris[1]])
	print("объектов: %d -> кусков сетки: %d (материалов в атласе: %d текстур, %d цветов; вне атласа %d), тел коллизии: %d, сохранено: %s" % [
		n_inst, n, _tex_entries, _sw_entries, _non_atlas.size(), bodies.size(), error_string(err)])
	quit()

## Пары (стены, отделка) для перекрашиваемых домов: сочные мультяшные цвета, как у пака carto.
const PALETTE := [
	[Color(1.0, 0.92, 0.76), Color(0.88, 0.30, 0.22)],    # сливочный + коралл
	[Color(1.0, 0.84, 0.42), Color(0.10, 0.55, 0.60)],    # солнечный + бирюза
	[Color(0.58, 0.85, 0.62), Color(0.16, 0.46, 0.30)],   # мятный + тёмно-зелёный
	[Color(0.52, 0.73, 0.96), Color(0.17, 0.29, 0.64)],   # небесный + синий
	[Color(1.0, 0.67, 0.47), Color(0.55, 0.27, 0.17)],    # персик + коричневый
	[Color(0.77, 0.66, 0.96), Color(0.43, 0.25, 0.66)],   # сиреневый + фиолетовый
	[Color(0.98, 0.58, 0.52), Color(0.99, 0.95, 0.86)],   # коралловый + белый
	[Color(0.36, 0.76, 0.78), Color(0.99, 0.80, 0.32)],   # бирюзовый + жёлтый
]

## Перекраска паков с плоскими цветами (см. tools/facade_probe.gd — цвета паков).
##   glass — цвета стёкол (ключ: r,g,b по 16 уровней в hex), tint — стены в цвет палитры,
##   door — у модели нет двери: рисуем дверь в рост человека посередине фасада.
const REPAINT := {
	"mega_": {"glass": ["cff"], "tint": true},
	"urban_": {"glass": ["cef"]},
	"simple_": {"glass": ["8ce"]},
	"town_": {"glass": ["0ff", "44c", "9ee", "469", "999", "777"], "door": true},
	"gr_Commercial_11": {"glass": ["acd", "dff", "546"], "door": true},
	"gr_Commercial_6": {"glass": ["444", "000"], "door": true},
	"gr_Commercial_7": {"glass": ["112", "000", "334"], "door": true},
	"gr_Modern": {"glass": ["000", "455"], "door": true},
	"gr_Residential": {"glass": ["229", "004", "fff", "dcc"], "door": true},
	"icity_vetro": {"glass": ["588"], "door": true, "tint": true},
}
static func _repaint_rule(key: String) -> Dictionary:
	for pre in REPAINT:
		if key.begins_with(pre):
			return (REPAINT[pre] as Dictionary).duplicate()
	return {}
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

func _add_mesh(mi: MeshInstance3D, groups: Dictionary, gmeta: Dictionary, small: bool, tint := -1, facade := false, wind := false) -> void:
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
		var raw := mi.get_active_material(s)
		if wind and raw is BaseMaterial3D and (raw as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			raw = _lit(raw as BaseMaterial3D)   # листва была «без света» — плоская; в общем мультяшном свете у кроны объём и тени
		var src := _canon(raw)
		var arr: Array = (mesh as ArrayMesh).surface_get_arrays(s)
		var mat: Material
		var amesh: Mesh = mesh
		var asurf := s
		if _atlas_remap(src, arr, tint):
			mat = _atlas_mat((src as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED, facade, wind)
			for ai in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
				arr[ai] = null   # лишние каналы (их формат не переносится) городу не нужны
			var tmp := ArrayMesh.new()
			tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			amesh = tmp
			asurf = 0
		else:
			mat = _tint(Toon.material(src), tint, facade)
			if wind:
				mat = _wind_mat(mat)   # текстура деревьев повторяется (UV за 0..1) — в атлас не идёт, но ветер и свежая листва нужны
			_non_atlas[mat] = true
		var key := "%d_%d_%d_%d_%d" % [ck.x, ck.y, mat.get_instance_id() if mat else 0, shadow, int(small)]
		if not groups.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = st
			gmeta[key] = [mat, shadow, small, ck]
		(groups[key] as SurfaceTool).append_from(amesh, asurf, xf)

var _lod_tris := [0, 0]
## Упрощённые копии (LOD) склеенного куска: вдали телефон рисует в разы меньше треугольников.
func _with_lods(src: ArrayMesh, mat: Material) -> ArrayMesh:
	var arr := src.surface_get_arrays(0)
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mat)
	im.generate_lods(25.0, 60.0, [])
	var out := im.get_mesh()
	out.surface_set_material(0, mat)
	var n: int = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	_lod_tris[0] += n
	if im.get_surface_lod_count(0) > 0:
		_lod_tris[1] += im.get_surface_lod_indices(0, im.get_surface_lod_count(0) - 1).size() / 3
	else:
		_lod_tris[1] += n
	return out

## Заслон дома для отсечения закрытого (occlusion culling): коробка чуть меньше дома —
## с запасом, чтобы через выступы, арки и уступы ничего не пропадало зря.
func _occluder(inst: Node, occ: Node3D) -> void:
	var box := AABB()
	var first := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var a: AABB = mi.global_transform * mi.get_aabb()
		box = a if first else box.merge(a)
		first = false
	if first or box.size.y < 4.0 or box.size.x < 4.0 or box.size.z < 4.0:
		return
	# заслон только внутри дома: дома бывают круглые, с уступами и «буквой Г» — коробка больше стен
	# прятала то, что за ними видно (мигание и пропадание зданий/машин). Низ дома — сплошной почти всегда.
	var sx := box.size.x * 0.6 - 0.6
	var sz := box.size.z * 0.6 - 0.6
	var sy := minf(box.size.y * 0.5, 9.0)
	if sx < 2.5 or sz < 2.5:
		return
	var b := BoxOccluder3D.new()
	b.size = Vector3(sx, sy, sz)
	var oi := OccluderInstance3D.new()
	oi.name = "O%d" % occ.get_child_count()
	oi.occluder = b
	oi.position = Vector3(box.get_center().x, box.position.y + sy * 0.5, box.get_center().z)
	occ.add_child(oi)

var _bgen_tris := 0
var _bgen_n := 0
## Здание/забор/покрытие генератора tools/city2/bgen.gd по описанию из tools/city2/layout.py.
func _add_bgen(inst: Node3D, groups: Dictionary, gmeta: Dictionary, bodies: Dictionary, occ: Node3D) -> void:
	var m: Dictionary = JSON.parse_string(String(inst.get_meta("bgen")))
	var b = BGEN.new()
	b.begin()
	var C := func(a) -> Color: return Color(a[0], a[1], a[2])
	var typ: String = m.type
	var ints := func(a: Array) -> Array: return a.map(func(v): return int(v))
	match typ:
		"panel": b.panel(int(m.n), int(m.floors), C.call(m.col), ints.call(m.entr), int(m.seed))
		"khrush": b.khrush(int(m.n), C.call(m.col), ints.call(m.entr), int(m.seed))
		"townhouse":
			var shops := {}
			for k in m.shops:
				shops[int(k)] = m.shops[k]
			b.townhouse(int(m.n), int(m.floors), m.style, C.call(m.col), shops, int(m.seed))
		"office": b.office(int(m.n), int(m.nd), int(m.floors), C.call(m.col), int(m.seed), bool(m.curtain))
		"store": b.store(int(m.n), int(m.nd), int(m.floors), C.call(m.col), m.txt, int(m.seed))
		"autosalon": b.autosalon(int(m.n), int(m.nd), C.call(m.col))
		"garages": b.garages(int(m.n), m.cols.map(func(a): return Color(a[0], a[1], a[2])), int(m.seed))
		"warehouse": b.warehouse(int(m.n), int(m.nd), C.call(m.col), int(m.gates))
		"house": b.house(int(m.n), int(m.nd), int(m.floors), C.call(m.col), C.call(m.roof), int(m.seed), bool(m.tiles))
		"civic": b.civic(int(m.n), int(m.floors), C.call(m.col), m.txt, int(m.seed), bool(m.portico))
		"fence":
			var pts: Array = m.pts
			for i in pts.size() - 1:
				var gate := float(m.gate) if i == 0 else -1.0
				b.fence(Vector3(pts[i][0], 0, pts[i][1]), Vector3(pts[i + 1][0], 0, pts[i + 1][1]), m.kind, C.call(m.col), gate)
		"pad":
			var w: float = m.w
			var d: float = m.d
			b.quad(Vector3(-w / 2, 0.04, d / 2), Vector3(w / 2, 0.04, d / 2), Vector3(w / 2, 0.04, -d / 2), Vector3(-w / 2, 0.04, -d / 2), m.cell, Vector2.ZERO, Vector2(w / 3.0, d / 3.0), C.call(m.col))
		_:
			push_error("bgen: неизвестный тип " + typ)
			return
	var mesh: ArrayMesh = b.commit()
	_bgen_tris += b.tris
	_bgen_n += 1
	var xf := inst.transform
	var ck := Vector2i(floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK))
	var mat: Material = BGEN.material()
	var shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if typ == "pad" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var key := "%d_%d_%d_%d_%d" % [ck.x, ck.y, mat.get_instance_id(), shadow, 0]
	if not groups.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		groups[key] = st
		gmeta[key] = [mat, shadow, false, ck]
	(groups[key] as SurfaceTool).append_from(mesh, 0, xf)
	for c in b.cols:
		var t: Transform3D = xf * (c[0] as Transform3D)
		var cc := Vector2i(floori(t.origin.x / CHUNK), floori(t.origin.z / CHUNK))
		if not bodies.has(cc):
			var body := StaticBody3D.new()
			body.name = "Col_%d_%d" % [cc.x + 10, cc.y + 10]
			bodies[cc] = body
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = c[1]
		cs.shape = bs
		cs.transform = t
		bodies[cc].add_child(cs)
	# заслон: основной объём дома (первая коробка коллизии), чуть меньше — края не мерцают
	if typ in ["panel", "khrush", "townhouse", "office", "store", "warehouse", "civic", "garages"] and not b.cols.is_empty():
		var sz: Vector3 = b.cols[0][1]
		if sz.y >= 2.5 and sz.x > 4.0 and sz.z > 4.0:
			var bo := BoxOccluder3D.new()
			bo.size = Vector3(sz.x * 0.9 - 0.4, sz.y * 0.92, sz.z * 0.9 - 0.4)
			var oi := OccluderInstance3D.new()
			oi.name = "O%d" % occ.get_child_count()
			oi.occluder = bo
			oi.transform = xf * (b.cols[0][0] as Transform3D)
			oi.position.y = bo.size.y * 0.5
			occ.add_child(oi)

## Упрощённые копии (LOD) для готовой модели со всеми её поверхностями.
func _mesh_lods(src: Mesh) -> Mesh:
	if not (src is ArrayMesh):
		return src
	var im := ImporterMesh.new()
	for s in src.get_surface_count():
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s), [], {}, src.surface_get_material(s))
	im.generate_lods(25.0, 60.0, [])
	var out := im.get_mesh()
	for s in src.get_surface_count():
		out.surface_set_material(s, src.surface_get_material(s))
	return out

var _litm := {}
func _lit(b: BaseMaterial3D) -> BaseMaterial3D:
	if not _litm.has(b):
		var c: BaseMaterial3D = b.duplicate()
		c.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_litm[b] = c
	return _litm[b]

var _wmats := {}
func _wind_mat(m: Material) -> Material:
	if not (m is ShaderMaterial):
		return m
	if not _wmats.has(m):
		var w: ShaderMaterial = m.duplicate()
		w.set_shader_parameter("wind", true)
		_wmats[m] = w
	return _wmats[m]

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
func _add_building(inst: Node, groups: Dictionary, gmeta: Dictionary, tower := false, rp: Dictionary = {}) -> void:
	var wv := PackedVector3Array()   # все треугольники здания (мир), по 3 вершины
	var wuv := PackedVector2Array()
	var tmat := []                   # материал каждого треугольника
	var tshadow := []
	var tglass := []                 # перекраска: треугольник — стекло
	var tq := []                     # перекраска: цвет треугольника (ключ)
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
			var src := _canon(mi.get_active_material(s))
			var mat: Material
			var tmp_arr := []   # _atlas_remap читает вершины и меняет только UV
			tmp_arr.resize(Mesh.ARRAY_MAX)
			tmp_arr[Mesh.ARRAY_VERTEX] = v
			tmp_arr[Mesh.ARRAY_TEX_UV] = uv.duplicate()
			if not rp.is_empty():
				# перекраска: каждый треугольник — плашка своего цвета; стёкла отмечаются
				mat = _building_atlas_mat()
				var tint: int = rp.get("tint_idx", -1)
				for t in idx.size() / 3:
					var c := _tri_color(src, uv, idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2])
					var a := xf * v[idx[t * 3]]; var b := xf * v[idx[t * 3 + 1]]; var cc := xf * v[idx[t * 3 + 2]]
					var nrm := (b - a).cross(cc - a).normalized()
					var q := "%x%x%x" % [int(c.r * 15.99), int(c.g * 15.99), int(c.b * 15.99)]
					var is_glass: bool = q in rp["glass"]
					tq.append(q)
					if OS.get_environment("BAKE_DEBUG") == String(inst.name) and t < 12:
						print("tri ", q, " ", c, " -> ", _grade(_recolor(c, tint)), " tint ", tint, " tex ", (src as BaseMaterial3D).albedo_texture)
					var sw: Vector2
					if is_glass and absf(nrm.y) < 0.3:
						sw = _swatch_uv(GLASS_SWATCH)
						tglass.append(true)
					else:
						if is_glass:
							c = Color(0.55, 0.62, 0.72)   # торцы и крыши стеклянных частей — серо-голубой металл
						sw = _swatch_uv(_grade(_recolor(c, tint)))
						tglass.append(false)
					for k in 3:
						wv.append([a, b, cc][k]); wuv.append(sw)
					tmat.append(mat); tshadow.append(mi.cast_shadow)
				continue
			if not tower and _atlas_remap(src, tmp_arr, -1):
				uv = tmp_arr[Mesh.ARRAY_TEX_UV]
				mat = _building_atlas_mat()
			else:
				mat = _building_mat(src)
				_non_atlas[mat] = true
			for i in idx:
				wv.append(xf * v[i]); wuv.append(uv[i])
			for t in idx.size() / 3:
				tmat.append(mat); tshadow.append(mi.cast_shadow); tglass.append(false); tq.append("")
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
		if absf(n.y) < 0.15 and area > 1e-4 and uvarea / area < 1e-6 and not tglass[t]:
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
	# перекраска: стёкла — связные куски в одной плоскости; маленькие — окна, большие — витражи;
	# стена, перед которой уже есть стёкла, нарисованных окон не получает
	var gcomp := PackedInt32Array(); gcomp.resize(tri); gcomp.fill(-1)
	var comps := []    # [a0, a1, y0, y1, касательная, нормаль, площадь, дверь]
	var no_win := {}
	var split_rect := {}
	var door_plane := ""
	var door_comp := -1
	if not rp.is_empty():
		var gkeys := {}
		for t in tri:
			if not tglass[t]:
				continue
			var n: Vector3 = wn[t * 3]
			var gk := "%d_%d_%d" % [roundi(n.x * 20), roundi(n.z * 20), roundi(n.dot(wv[t * 3]) / 0.1)]
			if not gkeys.has(gk): gkeys[gk] = []
			gkeys[gk].append(t)
		for gk in gkeys:
			# связность по общим вершинам (округление 1 см)
			var parent := {}
			var vown := {}
			var lst: Array = gkeys[gk]
			for t in lst: parent[t] = t
			var find := func(x):
				while parent[x] != x:
					parent[x] = parent[parent[x]]
					x = parent[x]
				return x
			for t in lst:
				for k in 3:
					var q: Vector3 = wv[t * 3 + k]
					var vk := Vector3i(roundi(q.x * 100), roundi(q.y * 100), roundi(q.z * 100))
					if vown.has(vk):
						var ra = find.call(vown[vk]); var rb = find.call(t)
						if ra != rb: parent[ra] = rb
					else:
						vown[vk] = t
			var byroot := {}
			for t in lst:
				var r = find.call(t)
				if not byroot.has(r): byroot[r] = []
				byroot[r].append(t)
			for r in byroot:
				var n: Vector3 = wn[(byroot[r][0] as int) * 3]
				var tg := Vector3.UP.cross(n).normalized()
				var cm := [INF, -INF, INF, -INF, tg, n, 0.0, false, n.dot(wv[(byroot[r][0] as int) * 3])]
				for t in byroot[r]:
					var a := wv[t * 3]; var b := wv[t * 3 + 1]; var c := wv[t * 3 + 2]
					cm[6] += ((b - a).cross(c - a)).length() * 0.5
					for q in [a, b, c]:
						var al: float = q.dot(tg)
						cm[0] = minf(cm[0], al); cm[1] = maxf(cm[1], al)
						cm[2] = minf(cm[2], q.y); cm[3] = maxf(cm[3], q.y)
					gcomp[t] = comps.size()
				comps.append(cm)
		for key in planes:
			var pl: Array = planes[key]
			var ga := 0.0
			var rects := []   # рамки стёкол на этой стене (вдоль, высота)
			var rarea := 0.0
			for cm in comps:
				var nd: float = (cm[5] as Vector3).dot(pl[6])
				if absf(nd) < 0.9:
					continue
				var mid: float = (float(cm[0]) + float(cm[1])) * 0.5 * signf(nd)
				if mid < pl[1] - 0.3 or mid > pl[2] + 0.3 or absf(float(cm[8]) * signf(nd) - float(pl[7])) > 1.5:
					continue
				ga += cm[6]
				var c0: float = float(cm[0]) * signf(nd); var c1: float = float(cm[1]) * signf(nd)
				var r := [minf(c0, c1) - 1.0, maxf(c0, c1) + 1.0, float(cm[2]) - 0.8, float(cm[3]) + 0.8]
				rects.append(r)
				rarea += (r[1] - r[0]) * (r[3] - r[2])
			if ga > 1.5:
				if rects.size() > 6 or rarea > 0.45 * (pl[2] - pl[1]) * (pl[4] - pl[3]):
					no_win[key] = true      # у модели много своих окон — нарисованные не нужны
				else:
					# стекло занимает часть стены: стену режем, окна рисуются вокруг стёкол
					split_rect[key] = rects
		# дверь: самая большая стена фасада (локальный +Z модели) у земли
		if rp.get("door", false):
			var front: Vector3 = ((inst as Node3D).global_transform.basis.z).normalized()
			# нормали у некоторых моделей смотрят внутрь, поэтому фасад — самая передняя по положению стена
			var amax := 0.0
			for key in planes:
				var pl: Array = planes[key]
				if absf((pl[6] as Vector3).dot(front)) > 0.9 and pl[3] < 0.6 and pl[2] - pl[1] > 2.6:
					amax = maxf(amax, pl[0])
			var best := 0.0
			var bpos := -INF
			for key in planes:
				var pl: Array = planes[key]
				var nf: float = (pl[6] as Vector3).dot(front)
				if absf(nf) > 0.9 and pl[3] < 0.6 and pl[2] - pl[1] > 2.6 and pl[0] >= amax * 0.3:
					var pos: float = float(pl[7]) * signf(nf)
					if pos > bpos + 0.2 or (absf(pos - bpos) <= 0.2 and pl[0] > best):
						bpos = pos; best = pl[0]; door_plane = key
			var bestg := 0.0
			var gpos := -INF
			for i in comps.size():
				var cm: Array = comps[i]
				var nf: float = (cm[5] as Vector3).dot(front)
				if absf(nf) > 0.9 and cm[2] < 0.9 and cm[1] - cm[0] > 2.4 and cm[3] - cm[2] > 2.6:
					var pos: float = float(cm[8]) * signf(nf)
					if pos > gpos + 0.2 or (absf(pos - gpos) <= 0.2 and cm[6] > bestg):
						gpos = pos; bestg = cm[6]; door_comp = i
			if door_comp >= 0 and door_plane != "" and gpos < bpos - 0.5:
				door_comp = -1       # витраж глубже стены — дверь на стене
			if OS.get_environment("BAKE_DEBUG") == String(inst.name):
				print("front ", front, " door_plane ", door_plane, " best ", best, " comp ", door_comp, " ", bestg)
				for key in planes:
					print("  plane ", key, " d ", planes[key][7], " n ", planes[key][6], " area ", planes[key][0], " y ", planes[key][3], "..", planes[key][4], " al ", planes[key][1], "..", planes[key][2])
			if door_comp >= 0 and (door_plane == "" or gpos > bpos - 0.5) and bestg > best * 0.3:
				door_plane = ""          # фасад стеклянный — дверь в витраже
			else:
				door_comp = -1
	# кривые стены (круглые башни из узких граней): основной цвет стен, высокие треугольники вдали от стёкол
	var free := {}
	if not rp.is_empty():
		var qa := {}
		for t in tri:
			if not tglass[t] and absf(wn[t * 3].y) < 0.15:
				var a := wv[t * 3]; var b := wv[t * 3 + 1]; var c := wv[t * 3 + 2]
				qa[tq[t]] = qa.get(tq[t], 0.0) + ((b - a).cross(c - a)).length() * 0.5
		var tot := 0.0
		for q in qa:
			tot += qa[q]
		var wall_qs := []
		for q in qa:
			if qa[q] > tot * 0.25:
				wall_qs.append(q)
		for t in tri:
			if tglass[t] or not (tq[t] in wall_qs) or absf(wn[t * 3].y) > 0.15:
				continue
			var key: String = plane_key[t]
			if key != "":
				var pl: Array = planes[key]
				if pl[0] > 6.0 and pl[4] - pl[3] > 2.5 and pl[2] - pl[1] > 2.0:
					continue
			var a := wv[t * 3]; var b := wv[t * 3 + 1]; var c := wv[t * 3 + 2]
			var y0 := minf(a.y, minf(b.y, c.y)); var y1 := maxf(a.y, maxf(b.y, c.y))
			if y1 - y0 < 2.6:
				continue
			# режем на полосы по этажу: окна только в полосах вдали от стёкол модели
			var bands := []
			var yb := floorf(y0 / 3.1) * 3.1
			while yb < y1:
				var pc := _clip(_clip([a, b, c], Vector3.ZERO, false, yb, false), Vector3.ZERO, false, yb + 3.1, true)
				if pc.size() >= 3:
					var ctr := Vector3.ZERO
					for q in pc:
						ctr += q
					ctr /= pc.size()
					var near_glass := false
					for cm in comps:
						var tg: Vector3 = cm[4]
						var al := ctr.dot(tg)
						if absf((cm[5] as Vector3).dot(wn[t * 3])) > 0.5 and al > cm[0] - 1.2 and al < cm[1] + 1.2 \
								and ctr.y > cm[2] - 1.0 and ctr.y < cm[3] + 1.0 and absf((cm[5] as Vector3).dot(ctr) - cm[8]) < 2.0:
							near_glass = true
							break
					bands.append([pc, not near_glass])
				yb += 3.1
			free[t] = [y1, bands]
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
		var gi: int = gcomp[t] if not rp.is_empty() else -1
		if free.has(t):
			var fr: Array = free[t]
			for bd in fr[1]:
				var pg: Array = bd[0]
				var colr := Color(0.0, float(fr[0]) / 64.0, 3.1 / 4.0, (0.0 + 2.0) / 4.0) if bd[1] else Color(0, 0, 0, 1)
				for k in range(1, pg.size() - 1):
					for q in [pg[0], pg[k], pg[k + 1]]:
						o[0].append(q); o[1].append(wn[t * 3]); o[2].append(wuv[t * 3]); o[3].append(Vector2.ZERO)
						o[4].append(colr)
			continue
		if gi < 0 and ok and split_rect.has(key) and not tower:
			_emit_split(o, [wv[t * 3], wv[t * 3 + 1], wv[t * 3 + 2]], wn[t * 3], wuv[t * 3], pl, split_rect[key], key == door_plane)
			continue
		for k in 3:
			var i := t * 3 + k
			o[0].append(wv[i]); o[1].append(wn[i]); o[2].append(wuv[i])
			if gi >= 0:
				# стекло: окно (0.1) или витраж (0.4); UV2 = (от левого края, ширина; < 0 — дверь посередине)
				var cm: Array = comps[gi]
				var big: bool = cm[3] - cm[2] > 3.6 or cm[1] - cm[0] > 3.6
				var w: float = cm[1] - cm[0]
				o[3].append(Vector2(wv[i].dot(cm[4]) - cm[0], -w if gi == door_comp else w))
				o[4].append(Color(0.4 if big else 0.1, cm[2] / 64.0, cm[3] / 64.0, 1.0))
			elif not rp.is_empty() and ok and no_win.has(key):
				# стена без нарисованных окон (у модели свои); 0.47 — с дверью
				var len: float = pl[2] - pl[1]
				o[3].append(Vector2(wv[i].dot(pl[5]) - pl[1], -len if key == door_plane else len))
				o[4].append(Color(0.47 if key == door_plane else 0.0, 0.0, 0.0, 1.0))
			elif glass:
				o[3].append(Vector2.ZERO)
				o[4].append(Color(0.25, 0, 0, 1))
			elif ok and not tower:
				o[3].append(Vector2(wv[i].dot(pl[5]) - pl[1], (pl[1] - pl[2]) if key == door_plane else (pl[2] - pl[1])))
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

## Стена с частью стекла: треугольник режется прямоугольником стёкол r = [a0, a1, y0, y1];
## снаружи — нарисованные окна, внутри — гладкая стена (у модели там свои стёкла).
func _emit_split(o: Array, tri3: Array, n: Vector3, uv: Vector2, pl: Array, rects: Array, door: bool) -> void:
	var tg: Vector3 = pl[5]
	var pieces := [[tri3, true]]   # [полигон, с окнами]
	for r in rects:
		var nxt := []
		for pc in pieces:
			if not pc[1]:
				nxt.append(pc)
				continue
			var poly: Array = pc[0]
			nxt.append([_clip(poly, tg, true, r[0], true), true])
			nxt.append([_clip(poly, tg, true, r[1], false), true])
			var mid := _clip(_clip(poly, tg, true, r[0], false), tg, true, r[1], true)
			nxt.append([_clip(mid, tg, false, r[2], true), true])
			nxt.append([_clip(mid, tg, false, r[3], false), true])
			nxt.append([_clip(_clip(mid, tg, false, r[2], false), tg, false, r[3], true), false])
		pieces = []
		for pc in nxt:
			if (pc[0] as Array).size() >= 3:
				pieces.append(pc)
	var len: float = pl[2] - pl[1]
	for pc in pieces:
		var pg: Array = pc[0]
		var col := Color(0.5 + 0.5 * pl[10], pl[4] / 64.0, pl[8] / 4.0, (pl[9] + 2.0) / 4.0) if pc[1] \
			else Color(0.47 if door else 0.0, 0.0, 0.0, 1.0)
		for k in range(1, pg.size() - 1):
			for q in [pg[0], pg[k], pg[k + 1]]:
				o[0].append(q); o[1].append(n); o[2].append(uv)
				o[3].append(Vector2((q as Vector3).dot(tg) - pl[1], -len if door else len))
				o[4].append(col)

## Отсечение выпуклого многоугольника: оставить часть, где координата (вдоль tg или высота) < v (less) или > v.
static func _clip(poly: Array, tg: Vector3, along: bool, v: float, less: bool) -> Array:
	var out := []
	var m := poly.size()
	for i in m:
		var a: Vector3 = poly[i]
		var b: Vector3 = poly[(i + 1) % m]
		var fa := (a.dot(tg) if along else a.y) - v
		var fb := (b.dot(tg) if along else b.y) - v
		if less:
			fa = -fa; fb = -fb
		if fa >= 0.0:
			out.append(a)
		if (fa >= 0.0) != (fb >= 0.0):
			out.append(a.lerp(b, fa / (fa - fb)))
	return out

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


# ------------------------------------------------------------------ атлас
var _atlas := Image.create(ATLAS_W, ATLAS_W, false, Image.FORMAT_RGB8)
var _entries := {}          # ключ -> Rect2 (UV) для текстуры или Vector2 (UV) для плашки
var _shelf_x := 0
var _shelf_y := 0
var _shelf_h := 0
var _sw_next := 0
var _tex_entries := 0
var _sw_entries := 0
var _non_atlas := {}
var _amats := {}
var _toonified := 0
## Пак «Москва» нарисован с запечённым светом и мягкими градиентами — выбивается из плоского
## мультяшного стиля остальных; его текстуры упрощаем.
const PAINTED_PACK := "moscow_"
## Тушь по границам пятен: цвет линии и порог перепада яркости (сумма 3R+6G+B, макс. 2550).
const INK_LINE := Color8(38, 30, 58)
const INK_THRESHOLD := 380
## Палитры-«плашки» и шумные текстуры без чётких пятен — без туши.
const NO_INK := ["megacity_0", "grcity_7", "simple_0", "city_pack_", "urban_0"]

## Цвета в общей гамме: чуть сочнее и чище (одна палитра для моделей из разных паков).
static func _grade(c: Color) -> Color:
	var l := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	var g := Color(lerpf(l, c.r, 1.12), lerpf(l, c.g, 1.12), lerpf(l, c.b, 1.12))
	# чёрное делаем тёмно-синим, белое — тёплым: мягче на мультяшном свету
	g = g * 0.94 + Color(0.035, 0.035, 0.05)
	return Color(clampf(g.r, 0, 1), clampf(g.g, 0, 1), clampf(g.b, 0, 1))

## То же, что recolor в toon.gdshaderinc: белые стены -> стены, красная отделка -> отделка.
static func _recolor(c: Color, tint: int) -> Color:
	if tint < 0:
		return c
	var wall: Color = PALETTE[tint][0]
	var trim: Color = PALETTE[tint][1]
	var mx := maxf(c.r, maxf(c.g, c.b))
	var mn := minf(c.r, minf(c.g, c.b))
	var white := smoothstep(0.62, 0.8, mn) * (1.0 - smoothstep(0.08, 0.2, mx - mn))
	var red := smoothstep(0.25, 0.45, c.r - maxf(c.g, c.b))
	c = c.lerp(wall * mx, white)
	return c.lerp(trim * (0.55 + 0.6 * c.r), red)

func _atlas_ok(b: BaseMaterial3D) -> bool:
	return b.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED \
		and b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
		and not b.emission_enabled and not b.vertex_color_use_as_albedo \
		and b.uv1_scale.is_equal_approx(Vector3.ONE) and b.uv1_offset.is_zero_approx()

## Переводит UV поверхности в атлас. false — материал в атлас не годится (свет, прозрачность,
## повторяющаяся текстура) и остаётся отдельным.
func _atlas_remap(src: Material, arr: Array, tint: int) -> bool:
	if not (src is BaseMaterial3D) or not _atlas_ok(src as BaseMaterial3D):
		return false
	var b := src as BaseMaterial3D
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	if b.albedo_texture == null or uv.is_empty():
		var key := "c|%s|%d" % [b.albedo_color.to_html(false), tint]
		if not _entries.has(key):
			_entries[key] = _add_swatch(_grade(_recolor(b.albedo_color, tint)))
		var p: Vector2 = _entries[key]
		uv = PackedVector2Array(); uv.resize(v.size()); uv.fill(p)
		arr[Mesh.ARRAY_TEX_UV] = uv
		return true
	for q in uv:
		if q.x < -0.003 or q.y < -0.003 or q.x > 1.003 or q.y > 1.003:
			return false
	var key := "t|%d|%s|%d" % [b.albedo_texture.get_instance_id(), b.albedo_color.to_html(false), tint]
	if not _entries.has(key):
		var r := _add_texture(b.albedo_texture, b.albedo_color, tint)
		if r.size.x <= 0.0:
			return false
		_entries[key] = r
	var rect: Rect2 = _entries[key]
	for i in uv.size():
		uv[i] = rect.position + Vector2(clampf(uv[i].x, 0, 1), clampf(uv[i].y, 0, 1)) * rect.size
	arr[Mesh.ARRAY_TEX_UV] = uv
	return true

const GLASS_SWATCH := Color(0.30, 0.60, 0.88)
var _img_cache := {}
## Цвет треугольника: текстура в центре треугольника (паки с палитрой) или цвет материала.
func _tri_color(src: Material, uv: PackedVector2Array, i0: int, i1: int, i2: int) -> Color:
	var b := src as BaseMaterial3D
	if b == null:
		return Color(0.8, 0.8, 0.8)
	var col := b.albedo_color
	if b.albedo_texture and not uv.is_empty():
		if not _img_cache.has(b.albedo_texture):
			var im := b.albedo_texture.get_image().duplicate()
			if im.is_compressed():
				im.decompress()
			_img_cache[b.albedo_texture] = im
		var img: Image = _img_cache[b.albedo_texture]
		var q := (uv[i0] + uv[i1] + uv[i2]) / 3.0
		var px := clampi(int(fposmod(q.x, 1.0) * img.get_width()), 0, img.get_width() - 1)
		var py := clampi(int(fposmod(q.y, 1.0) * img.get_height()), 0, img.get_height() - 1)
		col = img.get_pixel(px, py) * col
	return col

func _swatch_uv(c: Color) -> Vector2:
	var key := "s|" + c.to_html(false)
	if not _entries.has(key):
		_entries[key] = _add_swatch(c)
	return _entries[key]

func _add_swatch(c: Color) -> Vector2:
	var per_row := ATLAS_W / SW
	var x := (_sw_next % per_row) * SW
	var y := SW_Y0 + (_sw_next / per_row) * SW
	_sw_next += 1
	_sw_entries += 1
	_atlas.fill_rect(Rect2i(x, y, SW, SW), c)
	return Vector2((x + SW * 0.5) / ATLAS_W, (y + SW * 0.5) / ATLAS_W)

func _add_texture(tex: Texture2D, mul: Color, tint: int) -> Rect2:
	var img := tex.get_image()
	if img == null:
		return Rect2()
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	img.clear_mipmaps()
	var w := img.get_width(); var h := img.get_height()
	var k := minf(1.0, float(MAX_TEX) / maxf(w, h))
	w = maxi(8, int(w * k)); h = maxi(8, int(h * k))
	img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	if tex.resource_path.get_file().begins_with(PAINTED_PACK):
		_toonify(img)       # текстура с запечённым светом и градиентами -> плоские мультяшные пятна
		_toonified += 1
	for y in h:
		for x in w:
			img.set_pixel(x, y, _grade(_recolor(img.get_pixel(x, y) * mul, tint)))
	var fname := tex.resource_path.get_file()
	if not NO_INK.any(func(pre): return fname.begins_with(pre)):
		_ink(img)
	var cw := w + PAD * 2; var chh := h + PAD * 2
	if _shelf_x + cw > ATLAS_W:
		_shelf_x = 0; _shelf_y += _shelf_h; _shelf_h = 0
	if _shelf_y + chh > SW_Y0:
		push_error("атлас переполнен")
		return Rect2()
	# поля: растянутая копия под картинкой (края продолжаются наружу)
	var padded := img.duplicate()
	padded.resize(cw, chh, Image.INTERPOLATE_NEAREST)
	_atlas.blit_rect(padded, Rect2i(0, 0, cw, chh), Vector2i(_shelf_x, _shelf_y))
	_atlas.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(_shelf_x + PAD, _shelf_y + PAD))
	var r := Rect2(float(_shelf_x + PAD) / ATLAS_W, float(_shelf_y + PAD) / ATLAS_W, float(w) / ATLAS_W, float(h) / ATLAS_W)
	_shelf_x += cw
	_shelf_h = maxi(_shelf_h, chh)
	_tex_entries += 1
	return r

## «Тушь»: по границам цветовых пятен текстуры (окна, двери, карнизы, вывески) рисуется
## тёмная линия — внутри текстур тот же мультяшный контур, что и по силуэтам (outline_post).
## Линия ложится на более тёмную сторону границы, поэтому формы не «толстеют».
static func _ink(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var src := img.get_data()
	var dst := src.duplicate()
	var lum := PackedInt32Array()
	lum.resize(w * h)
	for i in w * h:
		lum[i] = src[i * 3] * 3 + src[i * 3 + 1] * 6 + src[i * 3 + 2]
	var k := INK_LINE
	for y in range(2, h - 2):
		for x in range(2, w - 2):
			var i := y * w + x
			var l := lum[i]
			var edge := 0
			for dj in [-1, 1, -w, w]:
				# сосед светлее — мы тёмная сторона границы; и через пиксель тоже светлее:
				# граница настоящего пятна, а не мелкий узор (шторы, шум, полоски)
				var dl: int = mini(lum[i + dj] - l, lum[i + dj * 2] - l)
				if dl > edge:
					edge = dl
			if edge < INK_THRESHOLD:
				continue
			var a := clampf(float(edge - INK_THRESHOLD) / 600.0 + 0.55, 0.0, 1.0)
			var o := i * 3
			dst[o] = int(lerpf(src[o], k.r8, a))
			dst[o + 1] = int(lerpf(src[o + 1], k.g8, a))
			dst[o + 2] = int(lerpf(src[o + 2], k.b8, a))
	img.set_data(w, h, false, Image.FORMAT_RGB8, dst)

## Медианный фильтр 3x3 по яркости два раза + чуть сжатая палитра: шум и мелочи уходят,
## границы остаются чёткими — как у остальных мультяшных текстур города.
static func _toonify(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for pass_i in 2:
		var src := img.get_data()
		var dst := src.duplicate()
		var lum := PackedInt32Array()
		lum.resize(9)
		var idx := PackedInt32Array()
		idx.resize(9)
		for y in range(1, h - 1):
			for x in range(1, w - 1):
				var k := 0
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var i := ((y + dy) * w + x + dx) * 3
						lum[k] = (src[i] * 3 + src[i + 1] * 6 + src[i + 2]) * 16 + k
						k += 1
				lum.sort()
				var m := lum[4] % 16
				var j := ((y + m / 3 - 1) * w + x + m % 3 - 1) * 3
				var o := (y * w + x) * 3
				dst[o] = src[j]; dst[o + 1] = src[j + 1]; dst[o + 2] = src[j + 2]
		img.set_data(w, h, false, Image.FORMAT_RGB8, dst)
	var d := img.get_data()
	for i in d.size():
		d[i] = clampi(int(round(d[i] / 18.0) * 18.0), 0, 255)
	img.set_data(w, h, false, Image.FORMAT_RGB8, d)

func _atlas_mat(double: bool, facade: bool, wind := false) -> Material:
	var k := "%d%d%s" % [int(double), int(facade), "w" if wind else ""]
	if not _amats.has(k):
		var m := ShaderMaterial.new()
		m.shader = TOON_DOUBLE if double else TOON_SHADER
		m.set_shader_parameter("use_atlas", true)
		m.set_shader_parameter("facade", facade)
		m.set_shader_parameter("wind", wind)   # деревья качаются на ветру
		m.resource_name = "atlas_" + k
		_amats[k] = m
	return _amats[k]

func _building_atlas_mat() -> Material:
	if not _amats.has("b"):
		var sm := ShaderMaterial.new()
		sm.shader = BUILDING_SHADER
		sm.set_shader_parameter("use_atlas", true)
		sm.set_shader_parameter("toon_spec", 0.0)
		sm.resource_name = "atlas_building"
		_amats["b"] = sm
	return _amats["b"]

func _save_atlas() -> void:
	_atlas.save_png(ATLAS_PNG)
	print("атлас: заполнено по высоте %d из %d px, плашек %d, упрощено текстур с градиентами: %d" % [_shelf_y + _shelf_h, SW_Y0, _sw_next, _toonified])
