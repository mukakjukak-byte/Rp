class_name GangHQ
extends Node3D
## Интерьер базы ОПГ «Северные» — два этажа, всё одной сеткой с атласом assets/textures/interior_atlas.png
## (tools/make_interior_atlas.py), свет — в шейдере assets/shaders/interior.gdshader (лампы — массив пятен).
## 1 этаж: проходная с охраной, качалка, большой зал (второй свет, ковёр на стене, диваны, ТВ, бильярд,
##         люстра), бар с кухней, кассовая комната с сейфом. Лестница вдоль западной стены.
## 2 этаж: галерея над залом, комната отдыха (карты, нарды, дартс), кабинет главного, переговорная.
## Координаты локальные: x — восток, z — юг, пол первого этажа y = 0. Вход — железная дверь на юге.

const ATLAS := preload("res://assets/textures/interior_atlas.png")
const SHADER := preload("res://assets/shaders/interior.gdshader")

# ячейки атласа (номер = строка * 8 + столбец)
const C_WHITE := 0; const C_PARQ := 1; const C_CHECK := 2; const C_DAMASK := 3; const C_PANEL := 4; const C_BRICK := 5
const C_CONC := 6; const C_RUG := 7; const C_WCARPET := 8; const C_LEATHER := 9; const C_FABRIC := 10; const C_WOOD := 11
const C_METAL := 12; const C_CEIL := 13; const C_WIN := 14; const C_DOOR := 15; const C_DOOR_STEEL := 16
const C_LANDSCAPE := 17; const C_PORTRAIT := 18; const C_POSTER := 19; const C_TV := 20; const C_CCTV := 21
const C_BOOKS := 22; const C_BOTTLES := 23; const C_MONEY := 24; const C_MONEY_SIDE := 25; const C_FELT := 26
const C_CARDS := 27; const C_MAP := 28; const C_EMBLEM := 29; const C_RADIATOR := 30; const C_TILES := 31
const C_MARBLE := 32; const C_AQUA := 33; const C_CLOCK := 34; const C_CALENDAR := 35; const C_MAT := 36
const C_CARTON := 37; const C_CRATE := 38; const C_NEWS := 39; const C_LAMP := 40; const C_SAFE := 41
const C_DARTS := 42; const C_LEAVES := 43; const C_CORK := 44; const C_VENT := 45; const C_EXIT := 46
const C_BAG := 47; const C_NARDY := 48; const C_KSHELF := 49; const C_BARSIGN := 50; const C_CHALK := 51
const C_PLATE := 52; const C_STUCCO := 53; const C_RUG2 := 54; const C_DAMASK2 := 55

const WHITE := Color(1, 1, 1)
const INK := Color(0.2, 0.16, 0.28)
const TRIM := Color(0.97, 0.95, 0.9)
const WALNUT := Color(0.52, 0.32, 0.2)
const OAK := Color(0.86, 0.64, 0.42)
const DARK := Color(0.26, 0.25, 0.3)
const STEEL := Color(0.62, 0.64, 0.7)
const GOLD := Color(0.93, 0.75, 0.3)
const GLOW := Color(1, 1, 1, 0)
const LEATHER_BLACK := Color(0.44, 0.4, 0.42)
const LEATHER_BROWN := Color(0.62, 0.36, 0.22)
const LEATHER_RED := Color(0.66, 0.2, 0.2)

# размеры: внешние стены по контуру ±11 x ±8 (толщина 0.3), этажи
const HX := 11.0
const HZ := 8.0
const IX := 10.85     # внутренняя грань наружных стен
const IZ := 7.85
const H1 := 3.6       # потолок первого этажа
const F2 := 3.9       # пол второго
const H2 := 7.4       # потолок второго
const WT := 0.2       # перегородки

var _st: SurfaceTool
var _zones: Array[SurfaceTool] = []   # 0 — зал с галереей, 1/2 — запад 1/2 этаж, 3/4 — восток 1/2 этаж
var _body: StaticBody3D
var _lamps: Array[Vector4] = []
var _tris := 0
var spawn := Vector3(-8.0, 0.1, 6.4)   # у входной двери, лицом в проходную

# стили стен: полосы [верх полосы, ячейка, цвет, тайл] снизу вверх; + молдинги
var S_LOBBY: Array
var S_HALL: Array
var S_GYM: Array
var S_BAR: Array
var S_KITCHEN: Array
var S_CASH: Array
var S_REST: Array
var S_BOSS: Array
var S_MEET: Array
var S_HALL2: Array

func _init() -> void:
	var green := Color(0.56, 0.7, 0.58)
	var wine := Color(0.76, 0.5, 0.5)
	var cream := Color(1.0, 0.95, 0.84)
	var navy := Color(0.7, 0.74, 0.84)
	S_LOBBY = [[1.1, C_PANEL, WHITE, 1.0], [9.0, C_DAMASK, green, 0.62]]
	S_HALL = [[1.2, C_PANEL, WHITE, 1.0], [9.0, C_DAMASK, wine, 0.66]]
	S_HALL2 = [[1.0, C_PANEL, WHITE, 1.0], [9.0, C_DAMASK, wine, 0.66]]
	S_GYM = [[1.3, C_CONC, Color(0.55, 0.68, 0.86), 1.6], [9.0, C_CONC, Color(0.97, 0.97, 0.95), 1.6]]
	S_BAR = [[9.0, C_BRICK, WHITE, 1.4]]
	S_KITCHEN = [[1.0, C_PANEL, Color(0.9, 0.85, 0.8), 1.0], [1.7, C_TILES, WHITE, 1.0], [9.0, C_DAMASK2, WHITE, 0.6]]
	S_CASH = [[1.2, C_CONC, Color(0.62, 0.66, 0.62), 1.6], [9.0, C_CONC, Color(0.92, 0.92, 0.88), 1.6]]
	S_REST = [[1.0, C_PANEL, Color(1.05, 1.0, 0.95), 1.0], [9.0, C_DAMASK2, cream, 0.6]]
	S_BOSS = [[1.25, C_PANEL, WHITE, 1.0], [9.0, C_DAMASK, Color(0.66, 0.42, 0.4), 0.6]]
	S_MEET = [[1.1, C_PANEL, WHITE, 1.0], [9.0, C_DAMASK, navy, 0.62]]

func _ready() -> void:
	if get_child_count() == 0:
		build()

func build() -> void:
	for i in 5:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_zones.append(st)
	_st = _zones[0]
	_body = StaticBody3D.new()
	_body.name = "HQBody"
	add_child(_body)
	_shell()
	_stairs()
	_lobby()
	_gym()
	_hall()
	_bar()
	_cash_room()
	_gallery()
	_rest_room()
	_boss_office()
	_meeting_room()
	_doors()
	_commit()

## Зона по точке: каждая зона — своя поверхность со своими лампами (свет не «течёт» сквозь стены,
## а шейдер перебирает только лампы своей комнаты — на телефоне это главное).
func _zone(c: Vector3) -> int:
	if c.x > -5.0 and c.x < 4.0:
		return 0
	var up := 1 if c.y > F2 - 0.05 else 0
	return (1 if c.x <= -5.0 else 3) + up

func _commit() -> void:
	var mesh := ArrayMesh.new()
	var counts := []
	for zi in _zones.size():
		var arr := PackedVector4Array()
		for l in _lamps:
			if _zone(Vector3(l.x, l.y, l.z)) == zi:
				arr.append(l)
		var st := _zones[zi]
		st.index()
		var before := mesh.get_surface_count()
		st.commit(mesh)
		if mesh.get_surface_count() == before:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("atlas", ATLAS)
		mat.set_shader_parameter("lamps", arr)
		mat.set_shader_parameter("lamp_count", arr.size())
		mesh.surface_set_material(before, mat)
		counts.append(arr.size())
	print("GangHQ: ламп по зонам ", counts)
	var mi := MeshInstance3D.new()
	mi.name = "Interior"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # внутри солнца нет: персонаж освещён ровно
	add_child(mi)
	print("GangHQ: треугольников %d, ламп %d, форм коллизии %d" % [_tris, _lamps.size(), _body.get_child_count()])

# ======================================================================= примитивы
func _vtx(p: Vector3, uv: Vector2, cell: int, col: Color, n: Vector3) -> void:
	var lc := col.srgb_to_linear()
	lc.a = col.a
	_st.set_color(lc)
	_st.set_normal(n)
	_st.set_uv(uv)
	_st.set_uv2(Vector2(cell % 8, cell / 8))
	_st.add_vertex(p)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, cell: int, col: Color, n: Vector3) -> void:
	_st = _zones[_zone((a + b + c + d) * 0.25)]
	_vtx(a, ua, cell, col, n); _vtx(b, ub, cell, col, n); _vtx(c, uc, cell, col, n)
	_vtx(a, ua, cell, col, n); _vtx(c, uc, cell, col, n); _vtx(d, ud, cell, col, n)
	_tris += 2

func _tri3(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, cell: int, col: Color, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	_st = _zones[_zone((a + b + c) / 3.0)]
	_vtx(a, ua, cell, col, na); _vtx(b, ub, cell, col, nb); _vtx(c, uc, cell, col, nc)
	_tris += 1

## Плоскость с тайлингом в метрах, n — куда смотрит грань.
func _plane(a: Vector3, b: Vector3, c: Vector3, d: Vector3, cell: int, col: Color, tile: float, u_axis: Vector3, v_axis: Vector3, origin: Vector3, n: Vector3) -> void:
	var o := origin
	_quad(a, b, c, d,
		Vector2((a - o).dot(u_axis), -(a - o).dot(v_axis)) / tile, Vector2((b - o).dot(u_axis), -(b - o).dot(v_axis)) / tile,
		Vector2((c - o).dot(u_axis), -(c - o).dot(v_axis)) / tile, Vector2((d - o).dot(u_axis), -(d - o).dot(v_axis)) / tile, cell, col, n)

## Картинка целиком (UV 0..1) на вертикальной грани, смотрящей в nf; up — вверх картинки.
func _pic(c: Vector3, nf: Vector3, w: float, h: float, cell: int, col := WHITE, up := Vector3.UP) -> void:
	var right := up.cross(nf).normalized() * w * 0.5
	var u := up.normalized() * h * 0.5
	var e := 0.002
	_quad(c - right - u, c + right - u, c + right + u, c - right + u,
		Vector2(e, 1 - e), Vector2(1 - e, 1 - e), Vector2(1 - e, e), Vector2(e, e), cell, col, nf)

## Коробка: центр, размер, поворот вокруг Y; side — ячейка боков, top — верха (тайл в метрах).
func _box(c: Vector3, s: Vector3, yaw: float, side: int, col: Color, tile := 1.0, top := -1, top_col := Color(-1, 0, 0)) -> void:
	_boxb(c, s, Basis(Vector3.UP, yaw), side, col, tile, top, top_col)

func _boxb(c: Vector3, s: Vector3, b: Basis, side: int, col: Color, tile := 1.0, top := -1, top_col := Color(-1, 0, 0)) -> void:
	if top < 0: top = side
	if top_col.r < 0: top_col = col
	var h := s * 0.5
	var p: Array[Vector3] = []
	for i in 8:
		p.append(c + b * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
	var X := b.x.normalized(); var Y := b.y.normalized(); var Z := b.z.normalized()
	_plane(p[4], p[5], p[7], p[6], side, col, tile, X, Y, p[4], Z)
	_plane(p[1], p[0], p[2], p[3], side, col, tile, -X, Y, p[1], -Z)
	_plane(p[5], p[1], p[3], p[7], side, col, tile, -Z, Y, p[5], X)
	_plane(p[0], p[4], p[6], p[2], side, col, tile, Z, Y, p[0], -X)
	_plane(p[2], p[6], p[7], p[3], top, top_col, tile, X, Z, p[2], Y)
	_plane(p[0], p[1], p[5], p[4], side, col.darkened(0.15), tile, X, Z, p[0], -Y)

## Коробка, у которой на каждой боковой грани — целая картинка (ящики, коробки).
func _pic_box(c: Vector3, s: Vector3, yaw: float, cell: int, col: Color, top_cell := -1) -> void:
	var b := Basis(Vector3.UP, yaw)
	_boxb(c, s * 0.998, b, C_WHITE, col.darkened(0.1))
	var tc := cell if top_cell < 0 else top_cell
	var e := 0.004
	_pic(c + b.z * (s.z * 0.5 + e), b.z, s.x, s.y, cell, col)
	_pic(c - b.z * (s.z * 0.5 + e), -b.z, s.x, s.y, cell, col)
	_pic(c + b.x * (s.x * 0.5 + e), b.x, s.z, s.y, cell, col)
	_pic(c - b.x * (s.x * 0.5 + e), -b.x, s.z, s.y, cell, col)
	_pic(c + Vector3(0, s.y * 0.5 + e, 0), Vector3.UP, s.z, s.x, tc, col, b.x)

func _beam(a: Vector3, b: Vector3, w: float, cell: int, col: Color, tile := 1.0) -> void:
	var d := b - a
	var z := d.normalized()
	var x := z.cross(Vector3.UP)
	if x.length() < 0.01: x = Vector3.RIGHT
	x = x.normalized()
	var y := x.cross(z).normalized()
	_boxb((a + b) * 0.5, Vector3(w, w, d.length()), Basis(x, y, z), cell, col, tile)

func _cyl(base: Vector3, r0: float, r1: float, h: float, cell: int, col: Color, seg := 12, tile := 1.0, cap := true, cap_cell := -1, cap_col := Color(-1, 0, 0), bottom := false) -> void:
	if cap_cell < 0: cap_cell = cell
	if cap_col.r < 0: cap_col = col
	var circ := TAU * maxf(r0, r1)
	var ut := maxf(1.0, roundf(circ / tile))
	var slope := (r0 - r1) / maxf(h, 0.001)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var dm := Vector3(cos((a0 + a1) * 0.5), slope, sin((a0 + a1) * 0.5)).normalized()
		var u0 := ut * float(i) / seg
		var u1 := ut * float(i + 1) / seg
		_quad(base + d0 * r0, base + d1 * r0, base + d1 * r1 + Vector3(0, h, 0), base + d0 * r1 + Vector3(0, h, 0),
			Vector2(u0, h / tile), Vector2(u1, h / tile), Vector2(u1, 0), Vector2(u0, 0), cell, col, dm)
	var caps: Array = []
	if cap and r1 > 0.005: caps.append([base + Vector3(0, h, 0), r1, Vector3.UP])
	if bottom and r0 > 0.005: caps.append([base, r0, Vector3.DOWN])
	for cp in caps:
		var t: Vector3 = cp[0]
		var r: float = cp[1]
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var uc := Vector2(0.5, 0.5)
			var cn: Vector3 = cp[2]
			_tri3(t, t + d0 * r, t + d1 * r, uc, uc + Vector2(d0.x, d0.z) * 0.49, uc + Vector2(d1.x, d1.z) * 0.49, cap_cell, cap_col, cn, cn, cn)

## Горизонтальный цилиндр (валик, гриф штанги, рулон): ось — направление ax.
func _cyl_ax(c: Vector3, ax: Vector3, r: float, l: float, cell: int, col: Color, seg := 10) -> void:
	var z := ax.normalized()
	var x := z.cross(Vector3.UP)
	if x.length() < 0.01: x = Vector3.RIGHT
	x = x.normalized()
	var y := x.cross(z)
	var a := c - z * l * 0.5
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := x * cos(a0) + y * sin(a0)
		var d1 := x * cos(a1) + y * sin(a1)
		var dm := (d0 + d1).normalized()
		_quad(a + d0 * r, a + d1 * r, a + d1 * r + z * l, a + d0 * r + z * l, Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, l), Vector2(0, l), cell, col, dm)
		for e: float in [0.0, 1.0]:
			var cc := a + z * l * e
			var nn := z if e > 0.5 else -z
			_tri3(cc, cc + d0 * r, cc + d1 * r, Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5), cell, col.darkened(0.1), nn, nn, nn)

