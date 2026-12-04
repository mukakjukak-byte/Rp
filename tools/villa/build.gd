extends SceneTree
## Мультяшная вилла (особняк ОПГ): двухэтажный дом с черепичной крышей и колонным портиком, гараж,
## кованый забор с открытыми воротами, подъезд с фонтаном, бассейн, пальмы, живая изгородь.
## Участок x -17.5..17.5, z -17..17 (фасад +Z, ворота на z = 17). Текстуры — tools/villa/paint.py.
## godot --headless -s tools/villa/build.gd -- villa_1|villa_2|villa_3  -> assets/parts/<имя>.tscn

const FH := 3.6          # этаж
const BASE := 0.5        # цоколь (дом стоит выше земли)
const PX0 := -17.5
const PX1 := 17.5
const PZ0 := -17.0
const PZ1 := 17.0

var UV: Dictionary
var NAME := "villa_1"
var _st: SurfaceTool
var _xf := Transform3D.IDENTITY     # для повёрнутых деталей (створки ворот, листья пальм)
var _rng := RandomNumberGenerator.new()
var _shapes := []                   # [центр, размер, базис]

func R(name: String, f := Rect2(0, 0, 1, 1)) -> Rect2:
	var r: Array = UV[name]
	var w: float = r[2] - r[0]
	var h: float = r[3] - r[1]
	return Rect2(r[0] + w * f.position.x, r[1] + h * f.position.y, w * f.size.x, h * f.size.y)

func _init() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		NAME = OS.get_cmdline_user_args()[0]
	UV = JSON.parse_string(FileAccess.get_file_as_string("res://tools/villa/uv.json"))
	_rng.seed = 3
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ground()
	_house()
	_garage()
	_fence()
	_fountain(Vector3(0, 0, 8.6))
	_pool()
	for p in [[Vector3(-5.2, 0, 14.6), 6.4, 0.0], [Vector3(5.2, 0, 14.6), 6.9, 1.0], [Vector3(-16.0, 0, -1.2), 7.4, 2.0],
			[Vector3(-6.0, 0, 0.8), 6.0, 3.0], [Vector3(15.6, 0, 14.8), 6.6, 4.0], [Vector3(-15.8, 0, 15.2), 7.0, 5.0]]:
		_palm(p[0], p[1], p[2])
	for x in [-3.8, 3.8]:
		for z in [12.0, 4.8]:
			_lamp_post(Vector3(x * (1.0 if z > 10 else 1.75), 0, z))
	_st.index()
	var mesh := _st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/models/city/%s.png" % NAME)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.resource_name = NAME
	mesh.surface_set_material(0, mat)
	var root := Node3D.new()
	root.name = NAME
	var mi := MeshInstance3D.new()
	mi.name = "Mesh0"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root
	var body := StaticBody3D.new()
	body.name = "Body"
	root.add_child(body)
	body.owner = root
	for b in _shapes:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[1]
		cs.shape = bs
		cs.transform = Transform3D(b[2], b[0])
		body.add_child(cs)
		cs.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	print(NAME, ": ", error_string(ResourceSaver.save(ps, "res://assets/parts/%s.tscn" % NAME)), ", треугольников ", mesh.get_faces().size() / 3, ", коллизий ", _shapes.size())
	quit()

func _col(c: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	_shapes.append([c, size, basis])

# ============================================================ участок: газон и плитка
func _ground() -> void:
	var y := 0.03
	_tflat(Rect2(PX0, PZ0, PX1 - PX0, PZ1 - PZ0), y, R("grass"), 2.56)
	var yp := 0.06
	for r in [Rect2(-3.0, 13.2, 6.0, 3.8), Rect2(-6.6, 3.0, 13.2, 10.2), Rect2(-3.0, 1.9, 6.0, 1.1), Rect2(6.6, -4.0, 10.9, 9.0)]:
		_tflat(r, yp, R("paving"), 2.56)
	# бордюр вокруг площадки с фонтаном
	for b in [[Vector3(-6.7, 0.1, 8.1), Vector3(0.2, 0.2, 10.2)], [Vector3(0, 0.1, 13.3), Vector3(13.6, 0.2, 0.2)]]:
		_box(b[0] + Vector3(0, 0, 0), b[1], {"side": R("sw_white")})

## Плоский прямоугольник на высоте y, лицом вверх, плитками tile м.
func _tflat(r: Rect2, y: float, reg: Rect2, tile: float) -> void:
	_tquad(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y), reg, tile, tile, Vector3.UP)

