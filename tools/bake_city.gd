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
			for mi in inst.find_children("*", "MeshInstance3D", true, false):
				_add_mesh(mi as MeshInstance3D, groups, gmeta, String(g.name) in SMALL_GROUPS)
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

func _add_mesh(mi: MeshInstance3D, groups: Dictionary, gmeta: Dictionary, small: bool) -> void:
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
		var mat: Material = _canon(mi.get_active_material(s))
		var key := "%d_%d_%d_%d_%d" % [ck.x, ck.y, mat.get_instance_id() if mat else 0, shadow, int(small)]
		if not groups.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = st
			gmeta[key] = [mat, shadow, small, ck]
		(groups[key] as SurfaceTool).append_from(mesh, s, xf)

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
