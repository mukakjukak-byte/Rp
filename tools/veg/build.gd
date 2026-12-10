extends SceneTree
## Мультяшная зелень для города: кусты, цветущий куст, кипарис, круглое дерево.
## Кроны — комки из «шариков» (икосфера, гладкие нормали -> мягкий мультяшный свет и чёрный контур по силуэту).
## Текстура tools/veg/paint.py -> assets/models/city/veg.png. Сцены -> assets/parts/veg_*.tscn, размеры -> печать.
## Запуск: godot --headless -s tools/veg/build.gd
const TEX := "res://assets/models/city/veg.png"
const LEAF := 0.0
const DARK := 0.25
const FLOWER := 0.5
const BARK := 0.75

var _st: SurfaceTool
var _ico_v: PackedVector3Array
var _ico_t: PackedInt32Array
var _shapes := []
var _ymin := 0.0
var _ymax := 1.0

func _init() -> void:
	_make_ico()
	_bush("veg_bush", LEAF, 1.0)
	_bush("veg_bush_flower", FLOWER, 0.85)
	_cypress()
	_tree()
	_tree2()
	_hedge()
	quit()

func _make_ico() -> void:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var f := [0,11,5, 0,5,1, 0,1,7, 0,7,10, 0,10,11, 1,5,9, 5,11,4, 11,10,2, 10,7,6, 7,1,8,
		3,9,4, 3,4,2, 3,2,6, 3,6,8, 3,8,9, 4,9,5, 2,4,11, 6,2,10, 8,6,7, 9,8,1]
	for p in v: _ico_v.append((p as Vector3).normalized())
	# одно деление: 80 треугольников на шарик
	var mid := {}
	var nf := PackedInt32Array()
	for i in range(0, f.size(), 3):
		var a: int = f[i]; var b: int = f[i + 1]; var c: int = f[i + 2]
		var ab := _mid(a, b, mid); var bc := _mid(b, c, mid); var ca := _mid(c, a, mid)
		nf.append_array([a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca])
	_ico_t = nf

func _mid(a: int, b: int, cache: Dictionary) -> int:
	var k := Vector2i(mini(a, b), maxi(a, b))
	if not cache.has(k):
		_ico_v.append(((_ico_v[a] + _ico_v[b]) * 0.5).normalized())
		cache[k] = _ico_v.size() - 1
	return cache[k]

func _h(p: Vector3, seed: float) -> float:
	var x := sin(p.dot(Vector3(12.9898, 78.233, 37.719)) + seed) * 43758.5453
	return x - floorf(x)

## Шарик листвы: центр c, радиусы r; band — полоса текстуры.
func _blob(c: Vector3, r: Vector3, band: float, seed: float) -> void:
	var pts := PackedVector3Array()
	for p in _ico_v:
		var k := 1.0 + (_h(p, seed) - 0.5) * 0.16
		pts.append(c + p * r * k)
	for i in range(0, _ico_t.size(), 3):
		for j in [0, 2, 1]:   # обход по часовой: лицом наружу
			var vi: int = _ico_t[i + j]
			var p: Vector3 = pts[vi]
			var n: Vector3 = _ico_v[vi]
			var u := band + 0.02 + 0.21 * (0.5 + atan2(n.z, n.x) / TAU)
			var v := 1.0 - clampf((p.y - _ymin) / (_ymax - _ymin), 0.02, 0.98)
			_st.set_normal((n / r).normalized())
			_st.set_uv(Vector2(u, v))
			_st.add_vertex(p)

## Ствол: сужающаяся шестигранная призма от a до b.
func _trunk(a: Vector3, b: Vector3, ra: float, rb: float) -> void:
	var ax := (b - a).normalized()
	var s := ax.cross(Vector3.FORWARD if absf(ax.z) < 0.9 else Vector3.RIGHT).normalized()
	var t := ax.cross(s)
	for i in 6:
		var a0 := TAU * i / 6.0; var a1 := TAU * (i + 1) / 6.0
		var d0 := s * cos(a0) + t * sin(a0); var d1 := s * cos(a1) + t * sin(a1)
		var q := [a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb]
		var n := [d0, d1, d1, d0]
		var uu := [BARK + 0.02 + 0.03 * i, BARK + 0.05 + 0.03 * i, BARK + 0.05 + 0.03 * i, BARK + 0.02 + 0.03 * i]
		var vv := [0.98, 0.98, 0.05, 0.05]
		for k in [0, 2, 1, 0, 3, 2]:
			_st.set_normal(n[k]); _st.set_uv(Vector2(uu[k], vv[k])); _st.add_vertex(q[k])

func _begin(ymin: float, ymax: float) -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shapes = []
	_ymin = ymin; _ymax = ymax