# ============================================================ дом
const HX := 11.0
const HZ0 := -12.0
const HZ1 := -3.0
func _house() -> void:
	var top := BASE + FH * 2                        # 7.7
	# цоколь
	_tbox(Vector3(0, BASE / 2, (HZ0 + HZ1) / 2), Vector3(HX * 2 + 0.3, BASE, HZ1 - HZ0 + 0.3), R("stone"), 1.0, R("stone"))
	# фасад: крылья по 2 секции, в центре (за колоннами) — парадная дверь и 3 окна сверху
	_bays(Vector3(-HX, 0, HZ1), Vector3(-4.5, 0, HZ1), 2)
	_bays(Vector3(4.5, 0, HZ1), Vector3(HX, 0, HZ1), 2)
	_q(Vector3(-4.5, BASE + FH, HZ1), Vector3(4.5, BASE + FH, HZ1), Vector3(4.5, 0, HZ1), Vector3(-4.5, 0, HZ1), R("door"), Vector3(0, 0, 1))
	for i in 3:
		var x0 := -4.5 + i * 3.0
		_q(Vector3(x0, top, HZ1), Vector3(x0 + 3, top, HZ1), Vector3(x0 + 3, BASE + FH, HZ1), Vector3(x0, BASE + FH, HZ1), R("bay_u1" if i == 1 else "bay_u0"), Vector3(0, 0, 1))
	_bays(Vector3(-HX, 0, HZ0), Vector3(-HX, 0, HZ1), 3)
	_bays(Vector3(HX, 0, HZ1), Vector3(HX, 0, HZ0), 3)
	_bays(Vector3(HX, 0, HZ0), Vector3(-HX, 0, HZ0), 6)
	# межэтажный пояс и карниз
	_box(Vector3(0, BASE + FH, (HZ0 + HZ1) / 2), Vector3(HX * 2 + 0.24, 0.2, HZ1 - HZ0 + 0.24), {"side": R("sw_white"), "top": R("sw_white")})
	_box(Vector3(0, top - 0.05, (HZ0 + HZ1) / 2), Vector3(HX * 2 + 0.6, 0.3, HZ1 - HZ0 + 0.6), {"side": R("sw_white")})
	for p in [Vector3(-HX, 0, HZ1), Vector3(HX, 0, HZ1), Vector3(-HX, 0, HZ0), Vector3(HX, 0, HZ0)]:
		_box(Vector3(p.x, BASE + FH, p.z), Vector3(0.5, FH * 2, 0.5), {"side": R("sw_cream")})
	# вальмовая крыша
	var e := 0.75
	var ex0 := -HX - e
	var ex1 := HX + e
	var ez0 := HZ0 - e
	var ez1 := HZ1 + e
	var ridge := top + 3.0
	var half := (ez1 - ez0) / 2
	var rz := (ez0 + ez1) / 2
	var rx0 := ex0 + half
	var rx1 := ex1 - half
	var y0 := top + 0.1
	_roof(Vector3(ex0, y0, ez1), Vector3(ex1, y0, ez1), Vector3(rx1, ridge, rz), Vector3(rx0, ridge, rz), Vector3(0, 1, 1))
	_roof(Vector3(ex1, y0, ez0), Vector3(ex0, y0, ez0), Vector3(rx0, ridge, rz), Vector3(rx1, ridge, rz), Vector3(0, 1, -1))
	_roof(Vector3(ex0, y0, ez0), Vector3(ex0, y0, ez1), Vector3(rx0, ridge, rz), Vector3(rx0, ridge, rz), Vector3(-1, 1, 0))
	_roof(Vector3(ex1, y0, ez1), Vector3(ex1, y0, ez0), Vector3(rx1, ridge, rz), Vector3(rx1, ridge, rz), Vector3(1, 1, 0))
	# низ свеса и конёк
	_q(Vector3(ex0, y0, ez0), Vector3(ex1, y0, ez0), Vector3(ex1, y0, ez1), Vector3(ex0, y0, ez1), R("sw_white"), Vector3.DOWN)
	_box(Vector3(0, ridge + 0.06, rz), Vector3(rx1 - rx0 + 0.3, 0.16, 0.3), {"side": R("sw_roof")})
	# трубы
	for x in [-7.0, 7.5]:
		_box(Vector3(x, ridge - 0.2, rz - 1.6), Vector3(0.9, 2.2, 0.9), {"side": R("stone"), "top": R("sw_dark")})
		_box(Vector3(x, ridge + 0.95, rz - 1.6), Vector3(1.1, 0.16, 1.1), {"side": R("sw_white")})
	_col(Vector3(0, top / 2, (HZ0 + HZ1) / 2), Vector3(HX * 2 + 0.3, top, HZ1 - HZ0 + 0.3))
	_col(Vector3(0, top + 1.5, rz), Vector3(HX * 2, 3.0, HZ1 - HZ0))
	_portico(top)

