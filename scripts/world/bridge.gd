class_name Bridge
extends Node3D
## Вантовый мост с набережной (продолжение улицы z = CityGround.BRIDGE_Z) через море на остров с маяком.
## Как на трассе: по полосе в каждую сторону (ширина как у городской улицы), посередине — бетонный отбойник
## (нью-джерси) с фонарями, перед ним — жёлтая штриховка; въезд — прямо с перекрёстка у пляжа,
## у тротуаров — металлическое ограждение, по краям — парапет с перилами. Посередине — два пилона с вантами.
## Всё строится кодом: одна сетка (цвет в вершинах), одна коллизия-трисетка + остров.

const X0 := 312.0     # начало въезда: восточный край перекрёстка с прибрежной дорогой
const X1 := 404.0     # въезд поднялся на высоту H
const X2 := 540.0     # начало спуска
const X3 := 632.0     # конец моста = край острова
const H := 7.5        # высота дороги над землёй
const YI := 1.0       # высота острова
const XP := 471.0     # пилоны
const STEP := 2.0
const MED0 := X0 + 16.0   # отбойник начинается за штриховкой
const MED1 := X3 - 14.0

const ROAD := 4.6     # полуширина проезжей части (от оси): по полосе в каждую сторону, как улица
const WALK := 6.0     # край тротуара (= городские тротуары 4..6 м от оси улицы)
const EDGE := 6.4     # наружный край парапета

const C_ASPH := Color(0.64, 0.66, 0.74)
const C_CONC := Color(0.86, 0.85, 0.82)
const C_CONC_D := Color(0.68, 0.68, 0.70)
const C_WALK := Color(0.80, 0.74, 0.66)
const C_FASCIA := Color(0.16, 0.52, 0.78)
const C_WHITE := Color(0.96, 0.96, 0.94)
const C_YELLOW := Color(0.98, 0.80, 0.18)
const C_METAL := Color(0.76, 0.80, 0.86)
const C_POST := Color(0.36, 0.38, 0.44)
const C_RED := Color(0.88, 0.22, 0.20)
const C_GRASS := Color(0.42, 0.72, 0.30)
const C_SAND := Color(0.96, 0.86, 0.62)
const C_WET := Color(0.80, 0.70, 0.52)
const C_LAMP := Color(1.0, 0.92, 0.6, 0.0)   # альфа 0 — светится

const SHADER := preload("res://assets/shaders/village.gdshader")   # тот же атлас и стиль, что в деревне
const ATLAS := preload("res://assets/textures/village_atlas.png")
# ячейки атласа деревни (tools/make_village_atlas.py)
const T_PLAIN := 0
const T_ASPH := 35
const T_CONC := 43
const T_PAVE := 44
const T_METAL := 45
const T_FASCIA := 46

var bz := 258.0
var _st: SurfaceTool
var _col: SurfaceTool
var _plain := false   # разметка: без текстуры

static func y_at(x: float) -> float:
	if x <= X0: return 0.03
	if x < X1: return maxf(0.03, H * _ss((x - X0) / (X1 - X0)))
	if x <= X2: return H
	if x < X3: return YI + (H - YI) * (1.0 - _ss((x - X2) / (X3 - X2)))
	return YI

