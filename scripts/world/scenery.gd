class_name Scenery
extends Node3D
## Окрестности города: леса и рощи на пустых полях вокруг (раньше город стоял посреди голой травы).
## Мультяшные деревья из MultiMesh, разбиты на сектора — камера отсекает невидимые, теней нет (дёшево).

const CITY_MIN := Vector2(-316, -244)
const CITY_MAX := Vector2(348, 352)
const REACH := 680.0         # насколько далеко от центра города растут леса
const SECTOR := 160.0        # размер сектора MultiMesh
const SEED := 20261204

## hills: [[x, z, радиус, высота], ...] — на вершины деревья не ставим, на склонах — по высоте склона
func setup(shore_x: float, hills: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var mesh := _tree_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/tree_far.gdshader")
	var center := (CITY_MIN + CITY_MAX) * 0.5
	var sectors := {}
	# рощи: центры групп + деревья вокруг (лес выглядит естественнее равномерной россыпи)
	var groves := 0
	var tries := 0
	while groves < 150 and tries < 3000:
		tries += 1
		var g := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(360.0, REACH)
		if not _free(g, shore_x, hills, 6.0):
			continue
		groves += 1
		var n := rng.randi_range(6, 22)
		var keep: float = [0.6, 0.8, 1.0][Perf.tier()]   # слабый телефон: лес реже (рощи те же, деревьев в них меньше)
		var spread := rng.randf_range(14.0, 34.0)
		for i in n:
			var p := g + Vector2.from_angle(rng.randf() * TAU) * spread * sqrt(rng.randf())
			var skip := rng.randf() > keep
			if not _free(p, shore_x, hills, 0.0) or skip:
				continue
			var s := rng.randf_range(1.0, 1.75)
			var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.85, 1.25), s)), Vector3(p.x, Hills.height_at(p, hills) - 0.25, p.y))
			var key := Vector2i(floori(p.x / SECTOR), floori(p.y / SECTOR))
			if not sectors.has(key):
				sectors[key] = []
			# оттенок кроны: от тёмно-зелёного до салатового, иногда осенний жёлтый
			var hue := rng.randf()
			var col := Color(0.30, 0.62, 0.22).lerp(Color(0.56, 0.78, 0.25), hue)
			if rng.randf() < 0.07:
				col = Color(0.93, 0.70, 0.22)
			sectors[key].append([xf, col, _shadow_xf(p, s, hills)])
	var total := 0
	var sh_mesh := QuadMesh.new()
	sh_mesh.orientation = PlaneMesh.FACE_Y
	sh_mesh.size = Vector2(1, 1)
	var sh_mat := ShaderMaterial.new()
	sh_mat.shader = load("res://assets/shaders/tree_shadow.gdshader")
	for key in sectors:
		var list0: Array = sectors[key]
		var smm := MultiMesh.new()
		smm.transform_format = MultiMesh.TRANSFORM_3D
		smm.mesh = sh_mesh
		smm.instance_count = list0.size()
		for i in list0.size():
			smm.set_instance_transform(i, list0[i][2])
		var smi := MultiMeshInstance3D.new()
		smi.name = "ForestShadow_%d_%d" % [key.x, key.y]
		smi.multimesh = smm
		smi.material_override = sh_mat
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(smi)
	for key in sectors:
		var list: Array = sectors[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Forest_%d_%d" % [key.x, key.y]
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		total += list.size()
	print("окрестности: деревьев %d в %d секторах" % [total, sectors.size()])

## Пятно тени дерева: лежит по склону, сдвинуто и вытянуто от солнца (солнце — как в world.gd).
func _shadow_xf(p: Vector2, s: float, hills: Array) -> Transform3D:
	var sun := Basis.from_euler(Vector3(deg_to_rad(-46.0), deg_to_rad(-140.0), 0.0)) * Vector3(0, 0, -1)
	var dir := Vector2(sun.x, sun.z).normalized()
	var reach := 2.6 * s / tan(deg_to_rad(46.0))     # насколько тень кроны уходит от ствола
	var c := p + dir * reach * 0.55
	var e := 1.5
	var gy := Hills.height_at(c, hills)
	var n := Vector3(Hills.height_at(c - Vector2(e, 0), hills) - Hills.height_at(c + Vector2(e, 0), hills), 2.0 * e,
		Hills.height_at(c - Vector2(0, e), hills) - Hills.height_at(c + Vector2(0, e), hills)).normalized()
	var fwd := Vector3(dir.x, 0, dir.y)
	fwd = (fwd - n * fwd.dot(n)).normalized()
	var side := n.cross(fwd).normalized()
	var b := Basis(side * 3.4 * s, n, fwd * (3.4 * s + reach * 0.7))
	return Transform3D(b, Vector3(c.x, gy + 0.06, c.y) + n * 0.04)

func _free(p: Vector2, shore_x: float, hills: Array, margin: float) -> bool:
	if p.x > CITY_MIN.x - margin and p.x < CITY_MAX.x + margin and p.y > CITY_MIN.y - margin and p.y < CITY_MAX.y + margin:
		return false
	if p.x > shore_x - 25.0:
		return false
	if Highway.dist_to(p) < 16.0 + margin:
		return false
	for h in hills:
		if p.distance_to(Vector2(h[0], h[1])) < h[2] * 0.55 + margin:
			return false
	return true

## Дерево ~90 треугольников: ствол (цвет вершин — коричневый, альфа 0 = не красить)
## и крона из двух сплюснутых шаров (альфа 1 = красится цветом экземпляра).
func _tree_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.34
	trunk.height = 3.0
	trunk.radial_segments = 5 if Perf.tier() == 0 else 6
	trunk.rings = 0
	trunk.cap_top = false
	trunk.cap_bottom = false
	_append(st, trunk, Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0)), Color(0.45, 0.29, 0.17, 0.0))
	var crown := SphereMesh.new()
	crown.radius = 2.2
	crown.height = 3.6
	var lo := Perf.tier() == 0   # слабый телефон: кроны проще (вдали разницы не видно)
	crown.radial_segments = 6 if lo else 8
	crown.rings = 3 if lo else 4
	_append(st, crown, Transform3D(Basis.IDENTITY, Vector3(0, 4.3, 0)), Color(0.9, 0.9, 0.9, 1))
	var top := SphereMesh.new()
	top.radius = 1.4
	top.height = 2.3
	top.radial_segments = 5 if lo else 7
	top.rings = 2 if lo else 3
	_append(st, top, Transform3D(Basis.IDENTITY, Vector3(0.5, 5.9, 0.3)), Color(1.0, 1.0, 0.92, 1))
	return st.commit()

func _append(st: SurfaceTool, m: PrimitiveMesh, xf: Transform3D, col: Color) -> void:
	var a := m.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in idx:
		st.set_color(col)
		st.set_normal((xf.basis * nrm[i]).normalized())
		st.add_vertex(xf * v[i])