func _portico(top: float) -> void:
	var pz1 := 0.9
	# пол портика и ступени
	_tbox(Vector3(0, BASE / 2, (HZ1 + pz1) / 2), Vector3(10.2, BASE, pz1 - HZ1), R("stone"), 1.0, R("stone"))
	_col(Vector3(0, BASE / 2, (HZ1 + pz1) / 2), Vector3(10.2, BASE, pz1 - HZ1))
	for k in 3:
		var h := BASE * (3 - k) / 3.0
		_tbox(Vector3(0, h / 2, pz1 + 0.35 + k * 0.35), Vector3(6.4 - k * 0.0, h, 0.35 + 0.01), R("stone"), 1.0, R("stone"))
		_col(Vector3(0, h / 2, pz1 + 0.35 + k * 0.35), Vector3(6.4, h, 0.35))
	# колонны (восьмигранные) с базой и капителью
	for cx in [-4.3, -1.5, 1.5, 4.3]:
		var c := Vector3(cx, 0, 0.2)
		_prism(c, 0.34, BASE + 0.3, top - 0.35, 10, R("sw_white"), R("sw_white"))
		_box(c + Vector3(0, BASE + 0.15, 0), Vector3(0.95, 0.3, 0.95), {"side": R("sw_white")})
		_box(c + Vector3(0, top - 0.2, 0), Vector3(0.95, 0.3, 0.95), {"side": R("sw_white")})
		_box(c + Vector3(0, top - 0.4, 0), Vector3(0.8, 0.12, 0.8), {"side": R("sw_gold")})
		_col(c + Vector3(0, top / 2, 0), Vector3(0.7, top, 0.7))
	# антаблемент и фронтон с короной
	_box(Vector3(0, top + 0.05, (HZ1 + pz1) / 2 - 0.05), Vector3(10.0, 0.5, pz1 - HZ1 + 0.3), {"side": R("sw_white"), "bottom": R("sw_cream")})
	var gy := top + 0.3
	var apex := gy + 2.2
	var zf := pz1 + 0.1
	_tri(Vector3(-4.9, gy, zf), Vector3(4.9, gy, zf), Vector3(0, apex, zf), Vector2(R("pediment").position.x, R("pediment").end.y), R("pediment").end, Vector2(R("pediment").get_center().x, R("pediment").position.y), Vector3(0, 0, 1))
	var zb := HZ1 - 0.2
	_roof(Vector3(-5.3, gy - 0.05, zf + 0.35), Vector3(-5.3, gy - 0.05, zb), Vector3(0, apex + 0.25, zb), Vector3(0, apex + 0.25, zf + 0.35), Vector3(-1, 2, 0))
	_roof(Vector3(5.3, gy - 0.05, zb), Vector3(5.3, gy - 0.05, zf + 0.35), Vector3(0, apex + 0.25, zf + 0.35), Vector3(0, apex + 0.25, zb), Vector3(1, 2, 0))
	_q(Vector3(-5.3, gy - 0.05, zf + 0.35), Vector3(0, apex + 0.25, zf + 0.35), Vector3(0, apex + 0.25, zf + 0.35), Vector3(-5.3, gy - 0.05, zf + 0.35), R("sw_white"), Vector3(0, 0, 1))
	# белая рамка фронтона
	var rl := Vector3(-4.9, gy, zf).distance_to(Vector3(0, apex, zf))
	for sx in [-1.0, 1.0]:
		var mid := Vector3(sx * 2.45, (gy + apex) / 2, zf + 0.08)
		var ang: float = atan2(apex - gy, 4.9) * -sx
		_xf = Transform3D(Basis(Vector3(0, 0, 1), ang), mid)
		_box(Vector3.ZERO, Vector3(rl + 0.2, 0.22, 0.2), {"side": R("sw_white")})
		_xf = Transform3D.IDENTITY
	# фонари у двери
	for sx in [-1.0, 1.0]:
		_box(Vector3(sx * 1.75, BASE + 2.4, HZ1 + 0.2), Vector3(0.32, 0.5, 0.32), {"side": R("lamp"), "top": R("sw_iron"), "bottom": R("sw_iron")})
		_box(Vector3(sx * 1.75, BASE + 2.72, HZ1 + 0.2), Vector3(0.42, 0.12, 0.42), {"side": R("sw_iron")})

