class_name Highway
extends Node3D
## Трасса М-1: из города на запад, по полю вокруг города с севера, эстакада и второй мост через море
## на остров — к главной улице деревни. Четыре полосы, разметка, обочины, отбойники на эстакаде,
## фонари, катафоты, шевроны на поворотах, указатели и пост ДПС.
## Путь — ломаная CTRL с закруглениями (дуги радиусов RADII), высоты — по длине пути.
## Тот же атлас и стиль, что у моста и деревни (assets/textures/village_atlas.png).
## Путь статический: по нему деревня (village.gd) и леса (scenery.gd) освобождают место, а берег — проход.

const SHADER := preload("res://assets/shaders/village.gdshader")
const ATLAS := preload("res://assets/textures/village_atlas.png")

# опорная ломаная (x, z) и радиусы закруглений в вершинах
# город вырос на запад и север (tools/city2/make_map.py): трасса начинается у западного края карты и обходит его дальше
const CTRL := [Vector2(-288, 162), Vector2(-380, 162), Vector2(-392, -300), Vector2(330, -320), Vector2(648, 196), Vector2(646, 253.4)]
const RADII := [0.0, 45.0, 60.0, 120.0, 50.0, 0.0]
const STEP := 3.0
const ROAD := 7.6         # полуширина проезжей части: по две полосы в каждую сторону
const START_HALF := 4.0   # у городской улицы
const END_HALF := 4.6     # у главной улицы острова (как мост)
const SHOULDER := 1.8     # гравийная обочина
const JERSEY := 0.5       # ширина отбойника на эстакаде
const H := 7.5            # высота эстакады (как у старого моста)
const YI := 1.0           # уровень острова
const SHORE := 336.0      # берег материка (CityGround: первая клетка моря)
const CHUNK := 64.0

# ячейки атласа
const C_WHITE := 0; const C_GRAVEL := 18; const C_ASPH := 35; const C_CONC := 43; const C_METAL := 45; const C_FASCIA := 46
const C_SIGN_ISLAND := 55; const C_SIGN_CITY := 56; const C_CHEVRON := 57; const C_ROUTE := 58; const C_DPS := 59

const WHITE := Color(1, 1, 1)
const CONC := Color(1, 1, 1)
const CONC_D := Color(0.84, 0.85, 0.88)
const POST := Color(0.36, 0.38, 0.44)
const YELLOW := Color(0.98, 0.8, 0.18)
const LAMP := Color(1.0, 0.92, 0.6, 0.0)   # альфа 0 — светится
const INK := Color(0.2, 0.16, 0.28)

static var _P := PackedVector2Array()     # точки пути через STEP м
static var _T := PackedVector2Array()     # касательные
static var _S := PackedFloat32Array()     # длина пути до точки
static var _Y := PackedFloat32Array()     # высота полотна
static var _G := PackedFloat32Array()     # высота земли под ним
static var _W := PackedFloat32Array()     # полуширина проезжей части
static var _K := PackedFloat32Array()     # поворот (знак: > 0 — внутрь к +R)
static var _grid := {}                    # клетки 32 м -> индексы точек (быстрый поиск расстояния)

var _chunks := {}
var _st: SurfaceTool
var _col := PackedVector3Array()
var _body: StaticBody3D

# ======================================================================= путь (статический)
static func island_inside(x: float, z: float, margin := 0.0) -> bool:
	var icx := Bridge.X3 - 3.0 + Village.island_r(PI)
	var d := Vector2(x - icx, z - CityGround.BRIDGE_Z)
	return d.length() < Village.island_r(d.angle()) - margin

