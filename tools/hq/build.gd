extends SceneTree
## Мультяшное госздание (полиция, больница): 3 этажа, башня с витражом, портик, вертолётная площадка,
## спуск в подземную парковку. Текстуры — tools/hq/paint.py. Фасад — +Z, низ — y = 0.
## godot --headless -s tools/hq/build.gd -- police_station|hospital  -> assets/parts/<имя>.tscn

const BW := 3.5      # ширина секции фасада
const FH := 3.4      # высота этажа
const FLOORS := 3
const HOLE := Rect2(16.0, -6.0, 5.0, 14.5)      # спуск: x 16..21, z -6..8.5 (здесь в модели нет земли)

var UV: Dictionary
var NAME := "police_station"
var _st: SurfaceTool
var _rng := RandomNumberGenerator.new()

func R(name: String, f := Rect2(0, 0, 1, 1)) -> Rect2:
	var r: Array = UV[name]
	var w: float = r[2] - r[0]
	var h: float = r[3] - r[1]
	return Rect2(r[0] + w * f.position.x, r[1] + h * f.position.y, w * f.size.x, h * f.size.y)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		NAME = args[0]
	UV = JSON.parse_string(FileAccess.get_file_as_string("res://tools/hq/uv_%s.json" % NAME))
	_rng.seed = 7
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := FH * FLOORS                              # 10.2
	# ---------------- корпус: секции фасада
	_facade(Vector3(-15, 0, 6), Vector3(-4.5, 0, 6), Vector3(0, 0, 1), 3)
	_facade(Vector3(4.5, 0, 6), Vector3(15, 0, 6), Vector3(0, 0, 1), 3)
	_facade(Vector3(-15, 0, -8), Vector3(-15, 0, 6), Vector3(-1, 0, 0), 4)
	_facade(Vector3(15, 0, 6), Vector3(15, 0, -8), Vector3(1, 0, 0), 4)
	_facade(Vector3(15, 0, -8), Vector3(-15, 0, -8), Vector3(0, 0, -1), 9)
	_box(Vector3(0, top + 0.25, -1), Vector3(30.8, 0.5, 14.8), {"side": R("sw_blue"), "top": R("roof"), "bottom": R("sw_white")})
	_box(Vector3(0, top - 0.05, -1), Vector3(30.36, 0.12, 14.36), {"side": R("sw_white")})
	for p in [Vector3(-15, 0, 6), Vector3(15, 0, 6), Vector3(-15, 0, -8), Vector3(15, 0, -8)]:
		_box(Vector3(p.x, top / 2, p.z), Vector3(0.56, top, 0.56), {"side": R("sw_blue_l")})        # угловые пилястры
		_box(Vector3(p.x, 0.3, p.z), Vector3(0.7, 0.6, 0.7), {"side": R("sw_navy")})
	# ---------------- башня: низ — вход, 2–3 этаж — витраж, верх — надпись
	var TT := 12.6
	_quad(Vector3(-4.5, FH, 7), Vector3(4.5, FH, 7), Vector3(4.5, 0, 7), Vector3(-4.5, 0, 7), R("tower_ground"))
	for i in 6:
		for j in 4:
			var x0 := -4.5 + i * 1.5
			var y1 := top - j * 1.7
			_quad(Vector3(x0, y1, 7), Vector3(x0 + 1.5, y1, 7), Vector3(x0 + 1.5, y1 - 1.7, 7), Vector3(x0, y1 - 1.7, 7), R("glass_panel"))
	_quad(Vector3(-4.5, TT, 7), Vector3(4.5, TT, 7), Vector3(4.5, top, 7), Vector3(-4.5, top, 7), R("tower_top"))
	for sx in [-1.0, 1.0]:
		var x: float = sx * 4.5
		var lo := Vector3(x, 0, 6) if sx < 0 else Vector3(x, 0, 7)
		# боковины выступа башни
		if sx < 0:
			_quad(Vector3(x, TT, 1), Vector3(x, TT, 7), Vector3(x, 0, 7), Vector3(x, 0, 1), R("sw_cream"))
		else:
			_quad(Vector3(x, TT, 7), Vector3(x, TT, 1), Vector3(x, 0, 1), Vector3(x, 0, 7), R("sw_cream"))
		_box(Vector3(x, TT / 2, 7), Vector3(0.6, TT, 0.6), {"side": R("sw_blue_l")})
		_box(Vector3(x, 0.3, 7), Vector3(0.74, 0.6, 0.74), {"side": R("sw_navy")})
		_box(Vector3(sx * 3.95, 2.45, 7.17), Vector3(0.3, 0.46, 0.3), {"side": R("lamp")})        # синие фонари у входа
		_box(Vector3(sx * 3.95, 2.72, 7.17), Vector3(0.4, 0.08, 0.4), {"side": R("sw_navy")})
	_quad(Vector3(4.5, TT, 1), Vector3(-4.5, TT, 1), Vector3(-4.5, top, 1), Vector3(4.5, top, 1), R("sw_cream"))  # зад башни над крышей
	_box(Vector3(0, TT + 0.22, 4), Vector3(9.8, 0.44, 6.6), {"side": R("sw_blue"), "top": R("roof"), "bottom": R("sw_white")})
	_box(Vector3(0, TT + 0.44 + 0.9, 6.55), Vector3(4.8, 1.8, 0.5), {"front": R("badge"), "side": R("sw_cream"), "top": R("sw_blue")})
	_box(Vector3(0, TT + 0.44 + 1.88, 6.55), Vector3(5.0, 0.16, 0.62), {"side": R("sw_blue")})
	var fy := TT + 0.44 + 1.96
	_box(Vector3(0, fy + 1.3, 6.55), Vector3(0.09, 2.6, 0.09), {"side": R("sw_metal")})
	_box(Vector3(0, fy + 2.62, 6.55), Vector3(0.18, 0.18, 0.18), {"side": R("sw_gold")})
	_box(Vector3(0.7, fy + 2.1, 6.55), Vector3(1.3, 0.76, 0.04), {"front": R("flag"), "back": R("flag"), "side": R("sw_blue")})
	# ---------------- портик: подиум, ступени, колонны, козырёк, вывеска
	_tbox(Vector3(0, 0.225, 8.9), Vector3(12, 0.45, 3.8), R("stone"), 1.0, R("sw_stone"))
	_tbox(Vector3(0, 0.11, 11.15), Vector3(10, 0.22, 0.7), R("stone"), 1.0, R("sw_stone"))
	for cx in [-4.9, -1.7, 1.7, 4.9]:
		_box(Vector3(cx, 0.45 + 1.6, 10.3), Vector3(0.55, 3.2, 0.55), {"side": R("sw_white")})
		_box(Vector3(cx, 0.45 + 0.13, 10.3), Vector3(0.72, 0.26, 0.72), {"side": R("sw_navy")})
		_box(Vector3(cx, 3.65 - 0.09, 10.3), Vector3(0.72, 0.18, 0.72), {"side": R("sw_navy")})
	_box(Vector3(0, 3.85, 8.8), Vector3(11.6, 0.4, 4.0), {"side": R("sw_blue"), "top": R("sw_white"), "bottom": R("sw_white")})
	_box(Vector3(0, 4.05 + 0.58, 10.72), Vector3(8.0, 1.12, 0.24), {"front": R("sign"), "side": R("sw_blue")})
	# ---------------- крыша: вертолётная площадка, кондиционеры, будка выхода, антенна
	_box(Vector3(-9.0, top + 0.56, -1.2), Vector3(8.4, 0.12, 8.4), {"side": R("sw_grey"), "top": R("helipad")})
	for p in [Vector3(-9.0 - 4.3, 0, -1.2 - 4.3), Vector3(-9.0 + 4.3, 0, -1.2 - 4.3), Vector3(-9.0 - 4.3, 0, -1.2 + 4.3), Vector3(-9.0 + 4.3, 0, -1.2 + 4.3)]:
		_box(Vector3(p.x, top + 0.7, p.z), Vector3(0.2, 0.18, 0.2), {"side": R("sw_green")})
	_box(Vector3(9.5, top + 0.5 + 1.3, -4.5), Vector3(3.0, 2.6, 2.6), {"side": R("sw_cream"), "top": R("sw_blue")})
	_box(Vector3(9.5, top + 0.5 + 1.0, -3.18), Vector3(1.0, 2.0, 0.06), {"side": R("sw_blue")})
	_box(Vector3(5.6, top + 0.5 + 0.4, -5.2), Vector3(1.4, 0.8, 1.0), {"side": R("sw_metal"), "top": R("sw_grey")})
	_box(Vector3(12.4, top + 0.5 + 0.35, 1.5), Vector3(1.1, 0.7, 0.9), {"side": R("sw_metal"), "top": R("sw_grey")})
	_box(Vector3(12.0, top + 0.5 + 2.2, -6.0), Vector3(0.14, 4.4, 0.14), {"side": R("sw_grey")})
	_box(Vector3(12.0, top + 0.5 + 4.45, -6.0), Vector3(0.26, 0.26, 0.26), {"side": R("sw_red")})
	_box(Vector3(12.0, top + 0.5 + 3.0, -6.0), Vector3(0.9, 0.07, 0.07), {"side": R("sw_grey")})
	if NAME == "usb_hq":
		# УСБ: спутниковые тарелки и высокая мачта связи на крыше
		_dish(Vector3(3.5, top + 0.5, -5.0), 1.1, deg_to_rad(200.0))
		_dish(Vector3(6.6, top + 0.5, -5.6), 0.8, deg_to_rad(160.0))
		_dish(Vector3(13.0, top + 0.5, -1.0), 0.9, deg_to_rad(110.0))
		_box(Vector3(-2.5, top + 0.5 + 3.5, -5.5), Vector3(0.2, 7.0, 0.2), {"side": R("sw_grey")})
		for k in 3:
			_box(Vector3(-2.5, top + 0.5 + 2.5 + k * 1.6, -5.5), Vector3(1.4 - k * 0.35, 0.08, 0.08), {"side": R("sw_grey")})
		_box(Vector3(-2.5, top + 0.5 + 7.1, -5.5), Vector3(0.3, 0.3, 0.3), {"side": R("sw_red")})
	# ---------------- спуск в подземную парковку (справа от здания)
	_parking()
	_st.index()
	var mesh := _st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/models/city/%s.png" % NAME)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.resource_name = NAME
	mesh.surface_set_material(0, mat)
	var root := Node3D.new()
	root.name = NAME
	root.set_meta("ground_hole", HOLE)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh0"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root
	var body := StaticBody3D.new()
	body.name = "Body"
	root.add_child(body)
	body.owner = root
	var shapes := [[Vector3(0, top / 2, -1), Vector3(30, top, 14), 0.0], [Vector3(0, TT / 2, 6.5), Vector3(9, TT, 1), 0.0],
		[Vector3(0, 0.225, 8.9), Vector3(12, 0.45, 3.8), 0.0], [Vector3(0, 3.85, 8.8), Vector3(11.6, 0.4, 4.0), 0.0],
		# стены траншеи (уходят под землю: в земле над спуском вырезана дыра) и ворота парковки
		[Vector3(15.8, -1.25, 1.15), Vector3(0.4, 4.3, 14.7), 0.0], [Vector3(21.2, -1.25, 1.15), Vector3(0.4, 4.3, 14.7), 0.0],
		[Vector3(18.5, -1.2, -6.35), Vector3(5.8, 4.4, 0.7), 0.0]]
	for cx in [-4.9, -1.7, 1.7, 4.9]:
		shapes.append([Vector3(cx, 2.0, 10.3), Vector3(0.55, 3.2, 0.55), 0.0])
	# пандус: наклонная плита и ровный низ
	var ang := atan2(3.2, 9.5)
	shapes.append([Vector3(18.5, -1.6 - 0.1, 3.75), Vector3(5, 0.2, sqrt(9.5 * 9.5 + 3.2 * 3.2)), -ang])
	shapes.append([Vector3(18.5, -3.3, -3.5), Vector3(5, 0.2, 5), 0.0])
	for b in shapes:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[1]
		cs.shape = bs
		cs.transform = Transform3D(Basis(Vector3.RIGHT, b[2]), b[0])
		body.add_child(cs)
		cs.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	print(NAME, ": ", error_string(ResourceSaver.save(ps, "res://assets/parts/%s.tscn" % NAME)), ", треугольников ", mesh.get_faces().size() / 3)
	quit()