## Секции фасада по 2 этажа: от p0 до p1 (слева направо снаружи).
func _bays(p0: Vector3, p1: Vector3, nb: int) -> void:
	var t := (p1 - p0) / nb
	var n := t.cross(Vector3.UP).normalized() * -1.0
	for i in nb:
		var a := p0 + t * i
		var b := a + t
		for f in 2:
			var y0 := BASE + f * FH if f == 1 else 0.0
			var y1 := BASE + (f + 1) * FH
			var lit := _rng.randf() < 0.3
			var tex := ("bay_g1" if lit else "bay_g0") if f == 0 else ("bay_u1" if lit else "bay_u0")
			if f == 0:
				# нижняя секция нарисована с цоколем 0.5 м — растягиваем на 0..4.1
				_q(a + Vector3(0, y1, 0), b + Vector3(0, y1, 0), b + Vector3(0, 0, 0), a + Vector3(0, 0, 0), R(tex), n)
			else:
				_q(a + Vector3(0, y1, 0), b + Vector3(0, y1, 0), b + Vector3(0, y0, 0), a + Vector3(0, y0, 0), R(tex), n)

## Скат крыши полосами (черепица рядами, без растяжки по высоте). bl, br — свес, tr, tl — конёк.
func _roof(bl: Vector3, br: Vector3, tr: Vector3, tl: Vector3, out: Vector3) -> void:
	var slant := bl.lerp(br, 0.5).distance_to(tl.lerp(tr, 0.5))
	var n := maxi(1, roundi(slant / 1.28))
	var wide := bl.distance_to(br)
	for i in n:
		var v0 := float(i) / n
		var v1 := float(i + 1) / n
		var a := bl.lerp(tl, v1)
		var b := br.lerp(tr, v1)
		var c := br.lerp(tr, v0)
		var d := bl.lerp(tl, v0)
		var w := maxf(a.distance_to(b), c.distance_to(d))
		var nu := maxi(1, roundi(w / 2.56))
		for j in nu:
			var u0 := float(j) / nu
			var u1 := float(j + 1) / nu
			_q(a.lerp(b, u0), a.lerp(b, u1), d.lerp(c, u1), d.lerp(c, u0), R("roof", Rect2(0, 0, 1, 0.5)), out)

# ============================================================ гараж
func _garage() -> void:
	var x0 := 11.0
	var x1 := 17.0
	var z0 := -11.0
	var z1 := -4.0
	var h := 3.9
	_q(Vector3(x0, h, z1), Vector3(x1, h, z1), Vector3(x1, 0, z1), Vector3(x0, 0, z1), R("stucco", Rect2(0, 0, 1, 0.6)), Vector3(0, 0, 1))
	var gw := 4.6
	var gx := (x0 + x1) / 2
	_q(Vector3(gx - gw / 2, 2.9, z1 + 0.02), Vector3(gx + gw / 2, 2.9, z1 + 0.02), Vector3(gx + gw / 2, 0.02, z1 + 0.02), Vector3(gx - gw / 2, 0.02, z1 + 0.02), R("garage"), Vector3(0, 0, 1))
	_box(Vector3(gx, 3.05, z1 + 0.1), Vector3(gw + 0.5, 0.3, 0.2), {"side": R("sw_white")})
	_tquad(Vector3(x1, h, z1), Vector3(x1, h, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), R("stucco"), 2.56, 2.56, Vector3(1, 0, 0))
	_tquad(Vector3(x1, h, z0), Vector3(x0, h, z0), Vector3(x0, 0, z0), Vector3(x1, 0, z0), R("stucco"), 2.56, 2.56, Vector3(0, 0, -1))
	_box(Vector3((x0 + x1) / 2, h + 0.15, (z0 + z1) / 2), Vector3(x1 - x0 + 0.4, 0.3, z1 - z0 + 0.4), {"side": R("sw_white"), "top": R("sw_grey")})
	for p in [Vector3(x1, 0, z1), Vector3(x1, 0, z0)]:
		_box(Vector3(p.x, h / 2, p.z), Vector3(0.4, h, 0.4), {"side": R("sw_cream")})
	_box(Vector3(gx, 3.55, z1 + 0.12), Vector3(0.34, 0.34, 0.06), {"side": R("lamp")})
	_col(Vector3((x0 + x1) / 2, h / 2, (z0 + z1) / 2), Vector3(x1 - x0, h, z1 - z0))