static func _ss(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func _build_path() -> void:
	if not _P.is_empty():
		return
	# ломаная с дугами в углах
	var pts: Array[Vector2] = [CTRL[0]]
	for i in range(1, CTRL.size() - 1):
		var a: Vector2 = CTRL[i - 1]
		var b: Vector2 = CTRL[i]
		var c: Vector2 = CTRL[i + 1]
		var d0 := (b - a).normalized()
		var d1 := (c - b).normalized()
		var ang := d0.angle_to(d1)
		var r: float = RADII[i]
		var t := r * tan(absf(ang) * 0.5)
		var p0 := b - d0 * t
		var ctr := p0 + Vector2(-d0.y, d0.x) * signf(ang) * r
		var a0 := (p0 - ctr).angle()
		var n := maxi(2, ceili(absf(ang) * r / 1.5))
		for k in n + 1:
			var aa := a0 + ang * float(k) / n
			pts.append(ctr + Vector2(cos(aa), sin(aa)) * r)
	pts.append(CTRL[CTRL.size() - 1])
	# равномерно через STEP
	var acc := 0.0
	var next := 0.0
	_P.append(pts[0]); _S.append(0.0)
	next = STEP
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var l := a.distance_to(b)
		while next <= acc + l and l > 0.0001:
			_P.append(a.lerp(b, (next - acc) / l))
			_S.append(next)
			next += STEP
		acc += l
	if _S[_S.size() - 1] < acc - 0.3:
		_P.append(pts[pts.size() - 1])
		_S.append(acc)
	var n := _P.size()
	for i in n:
		var a := _P[maxi(i - 1, 0)]
		var b := _P[mini(i + 1, n - 1)]
		_T.append((b - a).normalized())
	for i in n:
		var t0 := _T[maxi(i - 1, 0)]
		var t1 := _T[mini(i + 1, n - 1)]
		_K.append(t0.x * t1.y - t0.y * t1.x)
	# высоты: подъём на эстакаду перед берегом, спуск на остров
	var ic := -1
	var ii := -1
	for i in n:
		if ic < 0 and _P[i].x >= SHORE:
			ic = i
		if ic >= 0 and ii < 0 and island_inside(_P[i].x, _P[i].y, 6.0):
			ii = i
	var s_c: float = _S[ic]
	var s_i: float = _S[ii]
	var L: float = _S[n - 1]
	for i in n:
		var s: float = _S[i]
		var g := YI if island_inside(_P[i].x, _P[i].y) else 0.0
		var y := g + 0.05
		if s >= s_c - 110.0 and s < s_c:
			y = maxf(y, 0.05 + (H - 0.05) * _ss((s - (s_c - 110.0)) / 105.0))
		elif s >= s_c and s < s_i - 115.0:
			y = H
		elif s >= s_i - 115.0 and s < s_i:
			y = YI + 0.05 + (H - YI - 0.05) * (1.0 - _ss((s - (s_i - 115.0)) / 112.0))
		_G.append(g)
		_Y.append(y)
		var w := lerpf(START_HALF, ROAD, _ss(s / 45.0))
		w = lerpf(w, END_HALF, _ss((s - (L - 40.0)) / 38.0))
		_W.append(w)
	for i in n:
		if i % 2 == 0:
			var key := Vector2i(floori(_P[i].x / 32.0), floori(_P[i].y / 32.0))
			if not _grid.has(key):
				_grid[key] = []
			_grid[key].append(i)

## Расстояние от точки (x, z) до оси трассы (до ~40 м точно, дальше — «далеко»).
static func dist_to(p: Vector2) -> float:
	_build_path()
	var best := 1e9
	var k := Vector2i(floori(p.x / 32.0), floori(p.y / 32.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var key := Vector2i(k.x + dx, k.y + dz)
			if _grid.has(key):
				for i: int in _grid[key]:
					best = minf(best, p.distance_to(_P[i]))
	return best

## Где трасса пересекает берег материка: [z, высота полотна].
static func shore_crossing() -> Vector2:
	_build_path()
	for i in _P.size():
		if _P[i].x >= SHORE:
			return Vector2(_P[i].y, _Y[i])
	return Vector2(0, 0)

static func points() -> PackedVector2Array:
	_build_path()
	return _P

# ======================================================================= сборка
func build() -> void:
	_build_path()
	_body = StaticBody3D.new()
	_body.name = "HighwayBody"
	add_child(_body)
	var n := _P.size()
	for i in n - 1:
		_segment(i)
	_piers()
	_lamps()
	_posts()
	_chevrons()
	_signs()
	_dps(_station(32.0), -1.0)
	_commit()

func _commit() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("atlas", ATLAS)
	var tris := 0
	for key in _chunks:
		var st: SurfaceTool = _chunks[key]
		st.generate_normals()
		var mesh := st.commit()
		mesh.surface_set_material(0, mat)
		tris += mesh.surface_get_array_len(0) / 3
		var mi := MeshInstance3D.new()
		mi.name = "Chunk_%d_%d" % [key.x, key.y]
		mi.mesh = mesh
		add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(_col)
	shape.backface_collision = true
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_body.add_child(cs)
	print("Трасса М-1: %.0f м, кусков %d, треугольников %d, коллизия %d тр." % [_S[_S.size() - 1], _chunks.size(), tris, _col.size() / 3])

func _station(s: float) -> int:
	return clampi(roundi(s / STEP), 0, _P.size() - 1)

# ---------------------------------------------------------------- примитивы
func _at(p: Vector3) -> void:
	var k := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	if not _chunks.has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		_chunks[k] = st
	_st = _chunks[k]

func _vtx(p: Vector3, uv: Vector2, cell: int, col: Color) -> void:
	var lc := col.srgb_to_linear()
	lc.a = col.a
	_st.set_color(lc)
	_st.set_uv(uv)
	_st.set_uv2(Vector2(cell % 8, cell / 8))
	_st.add_vertex(p)

## Треугольник: (b - a) x (c - a) смотрит наружу (лицевая сторона); UV заданы.
func _tri_uv(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, cell: int, col: Color) -> void:
	_vtx(a, ua, cell, col); _vtx(c, uc, cell, col); _vtx(b, ub, cell, col)

func _quad_uv(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, cell: int, col: Color) -> void:
	_tri_uv(a, b, c, ua, ub, uc, cell, col)
	_tri_uv(a, c, d, ua, uc, ud, cell, col)

## Четырёхугольник с UV по проекции на главную плоскость (метры / tile).
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, cell: int, col: Color, tile := 3.0) -> void:
	var n := (b - a).cross(c - a).abs()
	var pr := func(p: Vector3) -> Vector2:
		if n.y >= n.x and n.y >= n.z: return Vector2(p.x, p.z) / tile
		if n.z >= n.x: return Vector2(p.x, -p.y) / tile
		return Vector2(p.z, -p.y) / tile
	_quad_uv(a, b, c, d, pr.call(a), pr.call(b), pr.call(c), pr.call(d), cell, col)

func _box(c: Vector3, s: Vector3, b: Basis, cell: int, col: Color, tile := 3.0) -> void:
	var h := s * 0.5
	var p: Array[Vector3] = []
	for i in 8:
		p.append(c + b * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
	_quad(p[1], p[3], p[7], p[5], cell, col, tile)   # +x
	_quad(p[0], p[4], p[6], p[2], cell, col, tile)   # -x
	_quad(p[2], p[6], p[7], p[3], cell, col, tile)   # +y
	_quad(p[0], p[1], p[5], p[4], cell, col.darkened(0.15), tile)   # -y
	_quad(p[4], p[5], p[7], p[6], cell, col, tile)   # +z
	_quad(p[0], p[2], p[3], p[1], cell, col, tile)   # -z

## Картинка (знак) на плоскости: right — вправо по картинке, нормаль = right x up... лицом к зрителю.
func _decal(c: Vector3, right: Vector3, up: Vector3, w: float, h: float, cell: int, flip := false) -> void:
	var r := right * w * 0.5
	var u := up * h * 0.5
	var u0 := 1.0 if flip else 0.0
	var u1 := 1.0 - u0
	_quad_uv(c - r - u, c + r - u, c + r + u, c - r + u, Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0), Vector2(u0, 0), cell, WHITE)

func _col_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_col.append_array([a, b, c, a, c, d])

# ---------------------------------------------------------------- полотно
## Точка сечения: o — от оси вправо (+R), dy — над полотном.
func _pt(i: int, o: float, dy: float) -> Vector3:
	var t := _T[i]
	return Vector3(_P[i].x - t.y * o, _Y[i] + dy, _P[i].y + t.x * o)

func _rvec(i: int) -> Vector3:
	return Vector3(-_T[i].y, 0, _T[i].x)

func _elev(i: int) -> float:
	return _Y[i] - _G[i]

func _over_water(i: int) -> bool:
	return _P[i].x > SHORE and not island_inside(_P[i].x, _P[i].y)

func _segment(i: int) -> void:
	var j := i + 1
	var a := _pt(i, 0, 0)
	_at(a)
	var wa := _W[i]
	var wb := _W[j]
	var sa := _S[i]
	var sb := _S[j]
	# асфальт: UV вдоль дороги
	_quad_uv(_pt(i, -wa, 0), _pt(i, wa, 0), _pt(j, wb, 0), _pt(j, -wb, 0),
		Vector2(-wa, sa) / 4.0, Vector2(wa, sa) / 4.0, Vector2(wb, sb) / 4.0, Vector2(-wb, sb) / 4.0, C_ASPH, WHITE)
	_markings(i)
	var high := maxf(_elev(i), _elev(j)) > 0.45
	var in_city := _P[i].x > -2.0 and _P[i].x < SHORE - 30.0 and _P[i].y > -2.0
	for sd: float in [-1.0, 1.0]:
		if not high:
			if not in_city:
				# гравийная обочина, скатом к земле
				var o0a := sd * wa; var o0b := sd * wb
				var o1a := sd * (wa + SHOULDER); var o1b := sd * (wb + SHOULDER)
				var g0 := _G[i] + 0.02 - _Y[i]
				var g1 := _G[j] + 0.02 - _Y[j]
				var q := [_pt(i, o0a, -0.005), _pt(j, o0b, -0.005), _pt(j, o1b, g1), _pt(i, o1a, g0)]
				if sd < 0: _quad(q[0], q[1], q[2], q[3], C_GRAVEL, WHITE, 2.0)
				else: _quad(q[0], q[3], q[2], q[1], C_GRAVEL, WHITE, 2.0)
			continue
		_jersey(i, sd)
	# коллизия: полотно приподнято над землёй — своя поверхность, у земли — земля сама
	var ea := _elev(i)
	var eb := _elev(j)
	if maxf(ea, eb) > 0.07:
		var ka := clampf((ea - 0.05) / 0.5, 0.0, 1.0)
		var kb := clampf((eb - 0.05) / 0.5, 0.0, 1.0)
		var da := -0.05 * (1.0 - ka)
		var db := -0.05 * (1.0 - kb)
		var ow_a := wa + (JERSEY if high else SHOULDER)
		var ow_b := wb + (JERSEY if high else SHOULDER)
		_col_quad(_pt(i, -ow_a, da), _pt(j, -ow_b, db), _pt(j, ow_b, db), _pt(i, ow_a, da))
		if high:
			for sd: float in [-1.0, 1.0]:
				# стенка вдоль отбойника (повыше — не перепрыгнуть) и наружная стенка насыпи
				_col_quad(_pt(i, sd * (wa + 0.1), 0), _pt(j, sd * (wb + 0.1), 0), _pt(j, sd * (wb + 0.1), 1.7), _pt(i, sd * (wa + 0.1), 1.7))
				if not _over_water(i):
					var oa := sd * (wa + JERSEY)
					var ob := sd * (wb + JERSEY)
					_col_quad(_pt(i, oa, -_elev(i) - 0.3), _pt(j, ob, -_elev(j) - 0.3), _pt(j, ob, 0), _pt(i, oa, 0))

## Разметка: двойная сплошная по оси, прерывистые между полосами, сплошные по краям.
func _markings(i: int) -> void:
	var j := i + 1
	var e := 0.012
	var wa := _W[i]
	var wb := _W[j]
	var lines := []   # [o_a, o_b, полуширина линии, цвет]
	for sd: float in [-1.0, 1.0]:
		lines.append([sd * 0.2, sd * 0.2, 0.07, WHITE])
		if wa > 5.5 and wb > 5.5:
			lines.append([sd * (wa - 0.35), sd * (wb - 0.35), 0.08, WHITE])
			if int(_S[i] / STEP) % 4 == 0:
				lines.append([sd * wa * 0.52, sd * wb * 0.52, 0.07, WHITE])
	for l: Array in lines:
		var oa: float = l[0]
		var ob: float = l[1]
		var hw: float = l[2]
		_quad(_pt(i, oa - hw, e), _pt(i, oa + hw, e), _pt(j, ob + hw, e), _pt(j, ob - hw, e), C_WHITE, l[3], 1.0)

## Отбойник «нью-джерси» + торец плиты с синей полосой (+ подпорная стенка над сушей).
func _jersey(i: int, sd: float) -> void:
	var j := i + 1
	var wa := _W[i]
	var wb := _W[j]
	# профиль: (o от края проезжей части, dy)
	var prof := [Vector2(0.0, 0.0), Vector2(0.05, 0.1), Vector2(0.2, 0.32), Vector2(0.27, 0.84), Vector2(JERSEY, 0.84), Vector2(JERSEY, -0.35)]
	var cols := [CONC, CONC, CONC, CONC, CONC]
	for k in prof.size() - 1:
		var p: Vector2 = prof[k]
		var q: Vector2 = prof[k + 1]
		var a := _pt(i, sd * (wa + p.x), p.y)
		var b := _pt(j, sd * (wb + p.x), p.y)
		var c := _pt(j, sd * (wb + q.x), q.y)
		var d := _pt(i, sd * (wa + q.x), q.y)
		if sd > 0: _quad(a, d, c, b, C_CONC, cols[k], 3.0)
		else: _quad(a, b, c, d, C_CONC, cols[k], 3.0)
	# жёлто-чёрная полоса поверху у начала/конца не нужна — делаем катафоты: по одному на 6 м
	var ow_a := sd * (wa + JERSEY)
	var ow_b := sd * (wb + JERSEY)
	var water := _over_water(i) or _over_water(j)
	# синяя полоса и низ плиты
	var f := [[-0.35, -0.95, C_FASCIA, WHITE], [-0.95, -1.25, C_CONC, CONC_D]]
	for b: Array in f:
		var a1 := _pt(i, ow_a, b[0]); var b1 := _pt(j, ow_b, b[0]); var c1 := _pt(j, ow_b, b[1]); var d1 := _pt(i, ow_a, b[1])
		if sd < 0: _quad(a1, b1, c1, d1, b[2], b[3], 3.0)
		else: _quad(a1, d1, c1, b1, b[2], b[3], 3.0)
	if sd > 0:
		# низ плиты (видно с воды и с пляжа)
		_quad(_pt(i, -wa - JERSEY, -1.25), _pt(j, -wb - JERSEY, -1.25), _pt(j, wb + JERSEY, -1.25), _pt(i, wa + JERSEY, -1.25), C_CONC, CONC_D, 3.0)
	if not water:
		# над сушей — подпорная стенка до земли (насыпь)
		var ga := _G[i] - 0.3 - _Y[i]
		var gb := _G[j] - 0.3 - _Y[j]
		var a2 := _pt(i, ow_a, -1.25); var b2 := _pt(j, ow_b, -1.25); var c2 := _pt(j, ow_b, gb); var d2 := _pt(i, ow_a, ga)
		if sd < 0: _quad(a2, b2, c2, d2, C_CONC, CONC_D, 3.0)
		else: _quad(a2, d2, c2, b2, C_CONC, CONC_D, 3.0)
	# металлическое ограждение поверх отбойника: стойки и балка
	var rail_a := _pt(i, sd * (wa + 0.38), 0.84)
	var rail_b := _pt(j, sd * (wb + 0.38), 0.84)
	var up := Vector3(0, 0.3, 0)
	var off := _rvec(i) * sd * -0.02
	_quad(rail_a + up * 0.5 + off, rail_a + up + off, rail_b + up + off, rail_b + up * 0.5 + off, C_METAL, WHITE, 1.0)
	_quad(rail_a + up * 0.5 + off, rail_b + up * 0.5 + off, rail_b + up + off, rail_a + up + off, C_METAL, WHITE, 1.0)
	if i % 2 == 0:
		_box(rail_a + Vector3(0, 0.15, 0), Vector3(0.08, 0.3, 0.08), Basis.IDENTITY, C_METAL, Color(0.6, 0.62, 0.68), 1.0)
		# красный катафот на отбойнике
		var rp := _pt(i, sd * (wa + 0.12), 0.45)
		var rr := Basis(Vector3.UP, atan2(_T[i].x, _T[i].y))
		_box(rp, Vector3(0.14, 0.1, 0.4), rr, C_WHITE, Color(0.9, 0.2, 0.2) if sd > 0 else Color(0.98, 0.98, 0.98), 1.0)

# ---------------------------------------------------------------- опоры, фонари, столбики
func _piers() -> void:
	var s := 0.0
	var L := _S[_S.size() - 1]
	while s < L:
		var i := _station(s)
		if _over_water(i) and _elev(i) > 3.0:
			var p := _pt(i, 0, 0)
			_at(p)
			var r := _rvec(i)
			var yb := _Y[i] - 1.25
			var b := Basis(r, Vector3.UP, r.cross(Vector3.UP))
			for sd: float in [-1.0, 1.0]:
				var c := p + r * sd * _W[i] * 0.55
				var foot := -3.0
				var hgt := yb - 0.9 - foot
				_box(Vector3(c.x, foot + hgt * 0.5, c.z), Vector3(1.8, hgt, 1.8), b, C_CONC, CONC, 3.0)
				_box(Vector3(c.x, -0.2, c.z), Vector3(2.3, 0.7, 2.3), b, C_CONC, CONC_D, 3.0)
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = Vector3(1.8, hgt, 1.8)
				cs.shape = bs
				cs.position = Vector3(c.x, foot + hgt * 0.5, c.z)
				cs.basis = b
				_body.add_child(cs)
			# ригель поперёк
			_box(Vector3(p.x, yb - 0.45, p.z), Vector3((_W[i] + JERSEY) * 2.0 - 0.6, 0.9, 2.3), b, C_CONC, CONC, 3.0)
			s += 36.0
		else:
			s += STEP
	return

func _lamp(i: int, sd: float, o: float, base_dy: float) -> void:
	var r := _rvec(i)
	var base := _pt(i, sd * o, base_dy)
	_at(base)
	_box(base + Vector3(0, 4.1, 0), Vector3(0.2, 8.2, 0.2), Basis.IDENTITY, C_METAL, POST, 1.0)
	var top := base + Vector3(0, 8.1, 0)
	var end := top + Vector3(0, 0.3, 0) - r * sd * 2.4
	var d := end - top
	var z := d.normalized()
	var x := z.cross(Vector3.UP).normalized()
	_box((top + end) * 0.5, Vector3(0.12, 0.12, d.length()), Basis(x, z.cross(x).normalized(), z), C_METAL, POST, 1.0)
	_box(end - r * sd * 0.35, Vector3(0.5, 0.2, 1.0), Basis(Vector3.UP, atan2(_T[i].x, _T[i].y)), C_METAL, POST, 1.0)
	_box(end - r * sd * 0.35 + Vector3(0, -0.13, 0), Vector3(0.36, 0.06, 0.8), Basis(Vector3.UP, atan2(_T[i].x, _T[i].y)), C_WHITE, LAMP, 1.0)

func _lamps() -> void:
	var L := _S[_S.size() - 1]
	var s := 6.0
	var k := 0
	while s < L - 4.0:
		var i := _station(s)
		var high := _elev(i) > 0.9
		var near_end := s < 90.0 or s > L - 70.0
		if high or near_end:
			var sd := 1.0 if k % 2 == 0 else -1.0
			if high:
				_lamp(i, sd, _W[i] + 0.38, 0.84)
			else:
				_lamp(i, sd, _W[i] + SHOULDER + 0.6, _G[i] - _Y[i])
				var cs := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.2
				cyl.height = 8.0
				cs.shape = cyl
				cs.position = _pt(i, sd * (_W[i] + SHOULDER + 0.6), _G[i] - _Y[i] + 4.0)
				_body.add_child(cs)
			k += 1
		s += 36.0 if high else 30.0

## Сигнальные столбики с катафотами вдоль обочин (на земле).
func _posts() -> void:
	var L := _S[_S.size() - 1]
	var s := 10.0
	while s < L - 10.0:
		var i := _station(s)
		var in_city := _P[i].x > -2.0 and _P[i].x < SHORE - 30.0 and _P[i].y > -2.0
		if _elev(i) < 0.3 and not in_city:
			for sd: float in [-1.0, 1.0]:
				var p := _pt(i, sd * (_W[i] + SHOULDER + 0.35), _G[i] - _Y[i])
				_at(p)
				var b := Basis(Vector3.UP, atan2(_T[i].x, _T[i].y))
				_box(p + Vector3(0, 0.55, 0), Vector3(0.12, 1.1, 0.12), b, C_WHITE, Color(0.98, 0.98, 0.96), 1.0)
				_box(p + Vector3(0, 0.95, 0), Vector3(0.13, 0.2, 0.13), b, C_WHITE, Color(0.12, 0.12, 0.14), 1.0)
				_box(p + Vector3(0, 0.95, 0), Vector3(0.14, 0.08, 0.05), b, C_WHITE, Color(1.0, 0.55, 0.1, 0.0), 1.0)
		s += 24.0

## Шевроны по внешней стороне крутых поворотов — с обеих сторон щита (для едущих туда и обратно).
func _chevrons() -> void:
	var L := _S[_S.size() - 1]
	var s := 12.0
	while s < L - 12.0:
		var i := _station(s)
		var k := _K[i]
		if absf(k) > 0.035 and _elev(i) < 0.3:
			var inner := 1.0 if k > 0 else -1.0
			var sd := -inner                        # щиты — на внешней стороне
			var r := _rvec(i)
			var p := _pt(i, sd * (_W[i] + SHOULDER + 1.2), _G[i] - _Y[i])
			_at(p)
			_box(p + Vector3(0, 0.75, 0), Vector3(0.1, 1.5, 0.1), Basis.IDENTITY, C_METAL, POST, 1.0)
			var c := p + Vector3(0, 1.35, 0)
			var t3 := Vector3(_T[i].x, 0, _T[i].y)
			# щит для едущих по +T (лицом к ним), стрелка — внутрь поворота
			_decal(c - t3 * 0.03, r, Vector3.UP, 0.7, 0.85, C_CHEVRON, inner < 0)    # едущим по +T
			_decal(c + t3 * 0.03, -r, Vector3.UP, 0.7, 0.85, C_CHEVRON, inner > 0)   # едущим по -T
		s += 15.0

# ---------------------------------------------------------------- знаки и пост ДПС
## Щит на двух стойках: sd — сторона (+R / -R), facing — лицом к едущим по +T (1) или по -T (-1).
func _board(s: float, sd: float, facing: float, cell: int, w: float, h: float, y: float) -> void:
	var i := _station(s)
	var r := _rvec(i)
	var t3 := Vector3(_T[i].x, 0, _T[i].y)
	var p := _pt(i, sd * (_W[i] + SHOULDER + 1.6 + w * 0.5), _G[i] - _Y[i])
	_at(p)
	for k: float in [-1.0, 1.0]:
		var pp := p + r * k * w * 0.36
		_box(pp + Vector3(0, y * 0.5, 0), Vector3(0.14, y, 0.14), Basis.IDENTITY, C_METAL, Color(0.7, 0.72, 0.78), 1.0)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.12
		cyl.height = y
		cs.shape = cyl
		cs.position = pp + Vector3(0, y * 0.5, 0)
		_body.add_child(cs)
	var c := p + Vector3(0, y + h * 0.5, 0)
	var b := Basis(Vector3.UP, atan2(t3.x, t3.z))
	_box(c, Vector3(w + 0.12, h + 0.12, 0.08), Basis(r, Vector3.UP, -t3), C_METAL, Color(0.6, 0.62, 0.68), 1.0)
	# лицом к едущим по +T: нормаль -T => right = +R
	_decal(c - t3 * facing * 0.05, r * facing, Vector3.UP, w, h, cell)

func _signs() -> void:
	var L := _S[_S.size() - 1]
	_board(16.0, 1.0, 1.0, C_SIGN_ISLAND, 4.2, 2.1, 2.4)     # выезд из города: «Остров ↑»
	_board(150.0, 1.0, 1.0, C_ROUTE, 1.3, 1.3, 2.0)
	_board(L - 35.0, -1.0, -1.0, C_SIGN_CITY, 4.2, 2.1, 2.4) # с острова: «Chibi City ↑»
	_board(L - 120.0, -1.0, -1.0, C_ROUTE, 1.3, 1.3, 2.0)
	# в середине пути, на подходе к эстакаде — в обе стороны
	var ic := 0
	for i in _P.size():
		if _P[i].x >= SHORE:
			ic = i
			break
	_board(_S[ic] - 190.0, 1.0, 1.0, C_SIGN_ISLAND, 4.2, 2.1, 2.4)
	_board(_S[ic] - 200.0, -1.0, -1.0, C_SIGN_CITY, 4.2, 2.1, 2.4)

## Пост ДПС у выезда из города: будка, площадка, полосатый шлагбаум поднят, вывеска.
func _dps(i: int, sd: float) -> void:
	var r := _rvec(i)
	var t3 := Vector3(_T[i].x, 0, _T[i].y)
	var b := Basis(r, Vector3.UP, -t3)
	var g := _G[i]
	var c := _pt(i, sd * (_W[i] + SHOULDER + 9.0), g - _Y[i])
	_at(c)
	# площадка для машин между трассой и будкой
	var pad := _pt(i, sd * (_W[i] + SHOULDER + 3.2), g - _Y[i] + 0.04)
	_quad_uv(pad - r * 3.2 - t3 * 9.0, pad + r * 3.2 - t3 * 9.0, pad + r * 3.2 + t3 * 9.0, pad - r * 3.2 + t3 * 9.0,
		Vector2(0, 0), Vector2(1.6, 0), Vector2(1.6, 4.5), Vector2(0, 4.5), C_ASPH, WHITE)
	# будка: белая, синяя полоса, окна со всех сторон, плоская крыша с козырьком
	_box(c + Vector3(0, 0.15, 0), Vector3(4.0, 0.3, 4.0), b, C_CONC, CONC_D, 2.0)
	_box(c + Vector3(0, 1.55, 0), Vector3(3.4, 2.5, 3.4), b, C_CONC, Color(0.98, 0.98, 0.98), 2.0)
	_box(c + Vector3(0, 0.75, 0), Vector3(3.44, 0.36, 3.44), b, C_WHITE, Color(0.16, 0.38, 0.8), 1.0)
	_box(c + Vector3(0, 2.95, 0), Vector3(4.2, 0.24, 4.2), b, C_WHITE, Color(0.16, 0.38, 0.8), 1.0)
	for k in 4:
		var n := (b * Vector3.FORWARD).rotated(Vector3.UP, PI * 0.5 * k)
		var rr := Vector3.UP.cross(n)
		_quad_uv(c + Vector3(0, 1.45, 0) + n * 1.72 - rr * 1.15, c + Vector3(0, 1.45, 0) + n * 1.72 + rr * 1.15,
			c + Vector3(0, 2.35, 0) + n * 1.72 + rr * 1.15, c + Vector3(0, 2.35, 0) + n * 1.72 - rr * 1.15,
			Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), C_WHITE, Color(0.45, 0.7, 0.95))
	# вывеска ДПС на крыше — к трассе
	var fn := r * -sd
	var sp := c + Vector3(0, 3.65, 0) + fn * 0.3
	_box(sp - Vector3(0, 0.3, 0), Vector3(0.1, 0.6, 0.1), b, C_METAL, POST, 1.0)
	_box(sp + Vector3(0, 0.35, 0), Vector3(2.4, 1.1, 0.1), Basis(t3, Vector3.UP, r), C_WHITE, WHITE, 1.0)
	_decal(sp + Vector3(0, 0.35, 0) + fn * 0.06, Vector3.UP.cross(fn), Vector3.UP, 2.3, 1.0, C_DPS)
	# мигалка
	_box(c + Vector3(0, 3.2, 0) - t3 * 1.5, Vector3(0.3, 0.22, 0.3), b, C_WHITE, Color(0.3, 0.5, 1.0, 0.0), 1.0)
	_box(c + Vector3(0, 3.2, 0) - t3 * 1.0, Vector3(0.3, 0.22, 0.3), b, C_WHITE, Color(1.0, 0.25, 0.25, 0.0), 1.0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.6, 3.2, 3.6)
	cs.shape = bs
	cs.position = c + Vector3(0, 1.6, 0)
	cs.basis = b
	_body.add_child(cs)
	# машина ДПС стоит на площадке (место для спавна, как в деревне)
	var drive := Node3D.new()
	drive.name = "Drive"
	add_child(drive)
	var m := Marker3D.new()
	m.position = _pt(i, sd * (_W[i] + SHOULDER + 3.2), g - _Y[i] + 0.05) + t3 * 2.0
	m.rotation.y = atan2(-t3.x, -t3.z) + PI
	m.set_meta("car", "cars_Ford_001")
	drive.add_child(m)