## Шар / эллипсоид (кроны, мячи, гири, абажуры)
func _blob(c: Vector3, r: Vector3, cell: int, col: Color, tile := 0.6, seg := 10, rings := 6) -> void:
	for j in rings:
		var b0 := PI * (float(j) / rings - 0.5)
		var b1 := PI * (float(j + 1) / rings - 0.5)
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var q: Array[Vector3] = []
			var nn: Array[Vector3] = []
			for ab: Vector2 in [Vector2(a0, b0), Vector2(a1, b0), Vector2(a1, b1), Vector2(a0, b1)]:
				var dn := Vector3(cos(ab.x) * cos(ab.y), sin(ab.y), sin(ab.x) * cos(ab.y))
				q.append(c + dn * r)
				nn.append(dn)
			var uv := func(a: float, bb: float) -> Vector2: return Vector2(a * maxf(r.x, r.z) / tile, -bb * r.y / tile)
			var uva: Vector2 = uv.call(a0, b0)
			var uvb: Vector2 = uv.call(a1, b0)
			var uvc: Vector2 = uv.call(a1, b1)
			var uvd: Vector2 = uv.call(a0, b1)
			_tri3(q[0], q[1], q[2], uva, uvb, uvc, cell, col, nn[0], nn[1], nn[2])
			_tri3(q[0], q[2], q[3], uva, uvc, uvd, cell, col, nn[0], nn[2], nn[3])

## Пол / потолок прямоугольником (n вверх — пол, вниз — потолок)
func _floor(x0: float, z0: float, x1: float, z1: float, y: float, cell: int, col: Color, tile: float, down := false) -> void:
	var n := Vector3.DOWN if down else Vector3.UP
	_plane(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), cell, col, tile, Vector3.RIGHT, Vector3.FORWARD, Vector3.ZERO, n)

## Ковёр/картинка на полу целиком (UV 0..1), длинная сторона — вдоль x
func _rug(x0: float, z0: float, x1: float, z1: float, y: float, cell: int, col := WHITE) -> void:
	var e := 0.003
	_quad(Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0),
		Vector2(e, 1 - e), Vector2(1 - e, 1 - e), Vector2(1 - e, e), Vector2(e, e), cell, col, Vector3.UP)
	# толщина ковра — кромка
	for k in 4:
		var a := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)][k] as Vector3
		var b := [Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3(x0, y, z0)][k] as Vector3
		var nn := [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT][k] as Vector3
		_quad(a - Vector3(0, 0.02, 0), b - Vector3(0, 0.02, 0), b, a, Vector2.ZERO, Vector2(1, 0), Vector2(1, 0.1), Vector2(0, 0.1), C_FABRIC, col.darkened(0.3), nn)

# ---------------------------------------------------------------- коллизия и свет
func _solid(c: Vector3, s: Vector3, yaw := 0.0) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = s
	cs.shape = b
	cs.position = c
	cs.rotation.y = yaw
	_body.add_child(cs)

func _solid_b(c: Vector3, s: Vector3, b: Basis) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	cs.transform = Transform3D(b, c)
	_body.add_child(cs)

func _lamp(p: Vector3, r: float) -> void:
	if _lamps.size() < 40:
		_lamps.append(Vector4(p.x, p.y, p.z, r))

# ======================================================================= стены
## Стена по осевой a→b (x,z) от y0 до y1. sa — стиль стороны n = (dir.z, 0, -dir.x), sb — другой.
## doors: [[середина от a, ширина, высота], ...]. Пустой стиль — сторону не рисуем (наружная грань).
func _wall(a: Vector2, b: Vector2, y0: float, y1: float, sa: Array, sb: Array, doors := [], t := WT, solid := true, ceil_y := -1.0) -> void:
	if ceil_y < 0.0:
		ceil_y = H1 if y1 <= F2 + 0.01 else H2
	var d2 := b - a
	var L := d2.length()
	var dir := Vector3(d2.x, 0, d2.y) / L
	var n := Vector3(dir.z, 0, -dir.x)
	var a3 := Vector3(a.x, y0, a.y)
	# сплошные куски и проёмы
	var cuts: Array = []
	for dd in doors:
		cuts.append([dd[0] - dd[1] * 0.5, dd[0] + dd[1] * 0.5, dd[2]])
	cuts.sort_custom(func(p, q): return p[0] < q[0])
	var segs: Array = []   # [u0, u1, низ, верх]
	var u := 0.0
	for c in cuts:
		if c[0] > u: segs.append([u, c[0], y0, y1])
		segs.append([c[0], c[1], y0 + c[2], y1])   # перемычка над проёмом
		u = c[1]
	if u < L: segs.append([u, L, y0, y1])
	for sg in segs:
		var u0: float = sg[0]
		var u1: float = sg[1]
		var lo: float = sg[2]
		var hi: float = sg[3]
		if hi - lo < 0.01 or u1 - u0 < 0.01:
			continue
		for side: float in [1.0, -1.0]:
			var st: Array = sa if side > 0 else sb
			if st.is_empty():
				continue
			var off := n * side * t * 0.5
			var band_lo := y0
			for band in st:
				var top: float = y0 + float(band[0])
				var ylo := maxf(band_lo, lo)
				var yhi := minf(top, hi)
				if yhi > ylo + 0.001:
					var p0 := Vector3(a.x, 0, a.y) + dir * u0 + off
					var p1 := Vector3(a.x, 0, a.y) + dir * u1 + off
					var ua := dir * side
					_plane(p0 + Vector3(0, ylo, 0), p1 + Vector3(0, ylo, 0), p1 + Vector3(0, yhi, 0), p0 + Vector3(0, yhi, 0),
						band[1], band[2], band[3], ua, Vector3.UP, a3 + off, n * side)
				band_lo = top
				if band_lo >= hi:
					break
			# карниз под потолком
			if hi >= ceil_y - 0.01:
				var mc := Vector3(a.x, 0, a.y) + dir * (u0 + u1) * 0.5 + n * side * (t * 0.5 + 0.04)
				_box(mc + Vector3(0, ceil_y - 0.07, 0), Vector3(u1 - u0, 0.14, 0.08), atan2(dir.x, dir.z) + PI * 0.5, C_WHITE, TRIM)
			# плинтус и молдинг (только у сплошных кусков от пола)
			if lo <= y0 + 0.01:
				var mid := Vector3(a.x, 0, a.y) + dir * (u0 + u1) * 0.5 + n * side * (t * 0.5 + 0.015)
				var yaw := atan2(dir.x, dir.z) + PI * 0.5
				_box(mid + Vector3(0, y0 + 0.06, 0), Vector3(u1 - u0, 0.12, 0.03), yaw, C_WHITE, WALNUT.darkened(0.25) if st[0][1] == C_PANEL else TRIM)
				if st.size() > 1 and float(st[0][0]) < 2.0:
					var ry: float = y0 + float(st[0][0])
					_box(mid + Vector3(0, ry, 0), Vector3(u1 - u0, 0.06, 0.04), yaw, C_WHITE, WALNUT if st[0][1] == C_PANEL else TRIM)
		# торцы у проёмов
		var jc := TRIM
		for e: float in [u0, u1]:
			var at_end := e < 0.01 or e > L - 0.01
			if at_end and lo <= y0 + 0.01:
				continue
			var pp := Vector3(a.x, 0, a.y) + dir * e
			var fn := -dir if e == u0 else dir
			_plane(pp - n * t * 0.5 + Vector3(0, lo, 0), pp + n * t * 0.5 + Vector3(0, lo, 0), pp + n * t * 0.5 + Vector3(0, hi, 0), pp - n * t * 0.5 + Vector3(0, hi, 0),
				C_WHITE, jc, 1.0, n, Vector3.UP, pp, fn)
		if lo > y0 + 0.01:   # низ перемычки
			var q0 := Vector3(a.x, lo, a.y) + dir * u0
			var q1 := Vector3(a.x, lo, a.y) + dir * u1
			_plane(q0 - n * t * 0.5, q1 - n * t * 0.5, q1 + n * t * 0.5, q0 + n * t * 0.5, C_WHITE, jc, 1.0, dir, n, q0, Vector3.DOWN)
		if solid:
			var cc := Vector3(a.x, (lo + hi) * 0.5, a.y) + dir * (u0 + u1) * 0.5
			_solid(cc, Vector3(u1 - u0, hi - lo, t), atan2(dir.x, dir.z) + PI * 0.5)
	# наличники проёмов (дверные коробки)
	for c in cuts:
		var c0: float = c[0]
		var c1: float = c[1]
		var ch: float = c[2]
		for side: float in [1.0, -1.0]:
			var st: Array = sa if side > 0 else sb
			if st.is_empty():
				continue
			var col: Color = WALNUT if st[0][1] == C_PANEL else TRIM
			var yaw := atan2(dir.x, dir.z) + PI * 0.5
			var off := n * side * (t * 0.5 + 0.02)
			for e: float in [c0 - 0.05, c1 + 0.05]:
				_box(Vector3(a.x, y0 + ch * 0.5, a.y) + dir * e + off, Vector3(0.1, ch, 0.05), yaw, C_WHITE, col)
			_box(Vector3(a.x, y0 + ch + 0.05, a.y) + dir * (c0 + c1) * 0.5 + off, Vector3(c1 - c0 + 0.2, 0.1, 0.05), yaw, C_WHITE, col)

# ======================================================================= коробка здания
func _shell() -> void:
	# --- полы первого этажа
	_floor(-IX, 1.2, -5.0, IZ, 0.0, C_CHECK, Color(0.75, 0.78, 0.84), 1.0)     # проходная — шашечка
	_floor(-IX, -IZ, -5.0, 1.2, 0.0, C_MAT, WHITE, 1.0)                         # качалка — резина
	_floor(-5.0, -IZ, 4.0, IZ, 0.0, C_PARQ, WHITE, 1.2)                         # зал — паркет
	_floor(4.0, 1.0, IX, IZ, 0.0, C_CHECK, WHITE, 0.8)                           # бар
	_floor(4.0, -IZ, IX, 1.0, 0.0, C_CONC, Color(0.8, 0.8, 0.78), 2.0)           # касса
	_solid(Vector3(0, -0.25, 0), Vector3(HX * 2, 0.5, HZ * 2))
	# --- перекрытие (низ — потолок первого этажа, верх — пол второго); проём лестницы и второй свет зала
	var slabs := [
		[-IX, -IZ, -5.0, -6.6, C_PARQ], [-9.45, -6.6, -5.0, 1.0, C_PARQ], [-IX, 1.0, -5.0, IZ, C_PARQ],
		[-5.0, -IZ, 4.0, -3.0, C_PARQ], [4.0, -IZ, IX, IZ, C_PARQ],
	]
	for s in slabs:
		var x0: float = s[0]; var z0: float = s[1]; var x1: float = s[2]; var z1: float = s[3]
		_floor(x0, z0, x1, z1, F2, s[4], WHITE, 1.2)
		var ceil_cell := C_CEIL if (x1 <= -5.0 and z1 <= 1.2) or (x0 >= 4.0 and z1 <= 1.0) else C_STUCCO
		_floor(x0, z0, x1, z1, H1, ceil_cell, WHITE, 1.2, true)
		_solid(Vector3((x0 + x1) * 0.5, (H1 + F2) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, F2 - H1, z1 - z0))
	# кромка перекрытия над залом (галерея) и у лестницы
	_box(Vector3(-0.5, (H1 + F2) * 0.5, -3.0), Vector3(9.0, F2 - H1 + 0.04, 0.06), 0.0, C_WHITE, TRIM)
	_box(Vector3(-10.15, (H1 + F2) * 0.5, 1.0), Vector3(1.4, F2 - H1 + 0.04, 0.06), 0.0, C_WHITE, TRIM)
	_box(Vector3(-9.45, (H1 + F2) * 0.5, -2.8), Vector3(0.06, F2 - H1 + 0.04, 7.6), 0.0, C_WHITE, TRIM)
	# --- потолок второго этажа (и над вторым светом зала)
	_floor(-IX, -IZ, IX, IZ, H2, C_STUCCO, WHITE, 1.5, true)
	_solid(Vector3(0, H2 + 0.25, 0), Vector3(HX * 2, 0.5, HZ * 2))
	# --- наружные стены (только внутренняя сторона), на два этажа; окна — картинки
	var ext := 0.3
	# юг: проходная | зал | бар
	_wall(Vector2(-HX, HZ), Vector2(-5.0, HZ), 0.0, F2, S_LOBBY, [], [], ext)
	_wall(Vector2(-5.0, HZ), Vector2(4.0, HZ), 0.0, H2, S_HALL, [], [], ext)
	_wall(Vector2(4.0, HZ), Vector2(HX, HZ), 0.0, F2, S_BAR, [], [], ext)
	_wall(Vector2(-HX, HZ), Vector2(-5.0, HZ), F2, H2, S_REST, [], [], ext)
	_wall(Vector2(4.0, HZ), Vector2(HX, HZ), F2, H2, S_MEET, [], [], ext)
	# север
	_wall(Vector2(HX, -HZ), Vector2(4.0, -HZ), 0.0, F2, S_CASH, [], [], ext)
	_wall(Vector2(4.0, -HZ), Vector2(-5.0, -HZ), 0.0, F2, S_HALL, [], [], ext)
	_wall(Vector2(-5.0, -HZ), Vector2(-HX, -HZ), 0.0, F2, S_GYM, [], [], ext)
	_wall(Vector2(HX, -HZ), Vector2(4.0, -HZ), F2, H2, S_BOSS, [], [], ext)
	_wall(Vector2(4.0, -HZ), Vector2(-HX, -HZ), F2, H2, S_HALL2, [], [], ext)
	# запад
	_wall(Vector2(-HX, -HZ), Vector2(-HX, 1.2), 0.0, F2, S_GYM, [], [], ext)
	_wall(Vector2(-HX, 1.2), Vector2(-HX, HZ), 0.0, F2, S_LOBBY, [], [], ext)
	_wall(Vector2(-HX, -HZ), Vector2(-HX, HZ), F2, H2, S_REST, [], [], ext)
	# восток
	_wall(Vector2(HX, HZ), Vector2(HX, 1.0), 0.0, F2, S_BAR, [], [], ext)
	_wall(Vector2(HX, 1.0), Vector2(HX, -HZ), 0.0, F2, S_CASH, [], [], ext)
	_wall(Vector2(HX, HZ), Vector2(HX, 1.0), F2, H2, S_MEET, [], [], ext)
	_wall(Vector2(HX, 1.0), Vector2(HX, -HZ), F2, H2, S_BOSS, [], [], ext)
	# --- перегородки первого этажа
	# зал | запад: проход из проходной (широкая арка) и из качалки
	_wall(Vector2(-5.0, -IZ), Vector2(-5.0, 1.2), 0.0, F2, S_HALL, S_GYM, [[7.5, 1.3, 2.3]])
	_wall(Vector2(-5.0, 1.2), Vector2(-5.0, IZ), 0.0, F2, S_HALL, S_LOBBY, [[3.25, 1.8, 2.6]])
	# проходная | качалка (дверь), лестница открыта в проходную
	_wall(Vector2(-9.45, 1.2), Vector2(-5.1, 1.2), 0.0, F2, S_GYM, S_LOBBY, [[2.3, 1.1, 2.2]])
	# зал | восток: в бар — широкий проём, в кассу — дверь
	_wall(Vector2(4.0, IZ), Vector2(4.0, 1.0), 0.0, F2, S_HALL, S_BAR, [[3.3, 2.4, 2.7]])
	_wall(Vector2(4.0, 1.0), Vector2(4.0, -IZ), 0.0, F2, S_HALL, S_CASH, [[5.35, 1.1, 2.2]])
	# бар | касса
	_wall(Vector2(4.1, 1.0), Vector2(IX, 1.0), 0.0, F2, S_CASH, S_BAR)
	# --- перегородки второго этажа
	# стена зала (запад): галерея/второй свет | комната отдыха, дверь с галереи
	_wall(Vector2(-5.0, -6.6), Vector2(-5.0, IZ), F2, H2, S_HALL2, S_REST, [[1.7, 1.1, 2.2]])
	# площадка | комната отдыха
	_wall(Vector2(-9.45, -6.6), Vector2(-5.0, -6.6), F2, H2, S_HALL2, S_REST)
	# лестничный проём | комната отдыха
	_wall(Vector2(-9.45, 1.0), Vector2(-9.45, -6.6), F2, H2, S_HALL2, S_REST)
	_wall(Vector2(-HX, 1.0), Vector2(-9.45, 1.0), F2, H2, S_HALL2, S_REST)
	# стена зала (восток): галерея | кабинет, дверь с галереи
	_wall(Vector2(4.0, IZ), Vector2(4.0, 1.0), F2, H2, S_HALL2, S_MEET)
	_wall(Vector2(4.0, 1.0), Vector2(4.0, -IZ), F2, H2, S_HALL2, S_BOSS, [[6.45, 1.2, 2.3]])
	# кабинет | переговорная
	_wall(Vector2(4.1, 1.0), Vector2(IX, 1.0), F2, H2, S_BOSS, S_MEET, [[4.9, 1.1, 2.2]])
	# пояс между этажами в зале со вторым светом
	for x: float in [-4.88, 3.88]:
		_box(Vector3(x, F2 - 0.15, 2.4), Vector3(0.06, 0.3, 10.9), 0.0, C_WHITE, TRIM)
	_box(Vector3(-0.5, F2 - 0.15, 7.73), Vector3(9.0, 0.3, 0.06), 0.0, C_WHITE, TRIM)