# ============================================================ забор, ворота, изгородь
func _fence() -> void:
	var gate := 3.4
	_fence_run(Vector3(PX0, 0, PZ1), Vector3(-gate, 0, PZ1))
	_fence_run(Vector3(gate, 0, PZ1), Vector3(PX1, 0, PZ1))
	_fence_run(Vector3(PX1, 0, PZ1), Vector3(PX1, 0, PZ0))
	_fence_run(Vector3(PX1, 0, PZ0), Vector3(PX0, 0, PZ0))
	_fence_run(Vector3(PX0, 0, PZ0), Vector3(PX0, 0, PZ1))
	# столбы ворот с фонарями и коронами
	for sx in [-1.0, 1.0]:
		var c := Vector3(sx * (gate + 0.05), 0, PZ1)
		_tbox(c + Vector3(0, 1.6, 0), Vector3(1.0, 3.2, 1.0), R("stone"), 1.0, R("stone"))
		_box(c + Vector3(0, 3.28, 0), Vector3(1.2, 0.16, 1.2), {"side": R("sw_white")})
		_box(c + Vector3(0, 1.9, 0.51), Vector3(0.7, 0.7, 0.02), {"front": R("crest"), "side": R("sw_iron")})
		_box(c + Vector3(0, 3.62, 0), Vector3(0.4, 0.52, 0.4), {"side": R("lamp"), "top": R("sw_iron"), "bottom": R("sw_iron")})
		_box(c + Vector3(0, 3.94, 0), Vector3(0.52, 0.12, 0.52), {"side": R("sw_iron")})
		_col(c + Vector3(0, 1.6, 0), Vector3(1.0, 3.2, 1.0))
		# створка ворот открыта внутрь участка
		var hinge := Vector3(sx * (gate - 0.5), 0, PZ1)
		var ang: float = sx * deg_to_rad(-72.0)
		_xf = Transform3D(Basis(Vector3.UP, ang), hinge)
		_gate_leaf(sx * -1.0, gate - 0.5)
		_col(_xf * Vector3(-sx * (gate - 0.5) / 2, 1.3, 0), Vector3(gate - 0.5, 2.6, 0.12), _xf.basis)
		_xf = Transform3D.IDENTITY
	# живая изгородь вдоль забора изнутри
	for r in [Rect2(PX0 + 0.4, PZ0 + 0.4, PX1 - PX0 - 0.8, 1.1), Rect2(PX0 + 0.4, PZ0 + 1.5, 1.1, 16.5), Rect2(PX1 - 1.5, PZ0 + 1.5, 1.1, 4.3),
			Rect2(PX1 - 1.5, 5.6, 1.1, 10.9), Rect2(PX0 + 0.4, 10.0, 1.1, 6.5)]:
		var c := Vector3(r.get_center().x, 0.95, r.get_center().y)
		_tbox(c, Vector3(r.size.x, 1.9, r.size.y), R("hedge"), 2.56, R("hedge"))
		_col(c, Vector3(r.size.x, 1.9, r.size.y))