## Фасад из секций: от p0 до p1 (слева направо, если смотреть снаружи), n — наружу, nb — число секций.
func _facade(p0: Vector3, p1: Vector3, n: Vector3, nb: int) -> void:
	var t := (p1 - p0) / nb
	var bw := t.length()
	for i in nb:
		var a := p0 + t * i
		var b := a + t
		for f in FLOORS:
			var y0 := f * FH
			var tex: String
			if f == 0:
				tex = "bay_g1" if _rng.randf() < 0.35 else "bay_g0"
			else:
				var r := _rng.randf()
				tex = "bay_u2" if r < 0.18 else ("bay_u1" if r < 0.45 else "bay_u0")
			_quad(a + Vector3(0, y0 + FH, 0), b + Vector3(0, y0 + FH, 0), b + Vector3(0, y0, 0), a + Vector3(0, y0, 0), R(tex))
			# подоконник и (иногда) кондиционер
			var mid := (a + b) * 0.5
			var ww := (2.3 if f == 0 else 1.7) * bw / BW
			var sy := y0 + (0.7 if f == 0 else 0.9)
			var along := t.normalized()
			var size := Vector3(absf(along.x) * (ww + 0.3) + absf(n.x) * 0.22, 0.1, absf(along.z) * (ww + 0.3) + absf(n.z) * 0.22)
			_box(mid + n * 0.11 + Vector3(0, sy - 0.05, 0), size, {"side": R("sw_white")})
			if f > 0 and _rng.randf() < 0.22 and n.z <= 0.5:
				var ac := Vector3(absf(along.x) * 0.8 + absf(n.x) * 0.45, 0.5, absf(along.z) * 0.8 + absf(n.z) * 0.45)
				_box(mid + along * 0.55 + n * 0.23 + Vector3(0, y0 + 0.45, 0), ac, {"side": R("sw_metal"), "top": R("sw_grey")})