static func _ss(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func setup(z: float) -> void:
	bz = z
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_smooth_group(-1)
	_col = SurfaceTool.new()
	_col.begin(Mesh.PRIMITIVE_TRIANGLES)
	_deck()
	_markings()
	_rails()
	_lamps()
	_piers()
	_pylons()
	_st.generate_normals()
	var mesh := _st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("atlas", ATLAS)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "BridgeMesh"
	mi.mesh = mesh
	add_child(mi)
	_physics()

# ---------------------------------------------------------------- геометрия
func _v(x: float, z: float, dy: float) -> Vector3:
	return Vector3(x, y_at(x) + dy, bz + z)

func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color, solid := false) -> void:
	# порядок против часовой стрелки, если смотреть снаружи
	# ячейка атласа и оттенок — по цвету детали; UV — проекция по главной оси нормали (метры / тайл)
	var cell := T_PLAIN
	var tint := col
	var tile := 1.0
	if not _plain:
		if col == C_ASPH: cell = T_ASPH; tint = Color.WHITE; tile = 4.0
		elif col == C_CONC or col == C_WHITE: cell = T_CONC; tint = Color(1, 1, 1) if col == C_CONC else Color(1.04, 1.04, 1.04); tile = 3.0
		elif col == C_CONC_D: cell = T_CONC; tint = Color(0.84, 0.85, 0.88); tile = 3.0
		elif col == C_WALK: cell = T_PAVE; tint = Color.WHITE; tile = 2.0
		elif col == C_FASCIA: cell = T_FASCIA; tile = 3.0
		elif col == C_METAL or col == C_POST: cell = T_METAL; tile = 1.0
	var n := (b - a).cross(c - a)
	var an := n.abs()
	var lc := tint.srgb_to_linear()
	lc.a = col.a
	for p: Vector3 in [a, b, c]:
		var uv: Vector2
		if an.y >= an.x and an.y >= an.z: uv = Vector2(p.x, p.z)
		elif an.z >= an.x: uv = Vector2(p.x, -p.y)
		else: uv = Vector2(p.z, -p.y)
		_st.set_color(lc)
		_st.set_uv(uv / tile)
		_st.set_uv2(Vector2(cell % 8, cell / 8))
		_st.add_vertex(p)
	if solid:
		for p: Vector3 in [a, b, c]:
			_col.add_vertex(p)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, solid := false) -> void:
	_tri(a, b, c, col, solid)
	_tri(a, c, d, col, solid)

func _stations(xa: float, xb: float) -> Array:
	var xs := [xa]
	var x := ceilf(xa / STEP) * STEP
	if x <= xa + 0.01: x += STEP
	while x < xb - 0.01:
		xs.append(x)
		x += STEP
	xs.append(xb)
	return xs

## Протянуть сечение (точки z, dy — по порядку, нормаль слева от направления обхода) вдоль моста.
func _extrude(prof: Array, col: Color, xa := X0, xb := X3, solid := false) -> void:
	var xs := _stations(xa, xb)
	for i in xs.size() - 1:
		for k in prof.size() - 1:
			var p: Vector2 = prof[k]
			var q: Vector2 = prof[k + 1]
			_quad(_v(xs[i], p.x, p.y), _v(xs[i], q.x, q.y), _v(xs[i + 1], q.x, q.y), _v(xs[i + 1], p.x, p.y), col, solid)

## Торцы сечения (замкнутый выпуклый профиль) в точке x
func _cap(prof: Array, x: float, col: Color, flip: bool) -> void:
	for k in range(1, prof.size() - 1):
		var a := _v(x, prof[0].x, prof[0].y)
		var b := _v(x, prof[k].x, prof[k].y)
		var c := _v(x, prof[k + 1].x, prof[k + 1].y)
		if flip: _tri(a, c, b, col)
		else: _tri(a, b, c, col)