## Кованый забор: каменный низ, чёрные прутья с золотыми пиками, столбы.
func _fence_run(a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	var dir := (b - a) / len
	var side := dir.cross(Vector3.UP)
	var along := Vector3(absf(dir.x), 0, absf(dir.z))
	var across := Vector3(absf(side.x), 0, absf(side.z))
	var mid := (a + b) / 2
	_tbox(mid + Vector3(0, 0.3, 0), along * len + across * 0.45 + Vector3(0, 0.6, 0), R("stone"), 1.0, R("sw_white"))
	_box(mid + Vector3(0, 2.25, 0), along * len + across * 0.08 + Vector3(0, 0.08, 0), {"side": R("sw_iron")})
	_box(mid + Vector3(0, 0.95, 0), along * len + across * 0.06 + Vector3(0, 0.06, 0), {"side": R("sw_iron")})
	var nb := int(len / 0.3)
	for i in nb:
		var p := a + dir * ((i + 0.5) * len / nb)
		_bar(p + Vector3(0, 0.6, 0), 1.7, 0.05, R("sw_iron"))
		if i % 2 == 0:
			_bar(p + Vector3(0, 2.3, 0), 0.16, 0.1, R("sw_gold"))
	var np := maxi(1, roundi(len / 4.0))
	for i in np + 1:
		var p := a + dir * (i * len / np)
		_tbox(p + Vector3(0, 1.3, 0), Vector3(0.6, 2.6, 0.6), R("stone"), 1.0, R("stone"))
		_box(p + Vector3(0, 2.66, 0), Vector3(0.72, 0.12, 0.72), {"side": R("sw_white")})
		_prism(p + Vector3(0, 0, 0), 0.16, 2.72, 3.0, 8, R("sw_gold"), R("sw_gold"))
	_col(mid + Vector3(0, 1.25, 0), along * len + across * 0.45 + Vector3(0, 2.5, 0))

## Створка ворот в своих координатах: петля в (0,0,0), створка уходит по x в сторону dir.
func _gate_leaf(dir: float, w: float) -> void:
	var c := Vector3(dir * w / 2, 0, 0)
	for y in [0.25, 1.4, 2.5]:
		_box(c + Vector3(0, y, 0), Vector3(w, 0.1, 0.08), {"side": R("sw_iron")})
	for k in [0.0, 1.0]:
		_box(Vector3(dir * w * k, 1.35, 0), Vector3(0.1, 2.7, 0.1), {"side": R("sw_iron")})
	var nb := int(w / 0.22)
	for i in nb:
		var x := dir * (i + 0.5) * w / nb
		var hh := 2.6 + 0.35 * sin(PI * (i + 0.5) / nb) if dir > 0 else 2.6 + 0.35 * sin(PI * (i + 0.5) / nb)
		_box(Vector3(x, (0.2 + hh) / 2, 0), Vector3(0.045, hh - 0.2, 0.045), {"side": R("sw_iron")})
		_box(Vector3(x, hh + 0.06, 0), Vector3(0.09, 0.14, 0.09), {"side": R("sw_gold")})
	_box(c + Vector3(0, 1.4, 0), Vector3(0.75, 0.75, 0.1), {"front": R("crest"), "back": R("crest"), "side": R("sw_gold")})

# ============================================================ фонтан, бассейн, пальмы, фонари
func _fountain(c: Vector3) -> void:
	_prism(c, 2.5, 0.0, 0.6, 12, R("stone"), R("sw_white"), 1.0)
	_disc(c + Vector3(0, 0.5, 0), 2.2, 12, R("water"))
	_prism(c, 0.4, 0.5, 1.4, 8, R("sw_white"), R("sw_white"))
	_prism(c, 1.25, 1.4, 1.62, 12, R("sw_white"), R("sw_white"))
	_disc(c + Vector3(0, 1.63, 0), 1.08, 12, R("water"))
	_prism(c, 0.16, 1.62, 2.4, 8, R("sw_white"), R("sw_white"))
	_prism(c, 0.5, 2.4, 2.52, 10, R("sw_white"), R("sw_white"))
	_prism(c, 0.18, 2.52, 2.86, 8, R("sw_gold"), R("sw_gold"))
	_col(c + Vector3(0, 0.3, 0), Vector3(4.6, 0.6, 4.6))
	_col(c + Vector3(0, 1.4, 0), Vector3(0.8, 2.8, 0.8))

func _pool() -> void:
	var r := Rect2(-15.8, 1.0, 8.8, 7.6)
	var h := 0.42
	var w := 0.5
	var cx := r.get_center().x
	var cz := r.get_center().y
	for b in [[Vector3(cx, h / 2, r.position.y - w / 2), Vector3(r.size.x + 2 * w, h, w)], [Vector3(cx, h / 2, r.end.y + w / 2), Vector3(r.size.x + 2 * w, h, w)],
			[Vector3(r.position.x - w / 2, h / 2, cz), Vector3(w, h, r.size.y)], [Vector3(r.end.x + w / 2, h / 2, cz), Vector3(w, h, r.size.y)]]:
		_box(b[0], b[1], {"side": R("pool_edge"), "top": R("sw_white")})
	_tflat(r, h - 0.08, R("water"), 2.56)
	_col(Vector3(cx, (h - 0.08) / 2, cz), Vector3(r.size.x + 2 * w, h - 0.08, r.size.y + 2 * w))
	# лесенка
	for dx in [-0.3, 0.3]:
		_box(Vector3(r.end.x - 1.2 + dx, h + 0.45, r.position.y + 0.05), Vector3(0.06, 0.9, 0.06), {"side": R("sw_chrome")})
		_box(Vector3(r.end.x - 1.2 + dx, h + 0.88, r.position.y + 0.22), Vector3(0.06, 0.06, 0.4), {"side": R("sw_chrome")})
	# шезлонги и зонт на газоне у бассейна
	for x in [-14.6, -12.4, -10.2]:
		var z := 10.6
		_box(Vector3(x, 0.32, z), Vector3(0.75, 0.12, 1.9), {"side": R("sw_white"), "top": R("stripes")})
		for p in [Vector3(-0.3, 0, -0.8), Vector3(0.3, 0, -0.8), Vector3(-0.3, 0, 0.8), Vector3(0.3, 0, 0.8)]:
			_box(Vector3(x, 0.13, z) + p, Vector3(0.06, 0.26, 0.06), {"side": R("sw_white")})
		_xf = Transform3D(Basis(Vector3(1, 0, 0), deg_to_rad(-55)), Vector3(x, 0.5, z - 0.92))
		_box(Vector3(0, 0, 0.35), Vector3(0.75, 0.1, 0.8), {"side": R("sw_white"), "top": R("stripes")})
		_xf = Transform3D.IDENTITY
		_col(Vector3(x, 0.3, z), Vector3(0.75, 0.6, 1.9))
	var u := Vector3(-8.6, 0, 11.6)
	_prism(u, 0.05, 0.0, 2.6, 6, R("sw_white"), R("sw_white"))
	_cone(u + Vector3(0, 2.2, 0), 1.6, 0.55, 8, R("stripes"))
	_box(Vector3(-8.6, 0.38, 11.6), Vector3(0.8, 0.06, 0.8), {"side": R("sw_white")})
	_col(u + Vector3(0, 1.3, 0), Vector3(0.2, 2.6, 0.2))

func _palm(base: Vector3, h: float, seed_v: float) -> void:
	_rng.seed = int(seed_v * 101 + 7)
	var lean := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized() * 0.9
	var segs := 7
	var prev := base
	for i in segs:
		var t1 := float(i + 1) / segs
		var p := base + Vector3(0, h * t1, 0) + lean * t1 * t1
		var r := lerpf(0.3, 0.18, t1)
		_prism_between(prev, p, r, 7, R("trunk"))
		prev = p
	var top := prev
	_col(base + Vector3(lean.x * 0.4, h / 2, lean.z * 0.4), Vector3(0.6, h, 0.6))
	for k in 3:
		var a := TAU * k / 3.0
		_prism(top + Vector3(cos(a) * 0.22, -0.35, sin(a) * 0.22), 0.14, 0.0, 0.26, 6, R("sw_coco"), R("sw_coco"))
	var nl := 8
	for k in nl:
		var yaw := TAU * k / nl + _rng.randf() * 0.3
		var droop := deg_to_rad(_rng.randf_range(18, 34))
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), -droop)
		_xf = Transform3D(b, top)
		_box(Vector3(1.35, 0, 0), Vector3(2.7, 0.06, 0.75), {"side": R("sw_green"), "top": R("leaf"), "bottom": R("leaf")})
		_xf = Transform3D(b * Basis(Vector3(0, 0, 1), -0.5), top + b * Vector3(2.6, 0, 0))
		_box(Vector3(0.6, 0, 0), Vector3(1.2, 0.05, 0.55), {"side": R("sw_green"), "top": R("leaf"), "bottom": R("leaf")})
		_xf = Transform3D.IDENTITY