# ---------------------------------------------------------------- окна, батареи, двери-картинки
## Окно на внутренней грани стены: центр низа подоконника, нормаль внутрь.
func _window(c: Vector3, nf: Vector3, w := 1.4, h := 1.7, curtains := Color(0.62, 0.18, 0.2)) -> void:
	var yaw := atan2(nf.x, nf.z)
	_box(c + nf * 0.04 + Vector3(0, h * 0.5, 0), Vector3(w + 0.16, h + 0.16, 0.06), yaw, C_WHITE, TRIM)
	_pic(c + nf * 0.075 + Vector3(0, h * 0.5, 0), nf, w, h, C_WIN)
	_box(c + nf * 0.14, Vector3(w + 0.3, 0.06, 0.26), yaw, C_MARBLE, WHITE, 0.6)   # подоконник
	if curtains.a > 0.0:
		var right := Vector3.UP.cross(nf).normalized()
		for s: float in [-1.0, 1.0]:
			var cc := c + nf * 0.16 + right * s * (w * 0.5 + 0.22) + Vector3(0, h * 0.5 + 0.05, 0)
			_box(cc, Vector3(0.38, h + 0.6, 0.08), yaw, C_FABRIC, curtains, 0.5)
		_box(c + nf * 0.17 + Vector3(0, h + 0.38, 0), Vector3(w + 1.0, 0.05, 0.05), yaw, C_WHITE, GOLD)
	_radiator(c + nf * 0.12 - Vector3(0, 0.5, 0), nf, w * 0.8)

func _radiator(c: Vector3, nf: Vector3, w: float) -> void:
	var yaw := atan2(nf.x, nf.z)
	_box(c, Vector3(w, 0.55, 0.1), yaw, C_WHITE, Color(0.9, 0.9, 0.88))
	_pic(c + nf * 0.052, nf, w, 0.55, C_RADIATOR)

## Картина/постер в раме: центр на стене, нормаль
func _frame_pic(c: Vector3, nf: Vector3, w: float, h: float, cell: int, depth := 0.04) -> void:
	_box(c + nf * depth * 0.5, Vector3(w, h, depth), atan2(nf.x, nf.z), C_WHITE, DARK)
	_pic(c + nf * (depth + 0.003), nf, w, h, cell)

func _door_pic(c: Vector3, nf: Vector3, cell := C_DOOR, w := 1.05, h := 2.2) -> void:
	_box(c + nf * 0.02 + Vector3(0, h * 0.5, 0), Vector3(w + 0.14, h + 0.08, 0.04), atan2(nf.x, nf.z), C_WHITE, TRIM)
	_pic(c + nf * 0.045 + Vector3(0, h * 0.5, 0), nf, w, h, cell)

# ---------------------------------------------------------------- светильники
func _pendant(top: Vector3, drop: float, r: float, shade: Color, lamp_r := 4.5) -> void:
	_cyl(top - Vector3(0, drop, 0), 0.008, 0.008, drop, C_WHITE, DARK, 4)
	var b := top - Vector3(0, drop, 0)
	_cyl(b - Vector3(0, r * 0.7, 0), r, r * 0.35, r * 0.7, C_WHITE, shade, 14, 1.0, true, -1, Color(-1, 0, 0), false)
	_cyl(b - Vector3(0, r * 0.72, 0), r * 0.9, r * 0.9, 0.01, C_LAMP, GLOW, 14)
	_blob(b - Vector3(0, r * 0.72, 0), Vector3(r * 0.35, r * 0.25, r * 0.35), C_LAMP, GLOW, 0.5, 8, 4)
	_lamp(b - Vector3(0, r, 0), lamp_r)

func _ceiling_lamp(c: Vector3, r := 0.35, lamp_r := 5.0) -> void:
	_cyl(c - Vector3(0, 0.12, 0), r, r * 0.8, 0.12, C_LAMP, GLOW, 14, 1.0, false)
	_blob(c - Vector3(0, 0.12, 0), Vector3(r * 0.95, 0.1, r * 0.95), C_LAMP, GLOW, 0.5, 12, 4)
	_cyl(c - Vector3(0, 0.02, 0), r * 0.9, r * 0.9, 0.02, C_WHITE, GOLD, 14)
	_lamp(c - Vector3(0, 0.3, 0), lamp_r)

func _tube_lamp(c: Vector3, len := 1.4) -> void:
	_box(c - Vector3(0, 0.04, 0), Vector3(0.22, 0.06, len), 0.0, C_WHITE, Color(0.85, 0.86, 0.9))
	_box(c - Vector3(0, 0.09, 0), Vector3(0.12, 0.05, len - 0.1), 0.0, C_LAMP, GLOW)
	_lamp(c - Vector3(0, 0.3, 0), 4.6)

func _sconce(c: Vector3, nf: Vector3) -> void:
	var yaw := atan2(nf.x, nf.z)
	_box(c, Vector3(0.12, 0.2, 0.04), yaw, C_WHITE, GOLD)
	_beam(c + nf * 0.02, c + nf * 0.2 + Vector3(0, 0.08, 0), 0.025, C_WHITE, GOLD)
	_cyl(c + nf * 0.2 + Vector3(0, 0.08, 0), 0.11, 0.06, 0.16, C_LAMP, GLOW, 10)
	_lamp(c + nf * 0.3 + Vector3(0, 0.15, 0), 2.6)

func _chandelier(c: Vector3) -> void:
	_cyl(c, 0.012, 0.012, H2 - c.y, C_WHITE, GOLD, 4)
	_cyl(c - Vector3(0, 0.1, 0), 0.08, 0.08, 0.2, C_WHITE, GOLD, 8)
	_blob(c - Vector3(0, 0.25, 0), Vector3(0.18, 0.14, 0.18), C_WHITE, GOLD, 0.5, 10, 5)
	for k in 8:
		var a := TAU * k / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		var tip := c + d * 0.9 - Vector3(0, 0.22, 0)
		_beam(c - Vector3(0, 0.25, 0), tip, 0.03, C_WHITE, GOLD)
		_cyl(tip, 0.07, 0.07, 0.05, C_WHITE, GOLD, 8)
		_cyl(tip + Vector3(0, 0.05, 0), 0.025, 0.025, 0.12, C_WHITE, TRIM, 6)
		_blob(tip + Vector3(0, 0.22, 0), Vector3(0.06, 0.09, 0.06), C_LAMP, GLOW, 0.4, 6, 4)
		# хрустальные подвески
		_blob(tip - Vector3(0, 0.12, 0), Vector3(0.03, 0.06, 0.03), C_WHITE, Color(0.85, 0.95, 1.0), 0.4, 6, 3)
	_cyl(c - Vector3(0, 0.42, 0), 0.06, 0.22, 0.16, C_WHITE, GOLD, 12, 1.0, true)
	_blob(c - Vector3(0, 0.5, 0), Vector3(0.05, 0.08, 0.05), C_WHITE, GOLD, 0.3, 6, 3)
	_lamp(c - Vector3(0, 0.4, 0), 9.5)
	_lamp(c - Vector3(0, 2.6, 0), 6.0)

# ---------------------------------------------------------------- мебель
func _sofa(p: Vector3, yaw: float, w: float, col: Color, solid := true) -> void:
	var b := Basis(Vector3.UP, yaw)
	var d := 0.92
	_boxb(p + Vector3(0, 0.2, 0), Vector3(w, 0.3, d), b, C_LEATHER, col.darkened(0.12), 0.5)                # основание
	var n := maxi(1, roundi((w - 0.36) / 0.75))
	var cw := (w - 0.36) / n
	for k in n:   # подушки сидений
		var x := -w * 0.5 + 0.18 + cw * (k + 0.5)
		_boxb(p + b * Vector3(x, 0.43, 0.06), Vector3(cw - 0.03, 0.16, d - 0.22), b, C_LEATHER, col, 0.45)
		_boxb(p + b * Vector3(x, 0.68, -d * 0.5 + 0.2), Vector3(cw - 0.04, 0.42, 0.2), Basis(b.x, deg_to_rad(-10)) * b, C_LEATHER, col, 0.45)
	_boxb(p + b * Vector3(0, 0.62, -d * 0.5 + 0.08), Vector3(w, 0.84, 0.16), b, C_LEATHER, col.darkened(0.05), 0.45)   # спинка
	for s: float in [-1.0, 1.0]:   # подлокотники-валики
		_boxb(p + b * Vector3(s * (w * 0.5 - 0.09), 0.42, 0.0), Vector3(0.18, 0.5, d), b, C_LEATHER, col.darkened(0.05), 0.45)
		_cyl_ax(p + b * Vector3(s * (w * 0.5 - 0.09), 0.67, 0.0), b.z, 0.11, d + 0.02, C_LEATHER, col, 10)
	for sx: float in [-1.0, 1.0]:  # ножки
		for sz: float in [-1.0, 1.0]:
			_cyl(p + b * Vector3(sx * (w * 0.5 - 0.1), 0, sz * (d * 0.5 - 0.1)), 0.035, 0.025, 0.06, C_WHITE, GOLD, 6)
	if solid:
		_solid(p + Vector3(0, 0.45, 0), Vector3(w, 0.9, d), yaw)

func _cushion(p: Vector3, yaw: float, col: Color) -> void:
	_boxb(p, Vector3(0.38, 0.34, 0.12), Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(-14)), C_FABRIC, col, 0.4)

func _table(p: Vector3, w: float, d: float, h: float, top_cell: int, top_col: Color, leg_col: Color, yaw := 0.0, tile := 1.0, solid := true) -> void:
	var b := Basis(Vector3.UP, yaw)
	_boxb(p + Vector3(0, h - 0.03, 0), Vector3(w, 0.06, d), b, C_WOOD, top_col.darkened(0.1), tile, top_cell, top_col)
	_boxb(p + Vector3(0, h - 0.1, 0), Vector3(w - 0.12, 0.08, d - 0.12), b, C_WOOD, leg_col, 0.6)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_boxb(p + b * Vector3(sx * (w * 0.5 - 0.1), (h - 0.06) * 0.5, sz * (d * 0.5 - 0.1)), Vector3(0.07, h - 0.06, 0.07), b, C_WOOD, leg_col, 0.6)
	if solid:
		_solid(p + Vector3(0, h * 0.5, 0), Vector3(w, h, d), yaw)

func _chair(p: Vector3, yaw: float, col := WALNUT, seat := Color(0.66, 0.2, 0.2)) -> void:
	var b := Basis(Vector3.UP, yaw)
	_boxb(p + Vector3(0, 0.46, 0), Vector3(0.46, 0.06, 0.46), b, C_WOOD, col, 0.5)
	_boxb(p + Vector3(0, 0.52, 0.02), Vector3(0.4, 0.06, 0.38), b, C_LEATHER, seat, 0.4)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var hh := 0.46 if sz > 0 else 1.0
			_boxb(p + b * Vector3(sx * 0.19, hh * 0.5, sz * 0.19), Vector3(0.05, hh, 0.05), b, C_WOOD, col, 0.5)
	_boxb(p + b * Vector3(0, 0.82, -0.19), Vector3(0.42, 0.26, 0.04), b, C_WOOD, col, 0.5)
	_boxb(p + b * Vector3(0, 0.82, -0.17), Vector3(0.32, 0.2, 0.02), b, C_LEATHER, seat, 0.4)