func _parking() -> void:
	var x0 := 16.0
	var x1 := 21.0
	var ztop := 8.5
	var zbot := -1.0
	var zend := -6.0
	var yb := -3.2
	# наклон: две плитки по ~5 м (стрелки вниз по склону), ровный низ
	var zm := (ztop + zbot) / 2
	var ym := yb / 2
	_quad(Vector3(x1, 0, ztop), Vector3(x0, 0, ztop), Vector3(x0, ym, zm), Vector3(x1, ym, zm), R("ramp"))
	# (порядок вершин: «верх» картинки — выше по склону; смотрим сверху, лицом вверх)
	_quad(Vector3(x1, ym, zm), Vector3(x0, ym, zm), Vector3(x0, yb, zbot), Vector3(x1, yb, zbot), R("ramp"))
	_quad(Vector3(x1, yb, zbot), Vector3(x0, yb, zbot), Vector3(x0, yb, zend), Vector3(x1, yb, zend), R("ramp"))
	# стены траншеи (бетон, плитками по 2.56 м)
	_tquad(Vector3(x0, 0, ztop), Vector3(x0, 0, zend), Vector3(x0, yb, zend), Vector3(x0, yb, ztop), R("concrete"), 2.56, 2.56)
	_tquad(Vector3(x1, 0, zend), Vector3(x1, 0, ztop), Vector3(x1, yb, ztop), Vector3(x1, yb, zend), R("concrete"), 2.56, 2.56)
	# парапеты над землёй с жёлто-чёрным верхом
	for px in [x0 - 0.2, x1 + 0.2]:
		_tbox(Vector3(px, 0.45, (ztop + zend - 0.4) / 2), Vector3(0.4, 0.9, ztop - zend + 0.4), R("concrete"), 2.56, R("hazard"))
	# портал ворот: косяки, перемычка, вывеска PARKING, глубина
	var zp := zend
	var ox0 := 16.6
	var ox1 := 20.4
	var oy1 := -0.7
	_tquad(Vector3(x0 - 0.4, 1.0, zp), Vector3(ox0, 1.0, zp), Vector3(ox0, yb, zp), Vector3(x0 - 0.4, yb, zp), R("concrete"), 2.56, 2.56)
	_tquad(Vector3(ox1, 1.0, zp), Vector3(x1 + 0.4, 1.0, zp), Vector3(x1 + 0.4, yb, zp), Vector3(ox1, yb, zp), R("concrete"), 2.56, 2.56)
	_quad(Vector3(ox0, 0.0, zp), Vector3(ox1, 0.0, zp), Vector3(ox1, oy1, zp), Vector3(ox0, oy1, zp), R("hazard"))
	_quad(Vector3(ox0, 1.0, zp), Vector3(ox1, 1.0, zp), Vector3(ox1, 0.0, zp), Vector3(ox0, 0.0, zp), R("park_head"))
	_box(Vector3((x0 + x1) / 2, 1.1, zp - 0.3), Vector3(x1 - x0 + 1.0, 0.2, 0.8), {"side": R("sw_blue"), "top": R("sw_white")})
	var zi := zp - 0.7
	_quad(Vector3(ox0, oy1, zi), Vector3(ox1, oy1, zi), Vector3(ox1, yb, zi), Vector3(ox0, yb, zi), R("park_inside"))
	_quad(Vector3(ox0, oy1, zp), Vector3(ox0, oy1, zi), Vector3(ox0, yb, zi), Vector3(ox0, yb, zp), R("sw_dark"))
	_quad(Vector3(ox1, oy1, zi), Vector3(ox1, oy1, zp), Vector3(ox1, yb, zp), Vector3(ox1, yb, zi), R("sw_dark"))
	_quad(Vector3(ox0, oy1, zi), Vector3(ox1, oy1, zi), Vector3(ox1, oy1, zp), Vector3(ox0, oy1, zp), R("sw_dark"))
	# шлагбаум и знак P у въезда
	_box(Vector3(x1 + 0.55, 0.55, ztop - 0.4), Vector3(0.36, 1.1, 0.36), {"side": R("sw_yellow"), "top": R("sw_dark")})
	_box(Vector3(x1 + 0.55, 1.15, ztop - 0.4), Vector3(0.5, 0.18, 0.5), {"side": R("sw_dark")})
	_box(Vector3((x0 + x1) / 2 + 0.25, 1.02, ztop - 0.4), Vector3(x1 - x0 - 0.3, 0.13, 0.13), {"front": R("barrier"), "back": R("barrier"), "side": R("sw_red"), "top": R("barrier"), "bottom": R("barrier")})
	_box(Vector3(x1 + 1.3, 1.35, ztop + 0.3), Vector3(0.1, 2.7, 0.1), {"side": R("sw_grey")})
	_box(Vector3(x1 + 1.3, 3.0, ztop + 0.3), Vector3(1.0, 1.0, 0.08), {"front": R("sign_p"), "back": R("sign_p"), "side": R("sw_blue")})
	# фонари вдоль спуска
	for z in [5.0, 0.0, -4.5]:
		_box(Vector3(x0 + 0.05, -1.0, z), Vector3(0.1, 0.18, 0.6), {"side": R("lamp")})
		_box(Vector3(x1 - 0.05, -1.0, z), Vector3(0.1, 0.18, 0.6), {"side": R("lamp")})