func _lamp_post(p: Vector3) -> void:
	_prism(p, 0.2, 0.0, 0.3, 8, R("sw_iron"), R("sw_iron"))
	_prism(p, 0.07, 0.3, 2.9, 6, R("sw_iron"), R("sw_iron"))
	_box(p + Vector3(0, 3.15, 0), Vector3(0.36, 0.5, 0.36), {"side": R("lamp"), "top": R("sw_iron"), "bottom": R("sw_iron")})
	_box(p + Vector3(0, 3.46, 0), Vector3(0.5, 0.12, 0.5), {"side": R("sw_iron")})
	_prism(p + Vector3(0, 3.52, 0), 0.06, 0.0, 0.16, 6, R("sw_gold"), R("sw_gold"))
	_col(p + Vector3(0, 1.5, 0), Vector3(0.3, 3.0, 0.3))

# ============================================================ примитивы
## Многогранная призма (колонна, чаша): бока side, крышка top. tile>0 — бока плитками по tile м.
func _prism(c: Vector3, r: float, y0: float, y1: float, n: int, side: Rect2, top: Rect2, tile := 0.0) -> void:
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := c + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := c + Vector3(cos(a1) * r, 0, sin(a1) * r)
		var out := Vector3(cos((a0 + a1) / 2), 0, sin((a0 + a1) / 2))
		var a := p1 + Vector3(0, y1, 0)
		var b := p0 + Vector3(0, y1, 0)
		var cc := p0 + Vector3(0, y0, 0)
		var d := p1 + Vector3(0, y0, 0)
		if tile > 0:
			_tquad(a, b, cc, d, side, tile, tile, out)
		else:
			_q(a, b, cc, d, side, out)
		_tri(c + Vector3(0, y1, 0), p0 + Vector3(0, y1, 0), p1 + Vector3(0, y1, 0), top.get_center(), top.position, Vector2(top.end.x, top.position.y), Vector3.UP)

func _prism_between(a: Vector3, b: Vector3, r: float, n: int, side: Rect2) -> void:
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3(0, 0, 1)).normalized()
	if u.length() < 0.1:
		u = Vector3.RIGHT
	var v := ax.cross(u)
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var o0 := (u * cos(a0) + v * sin(a0)) * r
		var o1 := (u * cos(a1) + v * sin(a1)) * r
		var out := (o0 + o1).normalized()
		var s := Rect2(side.position.x + side.size.x * i / n, side.position.y, side.size.x / n, side.size.y * 0.3)
		_q(b + o0 * 0.92, b + o1 * 0.92, a + o1, a + o0, s, out)