func _office_chair(p: Vector3, yaw: float, col := LEATHER_BLACK, high := true) -> void:
	var b := Basis(Vector3.UP, yaw)
	for k in 5:   # крестовина на колёсиках
		var a := TAU * k / 5.0
		var d := Vector3(cos(a), 0, sin(a))
		_beam(p + Vector3(0, 0.08, 0), p + d * 0.32 + Vector3(0, 0.06, 0), 0.04, C_WHITE, DARK)
		_blob(p + d * 0.32 + Vector3(0, 0.03, 0), Vector3(0.03, 0.03, 0.03), C_WHITE, DARK, 0.3, 6, 3)
	_cyl(p + Vector3(0, 0.08, 0), 0.03, 0.03, 0.34, C_METAL, STEEL, 8)
	_boxb(p + Vector3(0, 0.48, 0), Vector3(0.56, 0.14, 0.54), b, C_LEATHER, col, 0.4)
	var bh := 0.85 if high else 0.55
	_boxb(p + b * Vector3(0, 0.55 + bh * 0.5, -0.27), Vector3(0.54, bh, 0.12), Basis(b.x, deg_to_rad(-8)) * b, C_LEATHER, col, 0.35)
	for s: float in [-1.0, 1.0]:
		_boxb(p + b * Vector3(s * 0.3, 0.68, -0.02), Vector3(0.07, 0.06, 0.42), b, C_LEATHER, col.darkened(0.1), 0.4)
		_boxb(p + b * Vector3(s * 0.3, 0.6, -0.02), Vector3(0.03, 0.16, 0.04), b, C_WHITE, STEEL)

func _stool(p: Vector3, col := LEATHER_RED) -> void:
	_cyl(p, 0.2, 0.16, 0.03, C_WHITE, STEEL, 10)
	_cyl(p, 0.03, 0.03, 0.72, C_METAL, STEEL, 6)
	_cyl(p + Vector3(0, 0.3, 0), 0.16, 0.16, 0.02, C_WHITE, STEEL, 10, 1.0, false)
	_cyl(p + Vector3(0, 0.72, 0), 0.2, 0.2, 0.08, C_LEATHER, col, 12, 0.4)