## Спутниковая тарелка: опора и наклонённая восьмиугольная чаша (видна с обеих сторон).
func _dish(base: Vector3, r: float, yaw: float) -> void:
	_box(base + Vector3(0, 0.15, 0), Vector3(0.7, 0.3, 0.7), {"side": R("sw_grey")})
	_box(base + Vector3(0, 0.3 + r * 0.6, 0), Vector3(0.12, r * 1.2, 0.12), {"side": R("sw_grey")})
	var c := base + Vector3(0, 0.3 + r * 1.3, 0)
	var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(-55.0))
	var n := 10
	var front := bs * Vector3(0, 0, 1)
	var cup := c - front * r * 0.25
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := c + bs * Vector3(cos(a0) * r, sin(a0) * r, 0)
		var p1 := c + bs * Vector3(cos(a1) * r, sin(a1) * r, 0)
		var w := R("sw_white")
		var g := R("sw_metal")
		_tri(cup, p0, p1, w.get_center(), w.get_center(), w.get_center())
		_tri(cup, p1, p0, g.get_center(), g.get_center(), g.get_center())
	_box(c + front * r * 0.45, Vector3(0.12, 0.12, 0.12), {"side": R("sw_grey")})

## Коробка; faces: front/back/left/right/top/bottom, иначе side.
func _box(c: Vector3, size: Vector3, faces: Dictionary) -> void:
	var h := size / 2
	var sd: Rect2 = faces.get("side", faces.get("front"))
	var f := func(k): return faces.get(k, sd)
	_quad(c + Vector3(-h.x, h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, h.z), f.call("front"))
	_quad(c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z), c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), f.call("back"))
	_quad(c + Vector3(h.x, h.y, h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, h.z), f.call("right"))
	_quad(c + Vector3(-h.x, h.y, -h.z), c + Vector3(-h.x, h.y, h.z), c + Vector3(-h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, -h.z), f.call("left"))
	_quad(c + Vector3(-h.x, h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z), f.call("top"))
	_quad(c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(-h.x, -h.y, -h.z), f.call("bottom"))