func _box(c: Vector3, s: Vector3, col: Color, basis := Basis.IDENTITY, solid := false) -> void:
	var h := s * 0.5
	var p := []
	for i in 8:
		p.append(c + basis * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
	# грани: -x, +x, -y, +y, -z, +z
	_quad(p[0], p[4], p[6], p[2], col, solid)
	_quad(p[1], p[3], p[7], p[5], col, solid)
	_quad(p[0], p[1], p[5], p[4], col, solid)
	_quad(p[2], p[6], p[7], p[3], col, solid)
	_quad(p[0], p[2], p[3], p[1], col, solid)
	_quad(p[4], p[5], p[7], p[6], col, solid)

## Наклонная балка из a в b (ванты, подкосы)
func _beam(a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := b - a
	var z := d.normalized()
	var x := z.cross(Vector3.UP)
	if x.length() < 0.01: x = Vector3.RIGHT
	x = x.normalized()
	var y := x.cross(z).normalized()
	_box((a + b) * 0.5, Vector3(w, w, d.length()), col, Basis(x, y, z))

# ---------------------------------------------------------------- мост
func _deck() -> void:
	# проезжая часть (асфальт) — сверху, по ней ездят
	_extrude([Vector2(ROAD, 0.0), Vector2(-ROAD, 0.0)], C_ASPH, X0, X3, true)
	for s: float in [-1.0, 1.0]:
		# тротуар вровень с дорогой (от проезжей части отделяет ограждение, как на трассе)
		var curb := [Vector2(s * ROAD, 0.015), Vector2(s * WALK, 0.015)]
		if s < 0: curb.reverse()
		_extrude(curb, C_WALK, X0, X3, true)
		# парапет: бетонный бортик
		var par := [Vector2(s * WALK, 0.015), Vector2(s * WALK, 0.75), Vector2(s * EDGE, 0.75), Vector2(s * EDGE, -0.35)]
		if s < 0: par.reverse()
		_extrude(par, C_CONC, X0, X3, true)
		# торец плиты: синяя полоса как у мостов из мультиков, снизу — бетон
		var fas := [Vector2(s * EDGE, -0.35), Vector2(s * EDGE, -0.95)]
		if s < 0: fas.reverse()
		_extrude(fas, C_FASCIA, X0, X3)
		var low := [Vector2(s * EDGE, -0.95), Vector2(s * EDGE, -1.25), Vector2(s * (EDGE - 0.4), -1.25)]
		if s < 0: low.reverse()
		_extrude(low, C_CONC_D, X0, X3)
	# низ плиты
	_extrude([Vector2(-EDGE + 0.4, -1.25), Vector2(EDGE - 0.4, -1.25)], C_CONC_D, X0, X3)
	# отбойник посередине (профиль «нью-джерси») с жёлтой полосой поверху
	var jer := [Vector2(-0.45, 0.0), Vector2(-0.40, 0.09), Vector2(-0.20, 0.30), Vector2(-0.13, 0.70)]
	_extrude(jer, C_CONC, MED0, MED1, true)
	var jer2 := [Vector2(0.13, 0.70), Vector2(0.20, 0.30), Vector2(0.40, 0.09), Vector2(0.45, 0.0)]
	_extrude(jer2, C_CONC, MED0, MED1, true)
	_extrude([Vector2(-0.13, 0.70), Vector2(-0.12, 0.84), Vector2(0.12, 0.84), Vector2(0.13, 0.70)], C_YELLOW, MED0, MED1, true)
	var full := [Vector2(-0.45, 0.0), Vector2(-0.40, 0.09), Vector2(-0.20, 0.30), Vector2(-0.13, 0.70), Vector2(-0.12, 0.84),
		Vector2(0.12, 0.84), Vector2(0.13, 0.70), Vector2(0.20, 0.30), Vector2(0.40, 0.09), Vector2(0.45, 0.0)]
	_cap(full, MED0, C_YELLOW, true)
	_cap(full, MED1, C_YELLOW, false)
	# катафоты на отбойнике: красно-белые полоски каждые 4 м
	var x := MED0 + 2.0
	while x < MED1 - 1.0:
		for s: float in [-1.0, 1.0]:
			var a := _v(x, s * 0.31, 0.12)
			var b := _v(x + 0.5, s * 0.31, 0.12)
			var c := _v(x + 0.5, s * 0.21, 0.32)
			var d := _v(x, s * 0.21, 0.32)
			var n := Vector3(0, 0, s * 0.02)
			if s > 0: _quad(a + n, b + n, c + n, d + n, C_RED)
			else: _quad(a + n, d + n, c + n, b + n, C_RED)
		x += 4.0

func _markings() -> void:
	_plain = true
	var e := 0.012
	for s: float in [-1.0, 1.0]:
		# сплошные: у отбойника и у бордюра
		for zc: float in [0.8, ROAD - 0.35]:
			var p := [Vector2(s * (zc + 0.08), e), Vector2(s * (zc - 0.08), e)]
			if s < 0: p.reverse()
			_extrude(p, C_WHITE, X0 + 1.0, X3 - 1.0)
	# штриховка перед началом и после конца отбойника (машины объезжают его, как на трассе)
	for end: int in [0, 1]:
		var xa := X0 + 1.0 if end == 0 else MED1
		var xb := MED0 if end == 0 else X3 - 1.0
		var x := xa
		while x < xb - 0.3:
			var k := (x - xa) / (xb - xa)
			var hw := 0.45 * (k if end == 0 else 1.0 - k)
			if hw > 0.08:
				_extrude([Vector2(hw, e), Vector2(-hw, e)], C_YELLOW, x, minf(x + 0.6, xb))
			x += 1.6
		# жёлтые границы островка
		for s: float in [-1.0, 1.0]:
			var xs := _stations(xa, xb)
			for i in xs.size() - 1:
				var k0: float = (xs[i] - xa) / (xb - xa)
				var k1: float = (xs[i + 1] - xa) / (xb - xa)
				var z0: float = s * (0.5 * (k0 if end == 0 else 1.0 - k0))
				var z1: float = s * (0.5 * (k1 if end == 0 else 1.0 - k1))
				var a := _v(xs[i], z0 - 0.06, e + 0.002)
				var b2 := _v(xs[i], z0 + 0.06, e + 0.002)
				var c := _v(xs[i + 1], z1 + 0.06, e + 0.002)
				var d := _v(xs[i + 1], z1 - 0.06, e + 0.002)
				_quad(a, b2, c, d, C_YELLOW)

func _rails() -> void:
	_plain = false
	for s: float in [-1.0, 1.0]:
		# металлическое ограждение у тротуара: столбики + волнистая балка
		var g := ROAD - 0.15
		var x := X0 + 2.0
		while x <= X3 - 2.0:
			_box(_v(x, s * (g + 0.08), 0.38), Vector3(0.12, 0.76, 0.12), C_POST)
			x += 2.0
		var beam := [Vector2(s * (g - 0.02), 0.48), Vector2(s * (g - 0.06), 0.58), Vector2(s * (g - 0.02), 0.66), Vector2(s * (g - 0.06), 0.76)]
		var back := [Vector2(s * (g + 0.02), 0.76), Vector2(s * (g + 0.02), 0.48)]
		var p1 := beam.duplicate()
		if s > 0: p1.reverse()
		_extrude(p1, C_METAL, X0 + 2.0, X3 - 2.0)
		var p2 := back.duplicate()
		if s < 0: p2.reverse()
		_extrude(p2, C_METAL, X0 + 2.0, X3 - 2.0)
		# твёрдое ограждение для машин (стенка до 0.8 м)
		var gc := [Vector2(s * g, 0.0), Vector2(s * g, 0.8)]
		if s > 0: gc.reverse()
		_extrude(gc, C_METAL, X0 + 2.0, X3 - 2.0, true)
		# перила на парапете: стойки и труба
		var r := WALK + 0.2
		x = X0 + 1.0
		while x <= X3 - 1.0:
			_box(_v(x, s * r, 1.0), Vector3(0.08, 0.5, 0.08), C_WHITE)
			x += 2.5
		var top := [Vector2(s * (r - 0.06), 1.22), Vector2(s * (r - 0.06), 1.30), Vector2(s * (r + 0.06), 1.30), Vector2(s * (r + 0.06), 1.22)]
		if s < 0: top.reverse()
		_extrude(top, C_WHITE, X0 + 1.0, X3 - 1.0)
		# невидимая стенка повыше, чтобы не свалиться
		var wall := [Vector2(s * EDGE, 0.75), Vector2(s * EDGE, 1.6)]
		if s > 0: wall.reverse()
		_extrude_col(wall, X0, X3)

func _extrude_col(prof: Array, xa: float, xb: float) -> void:
	var xs := _stations(xa, xb)
	for i in xs.size() - 1:
		for k in prof.size() - 1:
			var a := _v(xs[i], prof[k].x, prof[k].y)
			var b := _v(xs[i], prof[k + 1].x, prof[k + 1].y)
			var c := _v(xs[i + 1], prof[k + 1].x, prof[k + 1].y)
			var d := _v(xs[i + 1], prof[k].x, prof[k].y)
			for v: Vector3 in [a, b, c, a, c, d]:
				_col.add_vertex(v)

func _lamps() -> void:
	var x := MED0 + 4.0
	while x < MED1 - 2.0:
		if absf(x - XP) > 6.0:
			var base := _v(x, 0.0, 0.84)
			_box(base + Vector3(0, 4.2, 0), Vector3(0.22, 8.4, 0.22), C_POST)
			for s: float in [-1.0, 1.0]:
				var top := base + Vector3(0, 8.3, 0)
				var end := top + Vector3(0, 0.35, s * 2.6)
				_beam(top, end, 0.14, C_POST)
				_box(end + Vector3(0, -0.05, s * 0.4), Vector3(0.5, 0.22, 1.1), C_POST)
				_box(end + Vector3(0, -0.2, s * 0.4), Vector3(0.36, 0.08, 0.9), C_LAMP)
		x += 32.0

func _piers() -> void:
	var x := 346.0
	while x < X3 - 4.0:
		var yb := y_at(x) - 1.25
		if yb > 1.6 and absf(x - XP) > 8.0:
			var foot := -3.0
			for s: float in [-1.0, 1.0]:
				var hgt := yb - 0.9 - foot
				_box(Vector3(x, foot + hgt * 0.5, bz + s * 4.6), Vector3(1.7, hgt, 1.7), C_CONC)
				# полосы на воде у опоры
				_box(Vector3(x, -0.2, bz + s * 4.6), Vector3(2.1, 0.7, 2.1), C_CONC_D)
			_box(Vector3(x, yb - 0.45, bz), Vector3(2.2, 0.9, EDGE * 2.0 - 1.0), C_CONC)
		x += 36.0

func _pylons() -> void:
	var top := H + 36.0
	for s: float in [-1.0, 1.0]:
		var zc: float = bz + s * (EDGE + 2.0)
		# ствол: книзу толще
		_box(Vector3(XP, (-3.0 + H) * 0.5, zc), Vector3(2.8, H + 3.0, 2.8), C_CONC)
		_box(Vector3(XP, (H + top) * 0.5, zc), Vector3(2.2, top - H, 2.2), C_WHITE)
		_box(Vector3(XP, top + 1.2, zc), Vector3(2.6, 2.4, 2.6), C_RED)
		_box(Vector3(XP, top + 2.7, zc), Vector3(0.6, 0.6, 0.6), C_LAMP)
		# ванты веером на край моста с обеих сторон
		for i in 7:
			var d := 14.0 + i * 11.0
			var ya := top - 1.0 - i * 1.6
			for dir: float in [-1.0, 1.0]:
				var xa: float = XP + dir * 1.0
				var xb: float = XP + dir * d
				_beam(Vector3(xa, ya, zc - s * 0.2), _v(xb, s * (EDGE - 0.1), 0.75), 0.13, C_WHITE)
	# ригели между пилонами: под мостом и два наверху
	_box(Vector3(XP, H - 1.9, bz), Vector3(2.4, 1.2, EDGE * 2.0 + 5.2), C_CONC)
	_box(Vector3(XP, top - 8.0, bz), Vector3(1.6, 1.4, EDGE * 2.0 + 4.0), C_WHITE)
	_box(Vector3(XP, top - 0.6, bz), Vector3(1.6, 1.2, EDGE * 2.0 + 4.0), C_RED)

# ---------------------------------------------------------------- физика
func _physics() -> void:
	var body := StaticBody3D.new()
	body.name = "BridgeBody"
	add_child(body)
	# опоры, пилоны, маяк — коробки
	var ms := _col.commit()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(ms.get_faces())
	shape.backface_collision = true
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	for s: float in [-1.0, 1.0]:
		_add_box(body, Vector3(XP, (H + 36.0) * 0.5, bz + s * (EDGE + 2.0)), Vector3(2.8, H + 42.0, 2.8))

func _add_box(body: Node, pos: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	body.add_child(cs)