func _save(name: String, bush := false) -> void:
	_st.index()
	var mesh := _st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(TEX)
	mat.resource_name = name
	mesh.surface_set_material(0, mat)
	var root := Node3D.new(); root.name = name
	var mi := MeshInstance3D.new(); mi.name = "Mesh0"; mi.mesh = mesh
	if bush:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # низкий куст: тень не видна, проход теней дешевле
	root.add_child(mi); mi.owner = root
	if not _shapes.is_empty():
		var body := StaticBody3D.new(); body.name = "Body"; root.add_child(body); body.owner = root
		for b in _shapes:
			var cs := CollisionShape3D.new()
			if b[1] is Vector3:
				var bs := BoxShape3D.new(); bs.size = b[1]; cs.shape = bs
			else:
				var sh := CylinderShape3D.new(); sh.radius = b[1]; sh.height = b[2]; cs.shape = sh
			cs.position = b[0]
			body.add_child(cs); cs.owner = root
	var ps := PackedScene.new(); ps.pack(root)
	var aabb := mesh.get_aabb()
	print("%s: %s, треугольников %d, размер %.2f x %.2f x %.2f" % [name, error_string(ResourceSaver.save(ps, "res://assets/parts/%s.tscn" % name)),
		mesh.get_faces().size() / 3, aabb.size.x, aabb.size.y, aabb.size.z])

func _bush(name: String, band: float, s: float) -> void:
	_begin(0.0, 1.15 * s)
	_blob(Vector3(0, 0.55, 0) * s, Vector3(0.62, 0.55, 0.62) * s, band, 1.0)
	_blob(Vector3(0.48, 0.38, 0.15) * s, Vector3(0.42, 0.38, 0.42) * s, band, 2.0)
	_blob(Vector3(-0.42, 0.36, 0.25) * s, Vector3(0.40, 0.36, 0.40) * s, band, 3.0)
	_blob(Vector3(-0.05, 0.36, -0.45) * s, Vector3(0.42, 0.36, 0.42) * s, band, 4.0)
	_save(name, true)

func _cypress() -> void:
	_begin(0.3, 2.9)
	_trunk(Vector3(0, 0, 0), Vector3(0, 0.5, 0), 0.12, 0.1)
	_blob(Vector3(0, 0.95, 0), Vector3(0.6, 0.65, 0.6), DARK, 1.0)
	_blob(Vector3(0, 1.65, 0), Vector3(0.5, 0.6, 0.5), DARK, 2.0)
	_blob(Vector3(0, 2.3, 0), Vector3(0.34, 0.5, 0.34), DARK, 3.0)
	_shapes.append([Vector3(0, 0.6, 0), 0.35, 1.2])
	_save("veg_cypress")

func _tree() -> void:
	_begin(2.0, 5.6)
	_trunk(Vector3(0, 0, 0), Vector3(0.05, 2.6, 0), 0.24, 0.15)
	_trunk(Vector3(0.03, 2.0, 0), Vector3(0.75, 3.0, 0.2), 0.11, 0.07)
	_trunk(Vector3(0.03, 2.2, 0), Vector3(-0.6, 3.1, -0.3), 0.1, 0.07)
	_blob(Vector3(0, 3.7, 0), Vector3(1.35, 1.2, 1.35), LEAF, 1.0)
	_blob(Vector3(1.0, 3.25, 0.3), Vector3(0.9, 0.8, 0.9), LEAF, 2.0)
	_blob(Vector3(-0.95, 3.3, -0.35), Vector3(0.9, 0.85, 0.9), LEAF, 3.0)
	_blob(Vector3(0.1, 3.35, 1.0), Vector3(0.85, 0.75, 0.85), LEAF, 4.0)
	_blob(Vector3(0.2, 4.6, -0.2), Vector3(0.85, 0.75, 0.85), LEAF, 5.0)
	_shapes.append([Vector3(0, 1.2, 0), 0.25, 2.4])
	_save("veg_tree")

## Живая изгородь 6 x 0.85 x 1 м (как special:hedge): ряд сплюснутых комков листвы.
func _hedge() -> void:
	_begin(0.0, 0.95)
	for i in 7:
		var x := -2.55 + i * 0.85
		var k := 1.0 + 0.08 * sin(i * 2.3)
		_blob(Vector3(x, 0.45, 0), Vector3(0.72, 0.45 * k, 0.52), LEAF, float(i) + 1.0)
	_shapes.append([Vector3(0, 0.42, 0), Vector3(6.0, 0.85, 1.0)])
	_save("veg_hedge")

## Второе дерево: выше, крона овальная «облаком» — чтобы аллеи не были одинаковыми.
func _tree2() -> void:
	_begin(2.4, 6.6)
	_trunk(Vector3(0, 0, 0), Vector3(-0.05, 3.2, 0.05), 0.22, 0.13)
	_trunk(Vector3(0, 2.4, 0), Vector3(0.55, 3.5, -0.2), 0.1, 0.06)
	_blob(Vector3(0, 4.3, 0), Vector3(1.05, 1.55, 1.05), LEAF, 11.0)
	_blob(Vector3(0.7, 3.7, 0.35), Vector3(0.75, 0.8, 0.75), LEAF, 12.0)
	_blob(Vector3(-0.65, 3.9, -0.3), Vector3(0.75, 0.9, 0.75), LEAF, 13.0)
	_blob(Vector3(0.1, 5.5, 0.1), Vector3(0.7, 0.75, 0.7), LEAF, 14.0)
	_shapes.append([Vector3(0, 1.2, 0), 0.24, 2.4])
	_save("veg_tree2")