## Коробка с повторяющейся текстурой на боках (камень, бетон), tile — метров на повтор.
func _tbox(c: Vector3, size: Vector3, r: Rect2, tile: float, top_r: Rect2) -> void:
	var h := size / 2
	_tquad(c + Vector3(-h.x, h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, h.z), r, tile, tile)
	_tquad(c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z), c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), r, tile, tile)
	_tquad(c + Vector3(h.x, h.y, h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, h.z), r, tile, tile)
	_tquad(c + Vector3(-h.x, h.y, -h.z), c + Vector3(-h.x, h.y, h.z), c + Vector3(-h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, -h.z), r, tile, tile)
	_tquad(c + Vector3(-h.x, h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z), top_r, tile * 2, tile * 2)

## Четырёхугольник, покрытый плитками текстуры (последняя плитка — частичная).
func _tquad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: Rect2, tw: float, th: float) -> void:
	var lw := a.distance_to(b)
	var lh := a.distance_to(d)
	var nu := maxi(1, ceili(lw / tw - 0.01))
	var nv := maxi(1, ceili(lh / th - 0.01))
	for i in nu:
		for j in nv:
			var u0 := i * tw / lw
			var u1 := minf(1.0, (i + 1) * tw / lw)
			var v0 := j * th / lh
			var v1 := minf(1.0, (j + 1) * th / lh)
			var p := func(u, v): return a.lerp(b, u).lerp(d.lerp(c, u), v)
			var fr := Rect2(0, 0, (u1 - u0) * lw / tw, (v1 - v0) * lh / th)
			_quad(p.call(u0, v0), p.call(u1, v0), p.call(u1, v1), p.call(u0, v1), R_sub(r, fr))

func R_sub(r: Rect2, f: Rect2) -> Rect2:
	return Rect2(r.position + r.size * f.position, r.size * f.size)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: Rect2) -> void:
	var ua := r.position
	var ub := Vector2(r.end.x, r.position.y)
	var uc := r.end
	var ud := Vector2(r.position.x, r.end.y)
	_tri(a, b, c, ua, ub, uc)
	_tri(a, c, d, ua, uc, ud)

func _tri(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	var n := (c - a).cross(b - a).normalized()
	for p in [[a, ua], [b, ub], [c, uc]]:
		_st.set_normal(n)
		_st.set_uv(p[1])
		_st.add_vertex(p[0])