func _disc(c: Vector3, r: float, n: int, reg: Rect2) -> void:
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var uv := func(a): return reg.get_center() + Vector2(cos(a), sin(a)) * reg.size * 0.5
		_tri(c, c + Vector3(cos(a0) * r, 0, sin(a0) * r), c + Vector3(cos(a1) * r, 0, sin(a1) * r), reg.get_center(), uv.call(a0), uv.call(a1), Vector3.UP)

func _cone(base: Vector3, r: float, h: float, n: int, reg: Rect2) -> void:
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := base + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := base + Vector3(cos(a1) * r, 0, sin(a1) * r)
		var u0 := reg.position.x + reg.size.x * (i % 2) * 0.5
		var tip := base + Vector3(0, h, 0)
		_tri(tip, p0, p1, Vector2(u0 + reg.size.x * 0.25, reg.position.y), Vector2(u0, reg.end.y), Vector2(u0 + reg.size.x * 0.5, reg.end.y), Vector3.UP)
		_tri(base, p1, p0, reg.get_center(), reg.get_center(), reg.get_center(), Vector3.DOWN)

## Пруток: 4 боковые грани без крышек (их не видно), низ в p.
func _bar(p: Vector3, h: float, t: float, r: Rect2) -> void:
	var e := t / 2
	for k in 4:
		var a := Vector3(cos(PI / 2 * k + PI / 4), 0, sin(PI / 2 * k + PI / 4)) * e * sqrt(2.0)
		var b := Vector3(cos(PI / 2 * (k + 1) + PI / 4), 0, sin(PI / 2 * (k + 1) + PI / 4)) * e * sqrt(2.0)
		_q(p + b + Vector3(0, h, 0), p + a + Vector3(0, h, 0), p + a, p + b, r, (a + b).normalized())

## Коробка; faces: front/back/left/right/top/bottom, иначе side.
func _box(c: Vector3, size: Vector3, faces: Dictionary) -> void:
	var h := size / 2
	var sd: Rect2 = faces.get("side", faces.get("front"))
	var f := func(k): return faces.get(k, sd)
	_q(c + Vector3(-h.x, h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, h.z), f.call("front"), Vector3(0, 0, 1))
	_q(c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z), c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), f.call("back"), Vector3(0, 0, -1))
	_q(c + Vector3(h.x, h.y, h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, h.z), f.call("right"), Vector3(1, 0, 0))
	_q(c + Vector3(-h.x, h.y, -h.z), c + Vector3(-h.x, h.y, h.z), c + Vector3(-h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, -h.z), f.call("left"), Vector3(-1, 0, 0))
	_q(c + Vector3(-h.x, h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z), f.call("top"), Vector3.UP)
	_q(c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(-h.x, -h.y, -h.z), f.call("bottom"), Vector3.DOWN)

## Коробка с плитками на боках и крышке.
func _tbox(c: Vector3, size: Vector3, r: Rect2, tile: float, top_r: Rect2) -> void:
	var h := size / 2
	_tquad(c + Vector3(-h.x, h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, h.z), r, tile, tile, Vector3(0, 0, 1))
	_tquad(c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z), c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), r, tile, tile, Vector3(0, 0, -1))
	_tquad(c + Vector3(h.x, h.y, h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, h.z), r, tile, tile, Vector3(1, 0, 0))
	_tquad(c + Vector3(-h.x, h.y, -h.z), c + Vector3(-h.x, h.y, h.z), c + Vector3(-h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, -h.z), r, tile, tile, Vector3(-1, 0, 0))
	_tquad(c + Vector3(-h.x, h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z), top_r, tile * 2, tile * 2, Vector3.UP)

## Четырёхугольник плитками (последняя — частичная).
func _tquad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: Rect2, tw: float, th: float, out: Vector3) -> void:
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
			_q(p.call(u0, v0), p.call(u1, v0), p.call(u1, v1), p.call(u0, v1), Rect2(r.position, r.size * fr.size), out)

## Четырёхугольник a-b-c-d (верх-лево, верх-право, низ-право, низ-лево) с текстурой r; лицом к out.
func _q(a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: Rect2, out: Vector3) -> void:
	var ua := r.position
	var ub := Vector2(r.end.x, r.position.y)
	var uc := r.end
	var ud := Vector2(r.position.x, r.end.y)
	_tri(a, b, c, ua, ub, uc, out)
	_tri(a, c, d, ua, uc, ud, out)

func _tri(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, out: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-10:
		return
	if n.dot(out) < 0:          # разворачиваем, чтобы смотрел наружу
		var t := b; b = c; c = t
		var tu := ub; ub = uc; uc = tu
		n = -n
	n = (_xf.basis * n).normalized()
	for p in [[a, ua], [b, ub], [c, uc]]:
		_st.set_normal(n)
		_st.set_uv(p[1])
		_st.add_vertex(_xf * p[0])