func _crt_tv(p: Vector3, yaw: float, s := 1.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	_boxb(p + Vector3(0, 0.3 * s, -0.05 * s), Vector3(0.78 * s, 0.6 * s, 0.6 * s), b, C_WHITE, Color(0.24, 0.24, 0.28))
	_boxb(p + b * Vector3(0, 0.29 * s, -0.42 * s), Vector3(0.5 * s, 0.44 * s, 0.24 * s), b, C_WHITE, Color(0.2, 0.2, 0.24))
	_pic(p + b * Vector3(0, 0.33 * s, 0.252 * s), b.z, 0.6 * s, 0.44 * s, C_TV, GLOW)
	_boxb(p + b * Vector3(0, 0.06 * s, 0.26 * s), Vector3(0.7 * s, 0.07 * s, 0.02 * s), b, C_WHITE, Color(0.3, 0.3, 0.34))
	for k in 3:
		_blob(p + b * Vector3(0.2 * s + k * 0.08 * s, 0.06 * s, 0.275 * s), Vector3(0.018, 0.018, 0.01) * s, C_WHITE, Color(0.9, 0.3, 0.3) if k == 0 else STEEL, 0.2, 6, 3)
	# усы-антенна
	for sd: float in [-1.0, 1.0]:
		_beam(p + Vector3(0, 0.6 * s, -0.05 * s), p + b * Vector3(sd * 0.3 * s, 0.98 * s, -0.12 * s), 0.012, C_WHITE, STEEL)

func _tv_stand(p: Vector3, yaw: float, w := 1.6) -> void:
	var b := Basis(Vector3.UP, yaw)
	_boxb(p + Vector3(0, 0.3, 0), Vector3(w, 0.6, 0.5), b, C_WOOD, WALNUT, 0.6)
	for s: float in [-1.0, 1.0]:
		_pic(p + b * Vector3(s * w * 0.25, 0.3, 0.252), b.z, w * 0.46, 0.5, C_WHITE, WALNUT.darkened(0.2))
		_boxb(p + b * Vector3(s * w * 0.06, 0.32, 0.27), Vector3(0.03, 0.12, 0.03), b, C_WHITE, GOLD)
	_solid(p + Vector3(0, 0.3, 0), Vector3(w, 0.6, 0.5), yaw)

func _plant(p: Vector3, s := 1.0, pot := Color(0.86, 0.44, 0.3)) -> void:
	_cyl(p, 0.2 * s, 0.26 * s, 0.42 * s, C_WHITE, pot, 12)
	_cyl(p + Vector3(0, 0.4 * s, 0), 0.24 * s, 0.24 * s, 0.03, C_WHITE, Color(0.36, 0.26, 0.2), 12)
	_cyl(p + Vector3(0, 0.42 * s, 0), 0.035 * s, 0.03 * s, 0.6 * s, C_WOOD, Color(0.5, 0.36, 0.24), 6)
	var leaf := Color(0.42, 0.74, 0.4)
	_blob(p + Vector3(0, 1.1 * s, 0), Vector3(0.42, 0.36, 0.42) * s, C_LEAVES, leaf, 0.5)
	_blob(p + Vector3(0.18, 0.9, 0.12) * s, Vector3(0.3, 0.24, 0.3) * s, C_LEAVES, leaf.darkened(0.08), 0.5)
	_blob(p + Vector3(-0.16, 1.35, -0.08) * s, Vector3(0.28, 0.24, 0.28) * s, C_LEAVES, leaf.lightened(0.08), 0.5)
	_solid(p + Vector3(0, 0.5 * s, 0), Vector3(0.5, 1.0, 0.5) * s)

func _bookcase(p: Vector3, yaw: float, w := 1.6, h := 2.3) -> void:
	var b := Basis(Vector3.UP, yaw)
	var d := 0.4
	_boxb(p + b * Vector3(0, h * 0.5, -d * 0.5 + 0.02), Vector3(w, h, 0.04), b, C_WOOD, WALNUT, 0.6)
	for s: float in [-1.0, 1.0]:
		_boxb(p + b * Vector3(s * (w * 0.5 - 0.03), h * 0.5, 0), Vector3(0.06, h, d), b, C_WOOD, WALNUT, 0.6)
	var n := 5
	for k in n + 1:
		var y := 0.08 + k * (h - 0.16) / n
		_boxb(p + b * Vector3(0, y, 0), Vector3(w - 0.08, 0.04, d), b, C_WOOD, WALNUT.lightened(0.05), 0.6)
		if k < n:
			var sh := (h - 0.16) / n
			_pic(p + b * Vector3(0, y + sh * 0.5 + 0.01, -d * 0.5 + 0.05), b.z, w - 0.1, sh - 0.04, C_BOOKS)
	_boxb(p + b * Vector3(0, h + 0.04, 0.02), Vector3(w + 0.1, 0.08, d + 0.06), b, C_WOOD, WALNUT.darkened(0.1), 0.6)
	_solid(p + Vector3(0, h * 0.5, 0), Vector3(w, h, d), yaw)

func _money_stack(p: Vector3, yaw: float, layers := 1) -> void:
	var s := Vector3(0.17, 0.05, 0.075)
	for k in layers:
		var c := p + Vector3(0, s.y * (k + 0.5), 0)
		var b := Basis(Vector3.UP, yaw + (k % 2) * 0.12)
		_boxb(c, s, b, C_MONEY_SIDE, WHITE, 0.17)
		_pic(c + Vector3(0, s.y * 0.5 + 0.002, 0), Vector3.UP, s.z, s.x, C_MONEY, WHITE, b.x)

func _crate(p: Vector3, s: float, yaw: float) -> void:
	_pic_box(p + Vector3(0, s * 0.5, 0), Vector3(s, s, s), yaw, C_CRATE, WHITE)
	_solid(p + Vector3(0, s * 0.5, 0), Vector3(s, s, s), yaw)

func _carton(p: Vector3, s: Vector3, yaw: float) -> void:
	_pic_box(p + Vector3(0, s.y * 0.5, 0), s, yaw, C_CARTON, WHITE)

func _safe(p: Vector3, yaw: float, s := 1.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var sz := Vector3(0.8, 1.1, 0.7) * s
	_boxb(p + Vector3(0, sz.y * 0.5, 0), sz, b, C_METAL, Color(0.5, 0.54, 0.6), 0.8)
	_pic(p + b * Vector3(0, sz.y * 0.5, sz.z * 0.5 + 0.004), b.z, sz.x * 0.94, sz.y * 0.94, C_SAFE)
	_solid(p + Vector3(0, sz.y * 0.5, 0), sz, yaw)

func _fridge(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	_boxb(p + Vector3(0, 0.9, 0), Vector3(0.7, 1.8, 0.66), b, C_WHITE, Color(0.96, 0.96, 0.94))
	_boxb(p + b * Vector3(0, 1.22, 0.34), Vector3(0.66, 0.02, 0.02), b, C_WHITE, DARK)
	for y: float in [0.85, 1.45]:
		_boxb(p + b * Vector3(-0.27, y, 0.36), Vector3(0.04, 0.3, 0.04), b, C_WHITE, STEEL)
	# магнитики
	for k in 4:
		_boxb(p + b * Vector3(0.1 + (k % 2) * 0.12, 1.5 - (k / 2) * 0.2, 0.335), Vector3(0.07, 0.07, 0.01), b, C_WHITE, [Color(0.9, 0.3, 0.3), Color(0.3, 0.6, 0.9), Color(0.95, 0.8, 0.3), Color(0.4, 0.8, 0.4)][k])
	_solid(p + Vector3(0, 0.9, 0), Vector3(0.7, 1.8, 0.66), yaw)

func _railing(a: Vector3, b: Vector3, h := 1.0, col := WALNUT) -> void:
	var d := b - a
	var L := d.length()
	var n := maxi(2, ceili(L / 0.16))
	_beam(a + Vector3(0, h, 0), b + Vector3(0, h, 0), 0.08, C_WOOD, col, 0.6)
	_beam(a + Vector3(0, 0.08, 0), b + Vector3(0, 0.08, 0), 0.05, C_WOOD, col, 0.6)
	for k in n + 1:
		var p := a + d * (float(k) / n)
		if k == 0 or k == n:
			_box(p + Vector3(0, (h + 0.1) * 0.5, 0), Vector3(0.1, h + 0.1, 0.1), atan2(d.x, d.z), C_WOOD, col.darkened(0.1), 0.6)
			_blob(p + Vector3(0, h + 0.14, 0), Vector3(0.06, 0.06, 0.06), C_WHITE, GOLD, 0.3, 8, 4)
		else:
			_cyl(p + Vector3(0, 0.1, 0), 0.022, 0.022, h - 0.12, C_WHITE, TRIM, 6)
			_blob(p + Vector3(0, h * 0.45, 0), Vector3(0.035, 0.06, 0.035), C_WHITE, TRIM, 0.3, 6, 3)
	var c := (a + b) * 0.5 + Vector3(0, (h + 0.1) * 0.5, 0)
	_solid(c, Vector3(0.12, h + 0.1, L), atan2(d.x, d.z))

func _clock(c: Vector3, nf: Vector3, r := 0.22) -> void:
	_cyl_ax(c + nf * 0.03, nf, r, 0.06, C_WHITE, WALNUT, 16)
	_pic(c + nf * 0.062, nf, r * 2.0, r * 2.0, C_CLOCK)

# ======================================================================= лестница
func _stairs() -> void:
	var x0 := -IX
	var x1 := -9.45
	var z_bot := 1.0
	var z_top := -6.6
	var n := 24
	var rise := F2 / n
	var run := (z_bot - z_top) / n
	for k in n:
		var zf := z_bot - k * run          # передний край ступени
		var y := (k + 1) * rise
		# массив под ступенью до пола — внизу сплошной «короб»
		_box(Vector3((x0 + x1) * 0.5, y * 0.5, zf - run * 0.5), Vector3(x1 - x0, y, run), 0.0, C_WHITE, Color(0.98, 0.95, 0.9))
		_box(Vector3((x0 + x1) * 0.5, y - 0.025, zf - run * 0.5 + 0.02), Vector3(x1 - x0 + 0.02, 0.05, run + 0.04), 0.0, C_WOOD, OAK, 0.8)
	# ковровая дорожка по ступеням
	for k in n:
		var zf := z_bot - k * run
		var y := (k + 1) * rise
		_floor(-10.6, zf - run, -9.7, zf, y + 0.002, C_FABRIC, LEATHER_RED, 0.5)
		_plane(Vector3(-10.6, y - rise, zf + 0.002), Vector3(-9.7, y - rise, zf + 0.002), Vector3(-9.7, y, zf + 0.002), Vector3(-10.6, y, zf + 0.002),
			C_FABRIC, LEATHER_RED.darkened(0.1), 0.5, Vector3.RIGHT, Vector3.UP, Vector3.ZERO, Vector3.BACK)
		_cyl_ax(Vector3(-10.15, y + 0.01, zf - 0.01), Vector3.RIGHT, 0.012, 0.92, C_WHITE, GOLD, 6)   # латунные прутки
	# боковина со стороны качалки — деревянная панель
	_plane(Vector3(x1 + 0.001, 0, z_bot), Vector3(x1 + 0.001, 0, z_top), Vector3(x1 + 0.001, F2, z_top), Vector3(x1 + 0.001, rise, z_bot),
		C_PANEL, WHITE, 1.0, Vector3.FORWARD, Vector3.UP, Vector3(x1, 0, z_bot), Vector3.RIGHT)
	# перила по открытой стороне
	var hb := Vector3(x1 - 0.06, rise, z_bot - run * 0.5)
	var ht := Vector3(x1 - 0.06, F2, z_top + run * 0.5)
	var d := ht - hb
	var m := 22
	for k in m + 1:
		var p := hb + d * (float(k) / m)
		if k == 0 or k == m:
			_box(p + Vector3(0, 0.55, 0), Vector3(0.11, 1.1, 0.11), 0.0, C_WOOD, WALNUT, 0.6)
			_blob(p + Vector3(0, 1.15, 0), Vector3(0.07, 0.07, 0.07), C_WHITE, GOLD, 0.3, 8, 4)
		else:
			_cyl(p, 0.022, 0.022, 0.95, C_WHITE, TRIM, 6)
	_beam(hb + Vector3(0, 1.0, 0), ht + Vector3(0, 1.0, 0), 0.08, C_WOOD, WALNUT, 0.6)
	# поручень на стене
	_beam(Vector3(-IX + 0.06, rise + 0.9, z_bot), Vector3(-IX + 0.06, F2 + 0.9, z_top), 0.05, C_WHITE, GOLD)
	# коллизия: пандус под ступенями + перила
	var ang := atan2(F2, z_bot - z_top)
	var len := sqrt(F2 * F2 + pow(z_bot - z_top, 2.0))
	var bas := Basis(Vector3.RIGHT, ang)
	_solid_b(Vector3((x0 + x1) * 0.5, F2 * 0.5 - 0.12, (z_bot + z_top) * 0.5), Vector3(x1 - x0, 0.2, len), bas)
	var hc := (hb + ht) * 0.5 + Vector3(0, 0.55, 0)
	_solid_b(hc, Vector3(0.12, 1.1, d.length()), Basis(Vector3.RIGHT, ang))

# ======================================================================= комнаты первого этажа
func _lobby() -> void:
	# вход: железная дверь на юге
	_door_pic(Vector3(-8.0, 0, IZ), Vector3.FORWARD, C_DOOR_STEEL, 1.2, 2.3)
	_pic(Vector3(-8.0, 2.62, IZ - 0.03), Vector3.FORWARD, 0.7, 0.3, C_EXIT, GLOW)
	_box(Vector3(-8.0, 0.012, IZ - 0.6), Vector3(1.3, 0.024, 0.8), 0.0, C_FABRIC, Color(0.4, 0.3, 0.28), 0.4)    # коврик у двери
	_window(Vector3(-5.9, 0.95, IZ), Vector3.FORWARD, 1.2, 1.5, Color(0.3, 0.45, 0.32))
	_window(Vector3(-IX, 0.95, 5.7), Vector3.RIGHT, 1.2, 1.5, Color(0.3, 0.45, 0.32))
	# пост охраны: стойка с мониторами
	var g := Vector3(-6.3, 0, 3.2)
	_box(g + Vector3(0, 0.55, 0), Vector3(2.2, 1.1, 0.6), 0.0, C_PANEL, WHITE, 1.0)
	_box(g + Vector3(0, 1.13, 0.05), Vector3(2.3, 0.06, 0.75), 0.0, C_WOOD, WALNUT, 0.8, C_MARBLE, Color(0.36, 0.34, 0.38))
	_solid(g + Vector3(0, 0.55, 0), Vector3(2.3, 1.1, 0.7))
	for k in 2:
		var mpos := g + Vector3(-0.5 + k * 0.85, 1.16, -0.12)
		_box(mpos + Vector3(0, 0.27, 0), Vector3(0.62, 0.48, 0.42), 0.0, C_WHITE, Color(0.86, 0.85, 0.8))
		_pic(mpos + Vector3(0, 0.29, 0.212), Vector3.BACK, 0.5, 0.38, C_CCTV, GLOW)
	_box(g + Vector3(0.6, 1.18, 0.2), Vector3(0.45, 0.03, 0.16), 0.0, C_WHITE, DARK)                 # клавиатура
	_box(g + Vector3(-0.85, 1.2, 0.18), Vector3(0.22, 0.08, 0.14), 0.0, C_WHITE, Color(0.2, 0.2, 0.22))   # рация
	_beam(g + Vector3(-0.8, 1.24, 0.18), g + Vector3(-0.8, 1.5, 0.18), 0.015, C_WHITE, DARK)
	_pic(g + Vector3(0.0, 1.165, 0.28), Vector3.UP, 0.3, 0.4, C_NEWS, WHITE, Vector3(0.9, 0, 0.4).normalized())
	_cyl(g + Vector3(-0.3, 1.16, 0.3), 0.04, 0.045, 0.1, C_WHITE, Color(0.95, 0.95, 0.9), 10)             # кружка
	_office_chair(g + Vector3(0.2, 0, -0.75), PI, LEATHER_BLACK, false)
	# вешалка с куртками, обувница
	var hk := Vector3(-IX + 0.32, 0, 2.15)
	_cyl(hk, 0.22, 0.18, 0.04, C_WHITE, DARK, 10)
	_cyl(hk, 0.03, 0.03, 1.85, C_WOOD, WALNUT, 6)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		_beam(hk + Vector3(0, 1.7, 0), hk + Vector3(cos(a) * 0.22, 1.8, sin(a) * 0.22), 0.025, C_WOOD, WALNUT)
	_box(hk + Vector3(0.16, 1.32, 0.05), Vector3(0.12, 0.8, 0.46), 0.25, C_LEATHER, LEATHER_BLACK, 0.4)   # кожанка
	_box(hk + Vector3(0.02, 1.36, -0.16), Vector3(0.46, 0.74, 0.12), 0.1, C_FABRIC, Color(0.3, 0.32, 0.4), 0.4)   # спортивка
	_box(Vector3(-IX + 0.25, 0.25, 7.15), Vector3(0.4, 0.5, 1.2), 0.0, C_WOOD, WALNUT, 0.6)
	for k in 3:
		_box(Vector3(-IX + 0.27, 0.56, 6.75 + k * 0.38), Vector3(0.26, 0.1, 0.12), 0.0, C_LEATHER, [LEATHER_BLACK, Color(0.92, 0.92, 0.92), LEATHER_BROWN][k], 0.3)
	_solid(Vector3(-IX + 0.25, 0.25, 7.15), Vector3(0.4, 0.5, 1.2))
	# скамья ожидания вдоль западной стены
	_sofa(Vector3(-10.32, 0, 3.85), PI * 0.5, 1.7, LEATHER_BLACK)
	_plant(Vector3(-5.6, 0, 6.9), 0.9)
	_clock(Vector3(-7.5, 2.6, 1.3), Vector3.BACK)
	_frame_pic(Vector3(-5.11, 1.9, 6.7), Vector3.LEFT, 0.6, 0.6, C_CALENDAR, 0.02)
	_ceiling_lamp(Vector3(-8.0, H1, 4.6), 0.4, 5.5)
	_ceiling_lamp(Vector3(-8.0, H1, 2.0), 0.3, 4.0)
	# камера наблюдения над входом
	var cam := Vector3(-9.2, 3.35, IZ - 0.1)
	_box(cam, Vector3(0.1, 0.1, 0.2), 0.0, C_WHITE, TRIM)
	_box(cam + Vector3(0.05, -0.12, -0.18), Vector3(0.14, 0.13, 0.32), -0.5, C_WHITE, Color(0.92, 0.92, 0.9))
	_blob(cam + Vector3(0.12, -0.13, -0.32), Vector3(0.03, 0.03, 0.03), C_LAMP, GLOW, 0.3, 6, 3)

func _gym() -> void:
	_window(Vector3(-6.3, 0.95, -IZ), Vector3.BACK, 1.3, 1.5, Color(0, 0, 0, 0))
	_tube_lamp(Vector3(-7.2, H1, -1.6))
	_tube_lamp(Vector3(-7.2, H1, -5.6))
	# скамья для жима со стойками и штангой
	var bp := Vector3(-7.2, 0, -5.0)
	_box(bp + Vector3(0, 0.42, 0.2), Vector3(0.3, 0.1, 1.2), 0.0, C_LEATHER, LEATHER_RED, 0.4)
	_box(bp + Vector3(0, 0.2, 0.2), Vector3(0.1, 0.4, 1.0), 0.0, C_METAL, DARK, 0.6)
	_box(bp + Vector3(0, 0.02, 0.2), Vector3(0.4, 0.04, 1.1), 0.0, C_METAL, DARK, 0.6)
	for s: float in [-1.0, 1.0]:
		_box(bp + Vector3(s * 0.45, 0.6, -0.35), Vector3(0.06, 1.2, 0.06), 0.0, C_METAL, DARK, 0.6)
		_box(bp + Vector3(s * 0.45, 0.02, -0.35), Vector3(0.1, 0.04, 0.5), 0.0, C_METAL, DARK, 0.6)
	_cyl_ax(bp + Vector3(0, 1.12, -0.35), Vector3.RIGHT, 0.016, 1.9, C_METAL, STEEL, 8)
	for s: float in [-1.0, 1.0]:
		for k in 2:
			_cyl_ax(bp + Vector3(s * (0.62 + k * 0.06), 1.12, -0.35), Vector3.RIGHT, 0.24 - k * 0.06, 0.05, C_WHITE, Color(0.18, 0.18, 0.2) if k == 0 else Color(0.85, 0.2, 0.2), 16)
	_solid(bp + Vector3(0, 0.5, 0.0), Vector3(1.0, 1.0, 1.4))
	# груша на кронштейне
	var pb := Vector3(-6.0, 0, -1.6)
	_beam(Vector3(-5.12, 3.0, -1.6), pb + Vector3(0, 3.0, 0), 0.06, C_METAL, DARK)
	_beam(pb + Vector3(0, 3.0, 0), pb + Vector3(0, 2.35, 0), 0.015, C_WHITE, STEEL)
	_cyl(pb + Vector3(0, 0.95, 0), 0.2, 0.2, 1.3, C_BAG, WHITE, 14, 1.3, true, C_WHITE, Color(0.2, 0.2, 0.22), true)
	_solid(pb + Vector3(0, 1.6, 0), Vector3(0.4, 1.3, 0.4))
	# шведская стенка
	var wb := Vector3(-5.2, 0, -3.6)
	for s: float in [-1.0, 1.0]:
		_box(wb + Vector3(-0.05, 1.3, s * 0.45), Vector3(0.08, 2.6, 0.08), 0.0, C_WOOD, OAK, 0.6)
	for k in 10:
		_cyl_ax(wb + Vector3(-0.05, 0.25 + k * 0.25, 0), Vector3.BACK, 0.02, 0.9, C_WOOD, OAK, 6)
	# стойка с гантелями и гири
	var dr := Vector3(-8.3, 0, -IZ + 0.4)
	_box(dr + Vector3(0, 0.35, 0), Vector3(1.6, 0.06, 0.4), 0.0, C_METAL, DARK, 0.6)
	_box(dr + Vector3(0, 0.7, -0.05), Vector3(1.6, 0.06, 0.34), 0.0, C_METAL, DARK, 0.6)
	for s: float in [-1.0, 1.0]:
		_box(dr + Vector3(s * 0.78, 0.4, 0), Vector3(0.05, 0.8, 0.4), 0.0, C_METAL, DARK, 0.6)
	for k in 5:
		for row in 2:
			var c := dr + Vector3(-0.6 + k * 0.3, 0.42 + row * 0.35, -0.03 * row)
			var r := 0.05 + k * 0.008
			_cyl_ax(c, Vector3.RIGHT, 0.014, 0.24, C_METAL, STEEL, 6)
			for e: float in [-1.0, 1.0]:
				_cyl_ax(c + Vector3(e * 0.1, 0, 0), Vector3.RIGHT, r, 0.05, C_WHITE, Color(0.2, 0.2, 0.22), 8)
	_solid(dr + Vector3(0, 0.4, 0), Vector3(1.6, 0.8, 0.45))
	for k in 3:
		var kp := Vector3(-9.1 + k * 0.42, 0, -6.6)
		_blob(kp + Vector3(0, 0.14, 0), Vector3(0.14, 0.14, 0.14), C_WHITE, Color(0.22, 0.22, 0.25), 0.3, 10, 5)
		_cyl_ax(kp + Vector3(0, 0.3, 0), Vector3.RIGHT, 0.025, 0.16, C_WHITE, Color(0.22, 0.22, 0.25), 6)
	# зеркало во всю стену у груши — светлое стекло (окно без вида: просто голубая панель)
	_box(Vector3(-5.12, 1.4, -6.2), Vector3(0.04, 1.8, 2.6), 0.0, C_WHITE, Color(0.78, 0.9, 0.98))
	_box(Vector3(-5.11, 1.4, -6.2), Vector3(0.05, 1.86, 2.66), 0.0, C_WHITE, TRIM)
	_box(Vector3(-5.1, 1.4, -6.2), Vector3(0.03, 1.8, 2.6), 0.0, C_WHITE, Color(0.8, 0.92, 1.0))
	# плакат и часы
	_frame_pic(Vector3(-8.4, 2.1, -IZ + 0.01), Vector3.BACK, 0.9, 0.9, C_POSTER)
	_clock(Vector3(-8.9, 2.7, 1.1), Vector3.FORWARD, 0.2)
	_box(Vector3(-7.4, 0.012, -2.8), Vector3(2.4, 0.024, 2.0), 0.0, C_MAT, Color(0.5, 0.56, 0.75), 1.0)

func _hall() -> void:
	# --- второй свет: большие окна на юге в два яруса, люстра
	for x: float in [-3.0, 2.0]:
		_window(Vector3(x, 0.95, IZ), Vector3.FORWARD, 1.5, 1.8)
		_window(Vector3(x, F2 + 0.9, IZ), Vector3.FORWARD, 1.5, 1.8)
	_chandelier(Vector3(-0.5, 5.6, 2.6))
	# --- ковёр на стене (северная стена зала под галереей — нет: на южной стене второго света между окнами)
	_box(Vector3(-0.5, 5.25, IZ - 0.02), Vector3(2.2, 2.9, 0.03), 0.0, C_WHITE, DARK)
	_pic(Vector3(-0.5, 5.25, IZ - 0.04), Vector3.FORWARD, 2.1, 2.8, C_WCARPET)
	# --- герб на стене под галереей и портрет основателя
	_box(Vector3(-0.5, 2.15, -IZ + 0.02), Vector3(1.7, 1.7, 0.04), 0.0, C_WHITE, DARK)
	_pic(Vector3(-0.5, 2.15, -IZ + 0.045), Vector3.BACK, 1.6, 1.6, C_EMBLEM)
	for s: float in [-1.0, 1.0]:
		_sconce(Vector3(-0.5 + s * 1.35, 2.3, -IZ + 0.01), Vector3.BACK)
	_frame_pic(Vector3(-3.4, 2.0, -IZ + 0.01), Vector3.BACK, 1.0, 1.0, C_LANDSCAPE)
	_frame_pic(Vector3(2.4, 2.0, -IZ + 0.01), Vector3.BACK, 1.0, 1.0, C_PORTRAIT)
	# --- лаунж: диваны буквой П на ковре, журнальный столик, телевизор
	_rug(-3.8, -1.2, 2.2, 3.4, 0.004, C_RUG)
	_sofa(Vector3(-0.8, 0, -0.55), 0.0, 2.6, LEATHER_BROWN)              # спиной к северу
	_sofa(Vector3(-3.2, 0, 1.25), PI * 0.5, 2.0, LEATHER_BROWN)          # спиной к западу
	_sofa(Vector3(1.6, 0, 1.25), -PI * 0.5, 2.0, LEATHER_BROWN)
	_cushion(Vector3(-1.7, 0.66, -0.66), 0.2, Color(0.9, 0.75, 0.35))
	_cushion(Vector3(0.1, 0.66, -0.66), -0.2, Color(0.75, 0.25, 0.25))
	_cushion(Vector3(-3.3, 0.66, 0.6), PI * 0.5 + 0.2, Color(0.75, 0.25, 0.25))
	# столик: стекло на латунной раме
	var ct := Vector3(-0.8, 0, 1.2)
	_table(ct, 1.4, 0.8, 0.45, C_MARBLE, Color(0.25, 0.22, 0.26), GOLD)
	_cyl(ct + Vector3(0.3, 0.45, 0.1), 0.11, 0.09, 0.05, C_WHITE, Color(0.8, 0.9, 0.95), 12)   # пепельница
	_cyl(ct + Vector3(-0.35, 0.45, -0.05), 0.04, 0.035, 0.12, C_WHITE, Color(0.8, 0.9, 0.95), 8)   # стаканы
	_cyl(ct + Vector3(-0.22, 0.45, 0.12), 0.04, 0.035, 0.12, C_WHITE, Color(0.8, 0.9, 0.95), 8)
	_cyl(ct + Vector3(-0.5, 0.45, 0.15), 0.05, 0.05, 0.22, C_WHITE, Color(0.35, 0.6, 0.4), 8)   # бутылка
	_cyl(ct + Vector3(-0.5, 0.67, 0.15), 0.018, 0.018, 0.08, C_WHITE, Color(0.35, 0.6, 0.4), 6)
	_pic(ct + Vector3(0.05, 0.453, -0.1), Vector3.UP, 0.32, 0.42, C_CARDS, WHITE, Vector3(1, 0, 0.3).normalized())
	# телевизор на тумбе у южной стены, напротив дивана
	_tv_stand(Vector3(-0.8, 0, 3.75), PI, 1.8)
	_crt_tv(Vector3(-0.8, 0.6, 3.75), PI, 1.15)
	_box(Vector3(-0.1, 0.65, 3.7), Vector3(0.36, 0.08, 0.3), 0.0, C_WHITE, Color(0.2, 0.2, 0.24))     # видак
	_plant(Vector3(-4.4, 0, 6.9))
	_plant(Vector3(3.4, 0, 6.9))
	# --- бильярд под галереей, ближе к бару
	_billiard(Vector3(1.7, 0, -5.4))
	_pendant(Vector3(1.7, H1, -5.4), 0.9, 0.3, Color(0.2, 0.42, 0.3), 3.4)
	_pendant(Vector3(0.9, H1, -5.4), 0.9, 0.3, Color(0.2, 0.42, 0.3), 3.4)
	_pendant(Vector3(2.5, H1, -5.4), 0.9, 0.3, Color(0.2, 0.42, 0.3), 3.4)
	# стойка с киями
	var cr := Vector3(3.83, 0, -1.9)
	_box(cr + Vector3(-0.04, 1.2, 0), Vector3(0.06, 1.4, 0.7), 0.0, C_WOOD, WALNUT, 0.6)
	for k in 5:
		_beam(cr + Vector3(-0.1, 0.1, -0.26 + k * 0.13), cr + Vector3(-0.1, 1.75, -0.26 + k * 0.13), 0.028, C_WOOD, OAK.lightened(0.1))
	# --- кресла и столик для нард под галереей у запада
	_armchair(Vector3(-3.6, 0, -5.9), PI * 0.5 + 0.3, LEATHER_BLACK)
	_armchair(Vector3(-1.9, 0, -5.9), -PI * 0.5 - 0.3, LEATHER_BLACK)
	_table(Vector3(-2.75, 0, -5.7), 0.7, 0.7, 0.55, C_NARDY, WHITE, WALNUT)
	_ceiling_lamp(Vector3(-2.75, H1, -5.5), 0.3, 4.5)
	_ceiling_lamp(Vector3(-0.5, H1, -4.4), 0.3, 4.0)
	# торшер у дивана
	_floor_lamp(Vector3(-3.4, 0, -0.5))
	_floor_lamp(Vector3(1.8, 0, -0.5))
	# радиаторы-бра по стенам второго света
	_sconce(Vector3(-4.89, 2.4, 6.8), Vector3.RIGHT)
	_sconce(Vector3(3.89, 2.4, 6.8), Vector3.LEFT)
	_sconce(Vector3(-4.89, 2.4, 0.6), Vector3.RIGHT)
	_sconce(Vector3(3.89, 2.4, 0.6), Vector3.LEFT)

func _armchair(p: Vector3, yaw: float, col: Color) -> void:
	_sofa(p, yaw, 1.05, col)

func _floor_lamp(p: Vector3) -> void:
	_cyl(p, 0.18, 0.15, 0.04, C_WHITE, GOLD, 12)
	_cyl(p, 0.02, 0.02, 1.5, C_WHITE, GOLD, 6)
	_cyl(p + Vector3(0, 1.35, 0), 0.28, 0.17, 0.32, C_LAMP, GLOW, 14, 1.0, false)
	_lamp(p + Vector3(0, 1.4, 0), 2.8)
	_solid(p + Vector3(0, 0.8, 0), Vector3(0.3, 1.6, 0.3))

func _billiard(p: Vector3) -> void:
	var w := 2.6
	var d := 1.45
	var h := 0.8
	_box(p + Vector3(0, h - 0.18, 0), Vector3(w, 0.22, d), 0.0, C_WOOD, WALNUT, 0.7)
	_box(p + Vector3(0, h - 0.06, 0), Vector3(w - 0.24, 0.02, d - 0.24), 0.0, C_FELT, WHITE, 0.8)
	for s: float in [-1.0, 1.0]:   # борта
		_box(p + Vector3(0, h - 0.02, s * (d * 0.5 - 0.07)), Vector3(w, 0.1, 0.14), 0.0, C_WOOD, WALNUT.darkened(0.1), 0.7, C_WOOD, WALNUT)
		_box(p + Vector3(s * (w * 0.5 - 0.07), h - 0.02, 0), Vector3(0.14, 0.1, d - 0.28), 0.0, C_WOOD, WALNUT.darkened(0.1), 0.7, C_WOOD, WALNUT)
		_box(p + Vector3(0, h - 0.03, s * (d * 0.5 - 0.16)), Vector3(w - 0.3, 0.05, 0.04), 0.0, C_FELT, Color(0.8, 0.9, 0.8), 0.8)
	for sx: float in [-1.0, 0.0, 1.0]:   # лузы
		for sz: float in [-1.0, 1.0]:
			_cyl(p + Vector3(sx * (w * 0.5 - 0.13), h - 0.05, sz * (d * 0.5 - 0.13)), 0.065, 0.065, 0.02, C_WHITE, Color(0.1, 0.1, 0.12), 10)
	for sx: float in [-1.0, 1.0]:   # ноги-тумбы
		for sz: float in [-1.0, 1.0]:
			_box(p + Vector3(sx * (w * 0.5 - 0.22), (h - 0.28) * 0.5, sz * (d * 0.5 - 0.22)), Vector3(0.18, h - 0.28, 0.18), 0.0, C_WOOD, WALNUT.darkened(0.15), 0.7)
	# шары пирамидой + биток
	var top := p + Vector3(0, h - 0.05 + 0.03, 0)
	var cols := [Color(0.95, 0.8, 0.2), Color(0.2, 0.4, 0.9), Color(0.9, 0.25, 0.2), Color(0.5, 0.25, 0.6), Color(0.95, 0.5, 0.15), Color(0.2, 0.6, 0.3), Color(0.6, 0.2, 0.15), Color(0.1, 0.1, 0.1), Color(0.95, 0.9, 0.85)]
	var k := 0
	for row in 4:
		for j in row + 1:
			_blob(top + Vector3(0.45 + row * 0.055, 0, (j - row * 0.5) * 0.062), Vector3(0.03, 0.03, 0.03), C_WHITE, cols[k % cols.size()], 0.3, 8, 4)
			k += 1
	_blob(top + Vector3(-0.6, 0, 0.1), Vector3(0.03, 0.03, 0.03), C_WHITE, Color(0.98, 0.98, 0.96), 0.3, 8, 4)
	_beam(top + Vector3(-0.66, 0.02, 0.12), top + Vector3(-1.9, 0.12, 0.5), 0.022, C_WOOD, OAK)   # кий на столе
	_solid(p + Vector3(0, h * 0.5, 0), Vector3(w, h, d))

func _bar() -> void:
	_window(Vector3(8.6, 0.95, IZ), Vector3.FORWARD, 1.3, 1.6, Color(0.24, 0.2, 0.3))
	# стойка вдоль зала: тёмные панели, мраморный верх, латунная подножка
	_box(Vector3(6.4, 0.55, 4.1), Vector3(0.6, 1.1, 3.4), 0.0, C_PANEL, WHITE, 1.0)
	_box(Vector3(6.35, 1.13, 4.1), Vector3(0.78, 0.06, 3.5), 0.0, C_MARBLE, Color(0.3, 0.28, 0.3), 0.6)
	_box(Vector3(7.0, 0.55, 2.55), Vector3(1.6, 1.1, 0.5), 0.0, C_PANEL, WHITE, 1.0)          # загиб к кухне
	_box(Vector3(7.0, 1.13, 2.52), Vector3(1.7, 0.06, 0.64), 0.0, C_MARBLE, Color(0.3, 0.28, 0.3), 0.6)
	_box(Vector3(6.04, 0.12, 4.1), Vector3(0.05, 0.05, 3.4), 0.0, C_WHITE, GOLD)
	_solid(Vector3(6.4, 0.6, 4.1), Vector3(0.78, 1.2, 3.5))
	_solid(Vector3(7.0, 0.6, 2.52), Vector3(1.7, 1.2, 0.64))
	for k in 4:
		_stool(Vector3(5.6, 0, 2.75 + k * 0.85))
	# пивные краны
	var tp := Vector3(6.45, 1.16, 3.1)
	_box(tp + Vector3(0, 0.25, 0), Vector3(0.12, 0.5, 0.5), 0.0, C_METAL, STEEL, 0.5)
	for k in 3:
		_beam(tp + Vector3(-0.06, 0.4, -0.15 + k * 0.15), tp + Vector3(-0.18, 0.4, -0.15 + k * 0.15), 0.03, C_WHITE, STEEL)
		_box(tp + Vector3(-0.06, 0.55, -0.15 + k * 0.15), Vector3(0.04, 0.16, 0.05), 0.0, C_WHITE, [GOLD, Color(0.85, 0.25, 0.25), Color(0.2, 0.3, 0.6)][k])
	for k in 3:   # бокалы с пивом
		_cyl(Vector3(6.25, 1.16, 4.3 + k * 0.24), 0.04, 0.05, 0.16, C_WHITE, Color(0.98, 0.82, 0.4), 10)
		_cyl(Vector3(6.25, 1.32, 4.3 + k * 0.24), 0.05, 0.05, 0.03, C_WHITE, Color(1, 1, 0.98), 10)
	_cyl(Vector3(6.3, 1.16, 5.4), 0.1, 0.08, 0.04, C_WHITE, Color(0.75, 0.86, 0.9), 12)     # пепельница
	# стена за стойкой: шкаф, зеркальные полки с бутылками, неон
	var wx := IX - 0.02
	_box(Vector3(wx - 0.2, 0.5, 4.9), Vector3(0.42, 1.0, 3.8), 0.0, C_WOOD, WALNUT, 0.6)
	_box(Vector3(wx - 0.2, 1.02, 4.9), Vector3(0.46, 0.04, 3.9), 0.0, C_MARBLE, Color(0.3, 0.28, 0.3), 0.6)
	_solid(Vector3(wx - 0.2, 0.5, 4.9), Vector3(0.42, 1.0, 3.8))
	_box(Vector3(wx - 0.01, 1.95, 4.9), Vector3(0.04, 1.5, 3.5), 0.0, C_WHITE, WALNUT)
	_pic(Vector3(wx - 0.035, 1.95, 4.9), Vector3.LEFT, 3.4, 1.4, C_BOTTLES)
	_pic(Vector3(wx - 0.04, 3.05, 4.9), Vector3.LEFT, 1.2, 0.5, C_BARSIGN, GLOW)
	for k in 3:   # бутылки и шейкер на шкафу
		_cyl(Vector3(wx - 0.2, 1.04, 3.6 + k * 0.3), 0.045, 0.045, 0.24, C_WHITE, [Color(0.3, 0.55, 0.35), Color(0.8, 0.55, 0.25), Color(0.6, 0.2, 0.25)][k], 8)
	_cyl(Vector3(wx - 0.2, 1.04, 6.4), 0.05, 0.04, 0.2, C_METAL, STEEL, 8)
	for k in 3:
		_pendant(Vector3(6.4, H1, 3.0 + k * 1.1), 1.05, 0.2, Color(0.85, 0.55, 0.2), 3.0)
	# кухонный угол у северной стены (бар | касса)
	_fridge(Vector3(10.35, 0, 1.45), 0.0)
	_box(Vector3(8.9, 0.45, 1.42), Vector3(1.9, 0.9, 0.6), 0.0, C_WOOD, Color(0.92, 0.9, 0.86), 0.6, C_MARBLE, WHITE)
	_solid(Vector3(8.9, 0.45, 1.42), Vector3(1.9, 0.9, 0.6))
	for k in 3:   # ящики шкафа
		_pic(Vector3(8.3 + k * 0.6, 0.45, 1.725), Vector3.BACK, 0.54, 0.8, C_WHITE, Color(0.86, 0.84, 0.8))
		_box(Vector3(8.3 + k * 0.6, 0.78, 1.74), Vector3(0.2, 0.03, 0.03), 0.0, C_WHITE, GOLD)
	_cyl(Vector3(8.5, 0.9, 1.4), 0.15, 0.13, 0.16, C_WHITE, Color(0.95, 0.95, 0.96), 12)     # кастрюля на плите
	_box(Vector3(9.4, 0.92, 1.4), Vector3(0.5, 0.04, 0.32), 0.0, C_WOOD, OAK, 0.4)          # доска
	_blob(Vector3(9.3, 0.98, 1.4), Vector3(0.06, 0.05, 0.06), C_WHITE, Color(0.9, 0.3, 0.25), 0.3, 6, 3)
	_pic(Vector3(8.9, 1.85, 1.115), Vector3.BACK, 2.0, 1.0, C_KSHELF)
	_frame_pic(Vector3(8.6, 2.6, IZ - 0.01), Vector3.FORWARD, 0.7, 0.7, C_POSTER)
	_frame_pic(Vector3(4.12, 1.9, 6.85), Vector3.RIGHT, 0.6, 0.6, C_DARTS, 0.05)
	_clock(Vector3(7.4, 2.7, 1.11), Vector3.BACK, 0.18)
	_plant(Vector3(4.6, 0, 7.3), 0.85)

func _cash_room() -> void:
	# стол пересчёта: деньги пачками, счётная машинка, лампа
	var t := Vector3(7.4, 0, -3.8)
	_table(t, 2.2, 1.1, 0.8, C_WOOD, Color(0.62, 0.6, 0.58), DARK, 0.0, 1.0)
	_pendant(Vector3(7.4, H1, -3.8), 1.3, 0.34, Color(0.25, 0.4, 0.3), 3.8)
	for k in 6:
		var mp := t + Vector3(-0.8 + (k % 3) * 0.26, 0.8, -0.25 + (k / 3) * 0.2)
		_money_stack(mp, 0.05 * k, 1 + (k * 7) % 4)
	for k in 4:
		_money_stack(t + Vector3(0.3 + k * 0.2, 0.8, 0.3), 1.2 + 0.1 * k, 2 + k % 2)
	# счётная машинка
	var mc := t + Vector3(0.55, 0.8, -0.2)
	_box(mc + Vector3(0, 0.1, 0), Vector3(0.3, 0.2, 0.26), 0.0, C_WHITE, Color(0.86, 0.86, 0.84))
	_box(mc + Vector3(0, 0.22, -0.05), Vector3(0.2, 0.06, 0.12), 0.0, C_WHITE, DARK)
	_pic(mc + Vector3(0, 0.15, 0.131), Vector3.BACK, 0.16, 0.06, C_TV, GLOW)
	_money_stack(mc + Vector3(0, 0.25, -0.05), 0.0, 1)
	for s: float in [-1.0, 1.0]:
		_chair(t + Vector3(s * 0.55, 0, 0.85), PI, DARK, Color(0.3, 0.3, 0.34))
	# сейф, стеллаж с коробками, ящики
	_safe(Vector3(10.35, 0, -6.6), -PI * 0.5, 1.15)
	_safe(Vector3(10.35, 0, -5.4), -PI * 0.5, 0.85)
	var sh := Vector3(5.0, 0, -IZ + 0.35)
	for k in 4:
		_box(sh + Vector3(0.9, 0.05 + k * 0.6, 0), Vector3(1.9, 0.04, 0.5), 0.0, C_METAL, STEEL, 0.6)
	for s: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(sh + Vector3(0.9 + s * 0.93, 0.95, sz * 0.23), Vector3(0.04, 1.9, 0.04), 0.0, C_METAL, DARK, 0.6)
	_solid(sh + Vector3(0.9, 0.95, 0), Vector3(1.9, 1.9, 0.5))
	for k in 3:
		for j in 3:
			if (k + j) % 4 == 3: continue
			var bs := Vector3(0.48, 0.36 + 0.06 * (j % 2), 0.4)
			_carton(sh + Vector3(0.3 + j * 0.6, 0.07 + k * 0.6, 0), bs, 0.05 * (j - 1))
	_crate(Vector3(9.8, 0, -1.0), 0.8, 0.2)
	_crate(Vector3(9.8, 0.8, -1.0), 0.6, -0.15)
	_crate(Vector3(8.9, 0, -0.4), 0.7, 0.5)
	_carton(Vector3(5.0, 0, -1.0), Vector3(0.6, 0.45, 0.5), 0.3)
	_carton(Vector3(5.1, 0.45, -1.0), Vector3(0.5, 0.35, 0.4), 0.1)
	_frame_pic(Vector3(IX - 0.01, 1.9, -2.8), Vector3.LEFT, 1.1, 1.1, C_CORK, 0.03)
	_pic(Vector3(7.4, 3.0, -IZ + 0.012), Vector3.BACK, 0.6, 0.6, C_VENT)
	_frame_pic(Vector3(5.6, 1.9, 0.89), Vector3.FORWARD, 0.55, 0.55, C_CALENDAR, 0.02)

# ======================================================================= второй этаж
func _gallery() -> void:
	# перила галереи над залом и вдоль проёма площадки
	_railing(Vector3(-4.9, F2, -3.06), Vector3(3.9, F2, -3.06), 1.0)
	# площадка лестницы: свет, растение, огнетушитель
	_ceiling_lamp(Vector3(-8.0, H2, -7.2), 0.3, 4.5)
	_ceiling_lamp(Vector3(-2.5, H2, -5.5), 0.35, 5.0)
	_ceiling_lamp(Vector3(1.8, H2, -5.5), 0.35, 5.0)
	_plant(Vector3(3.45, F2, -3.55), 0.9)
	_cyl(Vector3(-10.6, F2, -7.5), 0.09, 0.09, 0.5, C_WHITE, Color(0.9, 0.15, 0.15), 10)
	_cyl(Vector3(-10.6, F2 + 0.5, -7.5), 0.04, 0.03, 0.08, C_WHITE, DARK, 8)
	# у стены галереи: диванчик, картины, часы
	_sofa(Vector3(-0.6, F2, -7.3), 0.0, 2.2, LEATHER_RED)
	_cushion(Vector3(-1.2, F2 + 0.66, -7.38), 0.25, Color(0.95, 0.82, 0.45))
	_frame_pic(Vector3(-3.4, F2 + 1.8, -IZ + 0.01), Vector3.BACK, 0.9, 0.9, C_LANDSCAPE)
	_frame_pic(Vector3(2.4, F2 + 1.8, -IZ + 0.01), Vector3.BACK, 0.8, 0.8, C_POSTER)
	_clock(Vector3(-0.6, F2 + 2.3, -IZ + 0.01), Vector3.BACK, 0.24)
	_table(Vector3(2.9, F2, -7.3), 0.5, 0.5, 0.6, C_MARBLE, Color(0.3, 0.28, 0.3), GOLD)
	_cyl(Vector3(2.9, F2 + 0.6, -7.3), 0.1, 0.12, 0.3, C_WHITE, Color(0.25, 0.45, 0.75), 12)
	_blob(Vector3(2.9, F2 + 1.0, -7.3), Vector3(0.18, 0.16, 0.18), C_LEAVES, Color(0.95, 0.5, 0.55), 0.3, 8, 4)
	# бра на стене второго света (видно из зала)
	_sconce(Vector3(-4.89, F2 + 2.0, 2.4), Vector3.RIGHT)
	_sconce(Vector3(3.89, F2 + 2.0, 2.4), Vector3.LEFT)
	_frame_pic(Vector3(-4.89, F2 + 1.4, 5.2), Vector3.RIGHT, 1.3, 1.3, C_PORTRAIT)
	_frame_pic(Vector3(3.89, F2 + 1.4, 5.2), Vector3.LEFT, 1.3, 1.3, C_LANDSCAPE)
	_frame_pic(Vector3(-4.89, F2 + 1.4, -0.4), Vector3.RIGHT, 1.0, 1.0, C_POSTER)

func _rest_room() -> void:
	_window(Vector3(-IX, F2 + 0.9, 4.4), Vector3.RIGHT, 1.4, 1.6, Color(0.3, 0.42, 0.6))
	_window(Vector3(-7.4, F2 + 0.9, IZ), Vector3.FORWARD, 1.4, 1.6, Color(0.3, 0.42, 0.6))
	_rug(-9.1, -2.2, -5.6, 1.0, F2 + 0.004, C_RUG2)
	# карточный стол со стульями
	var ct := Vector3(-7.4, F2, 4.4)
	_table(ct, 1.2, 1.2, 0.76, C_CARDS, WHITE, WALNUT)
	for k in 4:
		var a := TAU * k / 4.0
		_chair(ct + Vector3(sin(a) * 0.85, 0, cos(a) * 0.85), a + PI, WALNUT, Color(0.2, 0.4, 0.3))
	_pendant(Vector3(-7.4, H2, 4.4), 1.1, 0.32, Color(0.2, 0.42, 0.3), 3.6)
	# диван, телевизор, столик с нардами
	_sofa(Vector3(-7.3, F2, -2.2), 0.0, 2.4, LEATHER_BLACK)
	_cushion(Vector3(-8.1, F2 + 0.66, -2.3), 0.2, Color(0.9, 0.3, 0.3))
	_table(Vector3(-7.3, F2, -0.6), 0.9, 0.6, 0.42, C_NARDY, WHITE, WALNUT)
	_tv_stand(Vector3(-7.3, F2, 0.7), PI, 1.4)
	_crt_tv(Vector3(-7.3, F2 + 0.6, 0.7), PI, 0.95)
	_armchair(Vector3(-5.9, F2, -0.6), -PI * 0.5, LEATHER_BROWN)
	# дартс, календарь, постер, правила
	_frame_pic(Vector3(-5.11, F2 + 1.7, 4.9), Vector3.LEFT, 0.6, 0.6, C_DARTS, 0.05)
	_frame_pic(Vector3(-9.34, F2 + 1.7, -3.4), Vector3.RIGHT, 0.6, 0.6, C_CALENDAR, 0.02)
	_frame_pic(Vector3(-8.3, F2 + 1.7, -6.49), Vector3.BACK, 0.9, 0.9, C_POSTER)
	_frame_pic(Vector3(-6.1, F2 + 1.6, -6.49), Vector3.BACK, 0.9, 0.9, C_CHALK, 0.03)
	# холодильник и стеллаж
	_fridge(Vector3(-9.9, F2, 7.4), PI)
	_bookcase(Vector3(-5.35, F2, 1.6), -PI * 0.5, 1.4, 2.1)
	_plant(Vector3(-5.6, F2, 7.3))
	_ceiling_lamp(Vector3(-7.3, H2, -1.0), 0.35, 5.0)

func _boss_office() -> void:
	_window(Vector3(IX, F2 + 0.9, -5.8), Vector3.LEFT, 1.2, 1.7, Color(0.55, 0.16, 0.18))
	_window(Vector3(IX, F2 + 0.9, -0.2), Vector3.LEFT, 1.2, 1.7, Color(0.55, 0.16, 0.18))
	_rug(6.2, -5.2, 10.3, -0.8, F2 + 0.004, C_RUG)
	# табличка у двери (со стороны галереи)
	_box(Vector3(3.88, F2 + 1.55, -6.4), Vector3(0.03, 0.26, 0.5), 0.0, C_WHITE, DARK)
	_pic(Vector3(3.865, F2 + 1.55, -6.4), Vector3.LEFT, 0.48, 0.24, C_PLATE)
	# стол главного: массив, кожаный верх; хозяин сидит спиной к гербу, лицом к двери
	var dk := Vector3(8.4, F2, -3.0)
	var b := Basis(Vector3.UP, -PI * 0.5)
	_boxb(dk + Vector3(0, 0.39, 0), Vector3(2.4, 0.78, 1.1), b, C_PANEL, WHITE, 1.0)
	_boxb(dk + Vector3(0, 0.8, 0), Vector3(2.55, 0.05, 1.2), b, C_WOOD, WALNUT, 0.8)
	_boxb(dk + Vector3(0, 0.828, 0), Vector3(1.8, 0.008, 0.7), b, C_LEATHER, Color(0.2, 0.34, 0.26), 0.5)
	_solid(dk + Vector3(0, 0.4, 0), Vector3(1.2, 0.85, 2.55))
	var tp := dk + Vector3(0, 0.83, 0)
	_crt_monitor(tp + Vector3(0.3, 0, -0.75), PI * 0.5 - 0.5)
	_box(tp + Vector3(0.1, 0.012, -0.45), Vector3(0.18, 0.024, 0.46), 0.0, C_WHITE, Color(0.9, 0.88, 0.84))   # клавиатура
	_pic(tp + Vector3(-0.1, 0.003, 0.2), Vector3.UP, 0.3, 0.42, C_NEWS, WHITE, Vector3(-0.2, 0, -1).normalized())
	_money_stack(tp + Vector3(-0.25, 0, 0.75), 0.4, 3)
	_money_stack(tp + Vector3(-0.05, 0, 0.92), 0.1, 2)
	# лампа «банкирская» с зелёным абажуром
	var lp := tp + Vector3(0.35, 0, 0.75)
	_cyl(lp, 0.08, 0.07, 0.03, C_WHITE, GOLD, 10)
	_cyl(lp, 0.012, 0.012, 0.32, C_WHITE, GOLD, 6)
	_cyl_ax(lp + Vector3(0, 0.36, 0), Vector3.BACK, 0.07, 0.36, C_WHITE, Color(0.15, 0.5, 0.3), 10)
	_cyl_ax(lp + Vector3(0, 0.33, 0), Vector3.BACK, 0.04, 0.3, C_LAMP, GLOW, 8)
	_lamp(lp + Vector3(-0.2, 0.25, 0), 2.2)
	# телефон, стакан, пепельница с сигарой
	_box(tp + Vector3(0.3, 0.04, 0.2), Vector3(0.22, 0.08, 0.2), 0.0, C_WHITE, Color(0.7, 0.16, 0.16))
	_cyl_ax(tp + Vector3(0.3, 0.11, 0.2), Vector3.BACK, 0.03, 0.22, C_WHITE, Color(0.7, 0.16, 0.16), 8)
	_cyl(tp + Vector3(-0.3, 0, -0.2), 0.045, 0.04, 0.1, C_WHITE, Color(0.9, 0.7, 0.35), 10)
	_cyl(tp + Vector3(-0.3, 0, -0.5), 0.09, 0.08, 0.04, C_WHITE, Color(0.75, 0.86, 0.9), 12)
	_cyl_ax(tp + Vector3(-0.29, 0.05, -0.49), Vector3(1, 0, 0.4), 0.012, 0.14, C_WHITE, Color(0.45, 0.28, 0.16), 6)
	_office_chair(dk + Vector3(0.95, 0, 0), -PI * 0.5, LEATHER_BLACK, true)
	_chair(dk + Vector3(-1.0, 0, -0.55), PI * 0.5, WALNUT, LEATHER_RED)
	_chair(dk + Vector3(-1.0, 0, 0.55), PI * 0.5, WALNUT, LEATHER_RED)
	# за спиной: герб между бра
	_box(Vector3(IX - 0.02, F2 + 1.95, -3.0), Vector3(0.04, 1.5, 1.5), 0.0, C_WHITE, DARK)
	_pic(Vector3(IX - 0.045, F2 + 1.95, -3.0), Vector3.LEFT, 1.42, 1.42, C_EMBLEM)
	_sconce(Vector3(IX - 0.01, F2 + 2.1, -4.3), Vector3.LEFT)
	_sconce(Vector3(IX - 0.01, F2 + 2.1, -1.7), Vector3.LEFT)
	_plant(Vector3(10.35, F2, -1.6), 0.8)
	# северная стена: диван, портрет, сейф в углу, глобус-бар у двери
	_sofa(Vector3(7.7, F2, -7.33), 0.0, 2.0, LEATHER_BROWN)
	_cushion(Vector3(7.2, F2 + 0.66, -7.42), 0.2, Color(0.95, 0.82, 0.45))
	_frame_pic(Vector3(7.7, F2 + 1.85, -IZ + 0.01), Vector3.BACK, 0.9, 1.1, C_PORTRAIT)
	_safe(Vector3(10.2, F2, -7.45), 0.0, 1.0)
	_money_stack(Vector3(10.2, F2 + 1.1, -7.45), 0.2, 4)
	_globe(Vector3(5.0, F2, -7.0))
	# западная стена: книжные шкафы; южная (к переговорной): аквариум и пейзаж
	_bookcase(Vector3(4.35, F2, -2.2), PI * 0.5, 1.6, 2.4)
	_bookcase(Vector3(4.35, F2, -0.5), PI * 0.5, 1.6, 2.4)
	_aquarium(Vector3(6.2, F2, 0.62), PI)
	_frame_pic(Vector3(7.75, F2 + 1.9, 0.89), Vector3.FORWARD, 1.1, 0.95, C_LANDSCAPE)
	_ceiling_lamp(Vector3(8.0, H2, -3.0), 0.45, 6.0)
	_chandelier_small(Vector3(8.0, H2 - 0.6, -3.0))
	_ceiling_lamp(Vector3(6.0, H2, -6.2), 0.3, 4.0)

func _chandelier_small(c: Vector3) -> void:
	_cyl(c, 0.01, 0.01, 0.6, C_WHITE, GOLD, 4)
	for k in 5:
		var a := TAU * k / 5.0
		var tip := c + Vector3(cos(a), 0, sin(a)) * 0.45
		_beam(c, tip, 0.025, C_WHITE, GOLD)
		_cyl(tip, 0.09, 0.05, 0.13, C_LAMP, GLOW, 8)
	_blob(c, Vector3(0.1, 0.08, 0.1), C_WHITE, GOLD, 0.3, 8, 4)

func _crt_monitor(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	_boxb(p + Vector3(0, 0.03, 0), Vector3(0.3, 0.06, 0.26), b, C_WHITE, Color(0.9, 0.88, 0.84))
	_boxb(p + b * Vector3(0, 0.26, -0.04), Vector3(0.42, 0.36, 0.38), b, C_WHITE, Color(0.9, 0.88, 0.84))
	_boxb(p + b * Vector3(0, 0.25, -0.28), Vector3(0.3, 0.26, 0.16), b, C_WHITE, Color(0.86, 0.84, 0.8))
	_pic(p + b * Vector3(0, 0.27, 0.152), b.z, 0.32, 0.25, C_CCTV, GLOW)

func _aquarium(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	_boxb(p + Vector3(0, 0.4, 0), Vector3(1.6, 0.8, 0.5), b, C_PANEL, WHITE, 1.0)
	_boxb(p + Vector3(0, 0.82, 0), Vector3(1.66, 0.04, 0.54), b, C_WOOD, WALNUT, 0.6)
	_boxb(p + Vector3(0, 1.22, 0), Vector3(1.56, 0.76, 0.46), b, C_WHITE, Color(0.5, 0.8, 0.95, 0.0))
	_pic(p + b * Vector3(0, 1.22, 0.235), b.z, 1.54, 0.74, C_AQUA, GLOW)
	_boxb(p + Vector3(0, 1.64, 0), Vector3(1.62, 0.08, 0.52), b, C_WOOD, WALNUT, 0.6)
	_lamp(p + b * Vector3(0, 1.2, 0.8), 2.2)
	_solid(p + Vector3(0, 0.85, 0), Vector3(1.66, 1.7, 0.54), yaw)

func _globe(p: Vector3) -> void:
	_cyl(p, 0.22, 0.18, 0.05, C_WOOD, WALNUT, 10)
	for k in 3:
		var a := TAU * k / 3.0
		_beam(p + Vector3(cos(a) * 0.18, 0.04, sin(a) * 0.18), p + Vector3(cos(a) * 0.3, 0.75, sin(a) * 0.3), 0.04, C_WOOD, WALNUT)
	_cyl(p + Vector3(0, 0.72, 0), 0.4, 0.4, 0.04, C_WOOD, WALNUT, 16, 1.0, true)
	_blob(p + Vector3(0, 0.98, 0), Vector3(0.32, 0.32, 0.32), C_MAP, Color(0.85, 0.95, 1.0), 0.9, 14, 8)
	_solid(p + Vector3(0, 0.6, 0), Vector3(0.8, 1.2, 0.8))

func _meeting_room() -> void:
	_window(Vector3(IX, F2 + 0.9, 4.4), Vector3.LEFT, 1.4, 1.7, Color(0.24, 0.3, 0.5))
	_window(Vector3(7.4, F2 + 0.9, IZ), Vector3.FORWARD, 1.4, 1.7, Color(0.24, 0.3, 0.5))
	# длинный стол на 8 персон
	var t := Vector3(7.4, F2, 4.4)
	_table(t, 3.4, 1.2, 0.77, C_WOOD, WALNUT, WALNUT.darkened(0.15), 0.0, 1.2)
	for k in 3:
		for s: float in [-1.0, 1.0]:
			_chair(t + Vector3(-1.1 + k * 1.1, 0, s * 0.85), 0.0 if s < 0 else PI, WALNUT, Color(0.24, 0.32, 0.55))
	_office_chair(t + Vector3(-2.05, 0, 0), PI * 0.5, LEATHER_BLACK, true)
	_chair(t + Vector3(2.05, 0, 0), -PI * 0.5, WALNUT, Color(0.24, 0.32, 0.55))
	for k in 5:   # бумаги, графин, стаканы
		_pic(t + Vector3(-1.2 + k * 0.6, 0.772, (k % 2 - 0.5) * 0.6), Vector3.UP, 0.21, 0.3, C_NEWS, WHITE, Vector3(1, 0, 0.15 * (k - 2)).normalized())
	_cyl(t + Vector3(0.1, 0.77, 0.0), 0.08, 0.06, 0.26, C_WHITE, Color(0.75, 0.9, 0.95), 10)
	for k in 3:
		_cyl(t + Vector3(-0.2 + k * 0.2, 0.77, 0.15), 0.035, 0.03, 0.1, C_WHITE, Color(0.85, 0.95, 0.98), 8)
	# карта города с булавками, доска со схемой, правила
	_frame_pic(Vector3(4.12, F2 + 1.8, 4.4), Vector3.RIGHT, 2.2, 1.6, C_MAP, 0.04)
	_frame_pic(Vector3(7.4, F2 + 1.8, 1.11), Vector3.BACK, 1.3, 1.3, C_CORK, 0.03)
	_frame_pic(Vector3(5.5, F2 + 1.7, 1.11), Vector3.BACK, 0.9, 0.9, C_CHALK, 0.03)
	_clock(Vector3(10.1, F2 + 2.4, 1.11), Vector3.BACK, 0.22)
	_plant(Vector3(10.3, F2, 7.3))
	_plant(Vector3(4.6, F2, 7.3), 0.85)
	_pendant(Vector3(6.6, H2, 4.4), 0.9, 0.28, Color(0.85, 0.7, 0.4), 3.6)
	_pendant(Vector3(8.2, H2, 4.4), 0.9, 0.28, Color(0.85, 0.7, 0.4), 3.6)
	# кулер с водой
	var wc := Vector3(10.4, F2, 2.0)
	_box(wc + Vector3(0, 0.5, 0), Vector3(0.36, 1.0, 0.36), 0.0, C_WHITE, Color(0.95, 0.95, 0.96))
	_cyl(wc + Vector3(0, 1.0, 0), 0.16, 0.16, 0.42, C_WHITE, Color(0.55, 0.8, 0.98), 12)
	_box(wc + Vector3(-0.19, 0.75, 0), Vector3(0.04, 0.06, 0.12), 0.0, C_WHITE, Color(0.3, 0.5, 0.9))
	_solid(wc + Vector3(0, 0.7, 0), Vector3(0.4, 1.4, 0.4))

# ======================================================================= двери
## Распахнутые полотна в проёмах: hinge — петля у косяка, along — вдоль стены к другому косяку,
## into — в какую комнату открывается. Полотно с филёнками, ручки с обеих сторон, тонкая коллизия.
func _door_leaf(hinge: Vector3, along: Vector3, into: Vector3, w: float, h: float, ang_deg: float, steel := false) -> void:
	var a := deg_to_rad(ang_deg)
	var d := (along * cos(a) + into * sin(a)).normalized()
	var nl := Vector3(-d.z, 0, d.x)
	var yaw := atan2(-d.z, d.x)
	var ww := w - 0.04
	var c := hinge + d * (ww * 0.5 + 0.02) + Vector3(0, h * 0.5, 0)
	var body := Color(0.66, 0.68, 0.72) if steel else WALNUT
	_box(c, Vector3(ww, h - 0.02, 0.05), yaw, C_WHITE, body.darkened(0.1))
	for sd: float in [1.0, -1.0]:
		_pic(c + nl * sd * 0.027, nl * sd, ww - 0.01, h - 0.03, C_DOOR_STEEL if steel else C_DOOR)
		# ручка-скоба у свободного края
		var hp := hinge + d * (ww - 0.08) + Vector3(0, 1.02, 0) + nl * sd * 0.07
		_box(hp, Vector3(0.16, 0.03, 0.03), yaw, C_WHITE, GOLD if not steel else Color(0.9, 0.9, 0.94))
		_box(hp - nl * sd * 0.03 + d * 0.06, Vector3(0.03, 0.03, 0.05), yaw, C_WHITE, GOLD if not steel else Color(0.9, 0.9, 0.94))
		_box(hinge + d * (ww - 0.08) + Vector3(0, 0.98, 0) + nl * sd * 0.03, Vector3(0.05, 0.2, 0.012), yaw, C_WHITE, GOLD.darkened(0.2) if not steel else STEEL)
	# петли
	for hy: float in [0.3, h - 0.3]:
		_cyl(hinge + Vector3(0, hy - 0.07, 0) + d * 0.01, 0.022, 0.022, 0.14, C_WHITE, GOLD if not steel else DARK, 6)
	# упор на полу
	_cyl(hinge + d * (ww + 0.06), 0.03, 0.025, 0.05, C_WHITE, DARK, 6)
	_solid(c, Vector3(ww, h, 0.06), yaw)

func _doors() -> void:
	# первый этаж
	_door_leaf(Vector3(-7.7, 0, 1.2), Vector3.RIGHT, Vector3.FORWARD, 1.1, 2.2, 82.0)            # проходная → спортзал
	_door_leaf(Vector3(-5.0, 0, -1.0), Vector3.BACK, Vector3.LEFT, 1.3, 2.3, 78.0)               # зал → спортзал
	_door_leaf(Vector3(4.0, 0, -4.9), Vector3.BACK, Vector3.RIGHT, 1.1, 2.2, 75.0, true)         # зал → касса (стальная)
	# второй этаж
	_door_leaf(Vector3(-5.0, F2, -5.45), Vector3.BACK, Vector3.LEFT, 1.1, 2.2, 80.0)             # галерея → комната отдыха
	_door_leaf(Vector3(4.0, F2, -6.05), Vector3.BACK, Vector3.RIGHT, 1.2, 2.3, 78.0)             # галерея → кабинет
	_door_leaf(Vector3(9.55, F2, 1.0), Vector3.LEFT, Vector3.BACK, 1.1, 2.2, 80.0)               # кабинет → переговорная
	_jukebox(Vector3(5.55, 0, 7.45), PI)
	_cash_extras()

## Музыкальный автомат: полукруглый верх, светящееся окно, решётка динамика, хром.
func _jukebox(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var f := b.z   # «лицо»
	_box(p + Vector3(0, 0.6, 0), Vector3(0.9, 1.2, 0.55), yaw, C_WOOD, Color(0.62, 0.24, 0.2), 0.5)
	_cyl_ax(p + Vector3(0, 1.2, 0), b.z, 0.45, 0.55, C_WOOD, Color(0.62, 0.24, 0.2), 14)
	_cyl_ax(p + Vector3(0, 1.2, 0) + f * 0.005, b.z, 0.36, 0.56, C_WHITE, GLOW, 14)
	_cyl_ax(p + Vector3(0, 1.2, 0) + f * 0.01, b.z, 0.3, 0.57, C_WHITE, Color(1.0, 0.75, 0.35, 0.0), 14)
	_pic(p + Vector3(0, 0.95, 0) + f * 0.285, f, 0.6, 0.3, C_TV, Color(1.0, 0.9, 0.7, 0.0))
	_pic(p + Vector3(0, 0.45, 0) + f * 0.285, f, 0.6, 0.5, C_VENT, Color(0.86, 0.8, 0.7))
	for s: float in [-1.0, 1.0]:
		_box(p + Vector3(0, 0.65, 0) + b.x * s * 0.42 + f * 0.24, Vector3(0.06, 1.1, 0.06), yaw, C_WHITE, Color(1.0, 0.55, 0.85, 0.0))
	_box(p + Vector3(0, 0.03, 0), Vector3(0.96, 0.06, 0.6), yaw, C_METAL, STEEL)
	_lamp(p + Vector3(0, 1.3, 0) + f * 0.6, 1.6)
	_solid(p + Vector3(0, 0.8, 0), Vector3(0.9, 1.6, 0.55), yaw)

## Касса: спортивные сумки с деньгами, мешки, лампа на сейфе, телефон на стене.
func _cash_extras() -> void:
	for k in 2:
		var bp := Vector3(9.2 - k * 0.9, 0, -6.9 + k * 0.25)
		var yaw := 0.3 - k * 0.5
		_box(bp + Vector3(0, 0.2, 0), Vector3(0.75, 0.38, 0.38), yaw, C_FABRIC, [Color(0.25, 0.3, 0.45), Color(0.2, 0.2, 0.22)][k], 0.5)
		_cyl_ax(bp + Vector3(0, 0.36, 0), Basis(Vector3.UP, yaw).x, 0.19, 0.74, C_FABRIC, [Color(0.25, 0.3, 0.45), Color(0.2, 0.2, 0.22)][k], 10)
		_beam(bp + Basis(Vector3.UP, yaw) * Vector3(-0.2, 0.52, 0), bp + Basis(Vector3.UP, yaw) * Vector3(0.2, 0.52, 0), 0.03, C_WHITE, DARK)
		# пачки торчат из расстёгнутой сумки
		for j in 3:
			_money_stack(bp + Basis(Vector3.UP, yaw) * Vector3(-0.18 + j * 0.16, 0.5, 0.02), yaw + 0.3 * j, 1)
	# мешки с долларом
	for k in 3:
		var mp := Vector3(6.0 + k * 0.55, 0, -6.95 - (k % 2) * 0.2)
		_blob(mp + Vector3(0, 0.3, 0), Vector3(0.26, 0.3, 0.24), C_FABRIC, Color(0.86, 0.78, 0.6), 0.6)
		_cyl(mp + Vector3(0, 0.56, 0), 0.06, 0.1, 0.14, C_FABRIC, Color(0.8, 0.72, 0.55), 8)
		_cyl(mp + Vector3(0, 0.6, 0), 0.07, 0.07, 0.03, C_WHITE, Color(0.7, 0.3, 0.2), 8)
		_pic(mp + Vector3(0, 0.3, 0.245), Vector3.BACK, 0.2, 0.2, C_MONEY, Color(0.4, 0.6, 0.3))
	# настольная лампа на большом сейфе и дисковый телефон на стене
	var lp := Vector3(10.35, 1.15, -6.6)
	_cyl(lp, 0.1, 0.1, 0.03, C_WHITE, Color(0.2, 0.4, 0.3), 10)
	_beam(lp, lp + Vector3(-0.1, 0.35, 0), 0.025, C_WHITE, GOLD)
	_cyl(lp + Vector3(-0.15, 0.3, 0), 0.08, 0.16, 0.14, C_WHITE, Color(0.2, 0.45, 0.32), 10)
	var ph := Vector3(4.12, 1.45, -2.4)
	_box(ph, Vector3(0.06, 0.26, 0.2), 0.0, C_WHITE, Color(0.8, 0.22, 0.2))
	_box(ph + Vector3(0.06, 0.08, 0), Vector3(0.07, 0.06, 0.26), 0.0, C_WHITE, Color(0.8, 0.22, 0.2))
	_cyl_ax(ph + Vector3(0.035, -0.04, 0), Vector3.RIGHT, 0.07, 0.01, C_WHITE, TRIM, 10)
