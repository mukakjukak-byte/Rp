class_name Village
extends Node3D
## Остров за мостом: деревня «Солнечная» — избы с наличниками за штакетником, магазин, остановка,
## большая ферма (амбар, силосы, коровы, овцы, поля, трактор), пруд с беседкой, сад, маяк.
## Всё — один материал: атлас assets/textures/village_atlas.png (tools/make_village_atlas.py),
## сетки разбиты на куски 64x64 м (камера отсекает невидимые). Коллизия — коробки и цилиндры.
## В игре грузится готовая сцена (tools/bake_village.gd -> assets/village/village.scn); если её нет — строится на лету.

const ATLAS := preload("res://assets/textures/village_atlas.png")
const SHADER := preload("res://assets/shaders/village.gdshader")
const BAKED := "res://assets/village/village.scn"
const CHUNK := 64.0

# ячейки атласа (номер = строка * 8 + столбец)
const C_WHITE := 0; const C_LOGS := 1; const C_PLANK_H := 2; const C_PLANK_V := 3
const C_ROOF := 4; const C_SHINGLE := 5; const C_TILES := 6; const C_BRICK := 7
const C_STONE := 8; const C_WIN := 9; const C_WIN_LIT := 10; const C_ATTIC := 11
const C_DOOR := 12; const C_DOOR2 := 13; const C_BARN_DOOR := 14; const C_HAYLOFT := 15
const C_GRASS := 16; const C_DIRT := 17; const C_GRAVEL := 18; const C_SOIL := 19
const C_CABBAGE := 20; const C_WHEAT := 21; const C_FLOWERS := 22; const C_SAND := 23
const C_STRAW := 24; const C_BALE := 25; const C_COW := 26; const C_WOOL := 27
const C_WATER := 28; const C_SILO := 29; const C_SHED_DOOR := 30; const C_SIGN_SHOP := 31
const C_SIGN_FARM := 32; const C_SIGN_VILLAGE := 33; const C_WOOD := 34; const C_ASPH := 35
const C_BARK := 36; const C_BIRCH := 37; const C_LEAVES := 38; const C_APPLE := 39
const C_SHOP_WIN := 40; const C_WIN_GREEN := 41; const C_SIGN_BUS := 42; const C_CONC := 43
const C_PAVE := 44; const C_METAL := 45; const C_FASCIA := 46; const C_MEADOW := 47
const C_DIRT_ROAD := 48; const C_PEBBLES := 49
const C_OPG_WIN := 50; const C_OPG_BARS := 51; const C_OPG_DOOR := 52; const C_OPG_EMBLEM := 53; const C_OPG_SIGN := 54

const WHITE := Color(1, 1, 1)
const INK := Color(0.2, 0.16, 0.28)
const TRIM := Color(0.97, 0.96, 0.92)
const WOOD := Color(0.78, 0.6, 0.42)
const DARK := Color(0.28, 0.27, 0.32)
const GLOW := Color(1.0, 0.9, 0.55, 0.0)
const ROOFS := [Color(0.36, 0.62, 0.42), Color(0.82, 0.30, 0.26), Color(0.42, 0.58, 0.82), Color(0.55, 0.40, 0.32), Color(0.40, 0.66, 0.70)]
const WALLS := [Color(0.42, 0.62, 0.90), Color(0.98, 0.84, 0.40), Color(0.56, 0.80, 0.52), Color(0.96, 0.70, 0.58), Color(0.78, 0.70, 0.92), Color(0.98, 0.96, 0.90)]
const FENCES := [Color(0.97, 0.96, 0.92), Color(0.45, 0.72, 0.48), Color(0.42, 0.62, 0.90), Color(0.85, 0.66, 0.44)]

const YI := 1.0          # уровень острова
var bz := 258.0          # ось главной улицы (= ось моста)
var icx := 810.0         # центр острова
var x_end := 905.0       # конец главной улицы (разворот)
var cross_x := 776.0     # поперечная улица (ферма на север, пруд на юг)

var _chunks := {}
var _st: SurfaceTool
var _body: StaticBody3D
var _rng := RandomNumberGenerator.new()
var _tris := 0
var _trees := []         # [x, z, r] — чтобы деревья не лезли в постройки
var _busy := []
var _yard_z := 176.0          # Rect2 занятых мест

## В игре: готовая сцена, если есть; иначе построить.
static func create(z: float) -> Node3D:
	if ResourceLoader.exists(BAKED):
		var n: Node3D = (load(BAKED) as PackedScene).instantiate()
		return n
	var v := Village.new()
	v.name = "Village"
	v.build(z)
	return v

# ======================================================================= остров
static func island_r(a: float) -> float:
	var rx := 176.0
	var rz := 168.0
	var e := 1.0 / sqrt(pow(cos(a) / rx, 2.0) + pow(sin(a) / rz, 2.0))
	return e * (1.0 + 0.045 * sin(3.0 * a + 0.6) + 0.03 * sin(5.0 * a + 2.1))

func inside(x: float, z: float, margin := 0.0) -> bool:
	var d := Vector2(x - icx, z - bz)
	return d.length() < island_r(d.angle()) - margin

func build(z: float) -> void:
	bz = z
	_rng.seed = 20261210
	# западный край острова — у конца моста
	icx = Bridge.X3 - 3.0 + island_r(PI)
	x_end = icx + island_r(0.0) - 70.0
	_body = StaticBody3D.new()
	_body.name = "VillageBody"
	add_child(_body)
	_ground()
	_roads()
	_houses()
	_square()
	_farm()
	_south()
	_opg()
	_lighthouse()
	_entry_signs()
	_street_lamps()
	_forest()
	_meadows()
	_drive_spots()
	_commit()

func _commit() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("atlas", ATLAS)
	for key in _chunks:
		var st: SurfaceTool = _chunks[key]
		st.generate_normals()
		st.index()
		var mesh := st.commit()
		mesh.surface_set_material(0, mat)
		var mi := MeshInstance3D.new()
		mi.name = "Chunk_%d_%d" % [key.x, key.y]
		mi.mesh = mesh
		add_child(mi)
	print("Village: кусков %d, треугольников %d, форм коллизии %d" % [_chunks.size(), _tris, _body.get_child_count()])

# ======================================================================= примитивы
func _at(p: Vector3) -> void:
	var k := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	if not _chunks.has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)   # плоские нормали: углы домов и край острова не «заваливаются»
		_chunks[k] = st
	_st = _chunks[k]

func _vtx(p: Vector3, uv: Vector2, cell: int, col: Color) -> void:
	var lc := col.srgb_to_linear()
	lc.a = col.a
	_st.set_color(lc)
	_st.set_uv(uv)
	_st.set_uv2(Vector2(cell % 8, cell / 8))
	_st.add_vertex(p)

func _tri(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, cell: int, col: Color) -> void:
	_vtx(a, ua, cell, col); _vtx(b, ub, cell, col); _vtx(c, uc, cell, col)
	_tris += 1

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, cell: int, col: Color) -> void:
	_tri(a, b, c, ua, ub, uc, cell, col)
	_tri(a, c, d, ua, uc, ud, cell, col)

## Плоская картинка (окно, дверь, вывеска): центр, «вправо», «вверх», размеры. UV 0..1 (верх картинки — сверху).
func _decal(c: Vector3, right: Vector3, up: Vector3, w: float, h: float, cell: int, col := WHITE) -> void:
	var r := right.normalized() * w * 0.5
	var u := up.normalized() * h * 0.5
	var e := 0.002
	_quad(c - r - u, c + r - u, c + r + u, c - r + u, Vector2(e, 1 - e), Vector2(1 - e, 1 - e), Vector2(1 - e, e), Vector2(e, e), cell, col)

## Плоскость с тайлингом в метрах: углы a,b,c,d; uv считаются по осям u_axis/v_axis.
func _plane(a: Vector3, b: Vector3, c: Vector3, d: Vector3, cell: int, col: Color, tile: float, u_axis: Vector3, v_axis: Vector3, origin := Vector3.ZERO) -> void:
	var f := func(p: Vector3) -> Vector2: return Vector2((p - origin).dot(u_axis), -(p - origin).dot(v_axis)) / tile
	_quad(a, b, c, d, f.call(a), f.call(b), f.call(c), f.call(d), cell, col)

## Коробка: c — центр, s — размер, basis — поворот. side/top — ячейки боков и верха.
func _box(c: Vector3, s: Vector3, b: Basis, side: int, col: Color, tile := 1.0, top := -1, top_col := Color(-1, 0, 0)) -> void:
	if top < 0: top = side
	if top_col.r < 0: top_col = col
	var h := s * 0.5
	var p := []
	for i in 8:
		p.append(c + b * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
	var X := b.x.normalized(); var Y := b.y.normalized(); var Z := b.z.normalized()
	# бока: u — по горизонтали грани, v — вверх
	_plane(p[4], p[5], p[7], p[6], side, col, tile, X, Y, p[4])     # +z
	_plane(p[1], p[0], p[2], p[3], side, col, tile, -X, Y, p[1])    # -z
	_plane(p[5], p[1], p[3], p[7], side, col, tile, -Z, Y, p[5])    # +x
	_plane(p[0], p[4], p[6], p[2], side, col, tile, Z, Y, p[0])     # -x
	_plane(p[2], p[6], p[7], p[3], top, top_col, tile, X, Z, p[2])  # верх
	_plane(p[0], p[1], p[5], p[4], side, col.darkened(0.2), tile, X, Z, p[0])  # низ

func _beam(a: Vector3, b: Vector3, w: float, cell: int, col: Color, tile := 1.0) -> void:
	var d := b - a
	var z := d.normalized()
	var x := z.cross(Vector3.UP)
	if x.length() < 0.01: x = Vector3.RIGHT
	x = x.normalized()
	var y := x.cross(z).normalized()
	_box((a + b) * 0.5, Vector3(w, w, d.length()), Basis(x, y, z), cell, col, tile)

func _cyl(base: Vector3, r0: float, r1: float, h: float, cell: int, col: Color, seg := 12, tile := 1.0, cap := true, cap_cell := -1, cap_col := Color(-1, 0, 0)) -> void:
	if cap_cell < 0: cap_cell = cell
	if cap_col.r < 0: cap_col = col
	var circ := TAU * maxf(r0, r1)
	var ut := maxf(1.0, roundf(circ / tile))   # целое число плиток по кругу — без шва
	_st.set_smooth_group(1)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var u0 := ut * float(i) / seg
		var u1 := ut * float(i + 1) / seg
		_quad(base + d0 * r0, base + d1 * r0, base + d1 * r1 + Vector3(0, h, 0), base + d0 * r1 + Vector3(0, h, 0),
			Vector2(u0, h / tile), Vector2(u1, h / tile), Vector2(u1, 0), Vector2(u0, 0), cell, col)
	_st.set_smooth_group(-1)
	if cap and r1 > 0.01:
		var t := base + Vector3(0, h, 0)
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			_tri(t, t + d0 * r1, t + d1 * r1, Vector2(0.5, 0.5), Vector2(0.5, 0.5) + Vector2(d0.x, d0.z) * 0.49, Vector2(0.5, 0.5) + Vector2(d1.x, d1.z) * 0.49, cap_cell, cap_col)

## Пухлый шар (крона, облачко сена): низкополигональный эллипсоид
func _blob(c: Vector3, r: Vector3, cell: int, col: Color, tile := 1.5) -> void:
	_st.set_smooth_group(2)
	_blob_body(c, r, cell, col, tile)
	_st.set_smooth_group(-1)

func _blob_body(c: Vector3, r: Vector3, cell: int, col: Color, tile: float) -> void:
	var seg := 8
	var rings := 5
	for j in rings:
		var b0 := PI * (float(j) / rings - 0.5)
		var b1 := PI * (float(j + 1) / rings - 0.5)
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var p := func(a: float, bb: float) -> Vector3: return c + Vector3(cos(a) * cos(bb) * r.x, sin(bb) * r.y, sin(a) * cos(bb) * r.z)
			var uv := func(a: float, bb: float) -> Vector2: return Vector2(a * maxf(r.x, r.z) / tile, -bb * r.y / tile)
			_quad(p.call(a0, b0), p.call(a1, b0), p.call(a1, b1), p.call(a0, b1), uv.call(a0, b0), uv.call(a1, b0), uv.call(a1, b1), uv.call(a0, b1), cell, col)

## Плоский многоугольник на высоте y (веер от центра), uv — мировые xz / tile
func _poly(pts: Array, y: float, cell: int, col: Color, tile: float) -> void:
	var c := Vector2.ZERO
	for p in pts: c += p
	c /= pts.size()
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		_tri(Vector3(c.x, y, c.y), Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), c / tile, a / tile, b / tile, cell, col)

func _rect(x0: float, z0: float, x1: float, z1: float, y: float, cell: int, col: Color, tile: float) -> void:
	_at(Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5))
	_quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1),
		Vector2(x0, z0) / tile, Vector2(x1, z0) / tile, Vector2(x1, z1) / tile, Vector2(x0, z1) / tile, cell, col)

# ---------------------------------------------------------------- коллизия
func _solid(c: Vector3, s: Vector3, yaw := 0.0) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = s
	cs.shape = b
	cs.position = c
	cs.rotation.y = yaw
	_body.add_child(cs)

func _solid_cyl(base: Vector3, r: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	cs.shape = c
	cs.position = base + Vector3(0, h * 0.5, 0)
	_body.add_child(cs)

func _mark(x0: float, z0: float, x1: float, z1: float) -> void:
	_busy.append(Rect2(minf(x0, x1), minf(z0, z1), absf(x1 - x0), absf(z1 - z0)))

func _free(x: float, z: float, r: float) -> bool:
	for b in _busy:
		if (b as Rect2).grow(r).has_point(Vector2(x, z)):
			return false
	for t in _trees:
		if Vector2(x - t[0], z - t[1]).length() < r + t[2]:
			return false
	if Highway.dist_to(Vector2(x, z)) < r + 12.0:
		return false
	return inside(x, z, 14.0)

# ======================================================================= земля и дороги
func _ground() -> void:
	var n := 120
	var outer := []
	var mid := []
	var rim := []
	for i in n:
		var a := TAU * i / n
		var r := island_r(a)
		var d := Vector2(cos(a), sin(a))
		outer.append(Vector2(icx, bz) + d * r)
		mid.append(Vector2(icx, bz) + d * (r - 11.0))
		rim.append(Vector2(icx, bz) + d * (r + 7.0))
	# трава (кусками по сектору, чтобы попадала в свои куски сетки)
	for i in n:
		var a: Vector2 = mid[i]
		var b: Vector2 = mid[(i + 1) % n]
		_tri_fan_sector(a, b)
	# песок и подводный склон
	for i in n:
		var a0: Vector2 = mid[i]; var a1: Vector2 = mid[(i + 1) % n]
		var b0: Vector2 = outer[i]; var b1: Vector2 = outer[(i + 1) % n]
		var c0: Vector2 = rim[i]; var c1: Vector2 = rim[(i + 1) % n]
		_at(Vector3(b0.x, YI, b0.y))
		var t := 6.0
		_quad(Vector3(a0.x, YI, a0.y), Vector3(a1.x, YI, a1.y), Vector3(b1.x, YI - 0.25, b1.y), Vector3(b0.x, YI - 0.25, b0.y),
			a0 / t, a1 / t, b1 / t, b0 / t, C_SAND, WHITE)
		_quad(Vector3(b0.x, YI - 0.25, b0.y), Vector3(b1.x, YI - 0.25, b1.y), Vector3(c1.x, -1.8, c1.y), Vector3(c0.x, -1.8, c0.y),
			b0 / t, b1 / t, c1 / t, c0 / t, C_PEBBLES, Color(0.9, 0.86, 0.8))
	# коллизия: плита острова (трисетка) + невидимый борт по краю (кроме въезда с моста)
	var faces := PackedVector3Array()
	for i in n:
		var a: Vector2 = outer[i]
		var b: Vector2 = outer[(i + 1) % n]
		faces.append_array([Vector3(icx, YI, bz), Vector3(a.x, YI, a.y), Vector3(b.x, YI, b.y)])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_body.add_child(cs)
	for i in n:
		var a: Vector2 = outer[i]
		var b: Vector2 = outer[(i + 1) % n]
		var m := (a + b) * 0.5
		if m.x < icx and absf(m.y - bz) < 9.0:
			continue
		if Highway.dist_to(m) < 14.0:   # въезд с трассы М-1
			continue
		var d := b - a
		var nrm := Vector2(d.y, -d.x).normalized()
		var p := m + nrm * 1.5 * (1.0 if nrm.dot(m - Vector2(icx, bz)) > 0 else -1.0)
		_solid(Vector3(p.x, YI + 1.5, p.y), Vector3(1.0, 5.0, d.length() + 0.8), -atan2(d.y, d.x) + PI / 2)

func _tri_fan_sector(a: Vector2, b: Vector2) -> void:
	# сектор от центра до края, разбитый на кольца по 40 м (чтобы куски сетки были компактнее)
	var c := Vector2(icx, bz)
	var steps := 5
	var t := 8.0
	for k in steps:
		var f0 := float(k) / steps
		var f1 := float(k + 1) / steps
		var p0 := c.lerp(a, f0); var p1 := c.lerp(b, f0)
		var q0 := c.lerp(a, f1); var q1 := c.lerp(b, f1)
		_at(Vector3(q0.x, YI, q0.y))
		if k == 0:
			_tri(Vector3(c.x, YI, c.y), Vector3(q0.x, YI, q0.y), Vector3(q1.x, YI, q1.y), c / t, q0 / t, q1 / t, C_GRASS, WHITE)
		else:
			_quad(Vector3(p0.x, YI, p0.y), Vector3(q0.x, YI, q0.y), Vector3(q1.x, YI, q1.y), Vector3(p1.x, YI, p1.y), p0 / t, q0 / t, q1 / t, p1 / t, C_GRASS, WHITE)

func _road_x(x0: float, x1: float, zc: float, half: float, cell := C_ASPH, mark := true) -> void:
	var y := YI + 0.03
	var x := x0
	while x < x1 - 0.01:
		var xb := minf(x + 16.0, x1)
		_rect(x, zc - half, xb, zc + half, y, cell, WHITE, 6.0)
		x = xb
	if not mark:
		return
	x = x0 + 2.0
	while x < x1 - 3.0:
		if absf(x - cross_x) > 8.0:
			_rect(x, zc - 0.08, x + 3.0, zc + 0.08, y + 0.005, C_WHITE, WHITE, 1.0)
		x += 8.0
	# края
	for s: float in [-1.0, 1.0]:
		x = x0
		while x < x1 - 0.01:
			var xb := minf(x + 16.0, x1)
			if absf((x + xb) * 0.5 - cross_x) > 12.0:
				_rect(x, zc + s * (half - 0.35) - 0.07, xb, zc + s * (half - 0.35) + 0.07, y + 0.005, C_WHITE, WHITE, 1.0)
			x = xb

func _road_z(z0: float, z1: float, xc: float, half: float, cell := C_ASPH, mark := true) -> void:
	var y := YI + 0.03 + (0.002 if cell == C_ASPH else 0.0)
	var z := z0
	if cell == C_DIRT_ROAD:
		# колеи по ширине дороги: u = 0..1 поперёк, v — вдоль
		while z < z1 - 0.01:
			var zb := minf(z + 16.0, z1)
			_at(Vector3(xc, y, (z + zb) * 0.5))
			var k := 2.0 * half
			_quad(Vector3(xc - half, y, z), Vector3(xc + half, y, z), Vector3(xc + half, y, zb), Vector3(xc - half, y, zb),
				Vector2(0.0, z / k), Vector2(1.0, z / k), Vector2(1.0, zb / k), Vector2(0.0, zb / k), cell, WHITE)
			z = zb
		return
	while z < z1 - 0.01:
		var zb := minf(z + 16.0, z1)
		_rect(xc - half, z, xc + half, zb, y, cell, WHITE, 6.0)
		z = zb
	if mark:
		z = z0 + 2.0
		while z < z1 - 3.0:
			if absf(z - bz) > 8.0:
				_rect(xc - 0.08, z, xc + 0.08, z + 3.0, y + 0.005, C_WHITE, WHITE, 1.0)
			z += 8.0

func _roads() -> void:
	# главная улица: продолжение моста (асфальт 9.2 м) + тротуары из гравия как на мосту
	_road_x(Bridge.X3 - 0.5, x_end, bz, Bridge.ROAD)
	for s: float in [-1.0, 1.0]:
		var x := Bridge.X3 - 0.5
		while x < x_end:
			var xb := minf(x + 16.0, x_end)
			if absf((x + xb) * 0.5 - cross_x) > 10.0:
				_rect(x, bz + s * Bridge.ROAD if s > 0 else bz - Bridge.WALK, xb, bz + Bridge.WALK if s > 0 else bz - Bridge.ROAD, YI + 0.025, C_GRAVEL, WHITE, 3.0)
			x = xb
	_mark(Bridge.X3, bz - 7.0, x_end + 14.0, bz + 7.0)
	# разворотный круг в конце улицы
	var rc := Vector2(x_end + 4.0, bz)
	var pts := []
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(rc + Vector2(cos(a), sin(a)) * 13.0)
	_at(Vector3(rc.x, YI, rc.y))
	_poly(pts, YI + 0.028, C_ASPH, WHITE, 6.0)
	var inner := []
	for i in 20:
		var a := TAU * i / 20.0
		inner.append(rc + Vector2(cos(a), sin(a)) * 4.0)
	_poly(inner, YI + 0.2, C_FLOWERS, WHITE, 3.0)
	_cyl(Vector3(rc.x, YI, rc.y), 4.1, 4.1, 0.2, C_WHITE, TRIM, 20, 1.0, false)
	_mark(rc.x - 14, rc.y - 14, rc.x + 14, rc.y + 14)
	# поперечная улица: на север к ферме, на юг к пруду
	_road_z(bz - 36.0, bz - Bridge.ROAD, cross_x, 3.5)
	_road_z(bz + Bridge.ROAD, bz + 40.0, cross_x, 3.5)
	_mark(cross_x - 5, bz - 38, cross_x + 5, bz + 42)
	# пешеходные переходы у перекрёстка
	for s: float in [-1.0, 1.0]:
		var xz := cross_x + s * 9.0
		for k in 5:
			var zc := bz - 3.6 + k * 1.8
			_rect(xz - 1.4, zc - 0.45, xz + 1.4, zc + 0.45, YI + 0.036, C_WHITE, WHITE, 1.0)

# ======================================================================= дома
## Изба: фронтон с чердачным окном к улице, три окна с наличниками, вход сбоку с крыльцом.
## c — центр на земле, yaw — поворот (лицо дома смотрит в +z локально), v — номер варианта.
func _house(c: Vector3, yaw: float, v: int) -> void:
	var b := Basis(Vector3.UP, yaw)
	var X := b.x; var Z := b.z
	_at(c)
	var w := 7.2 + (v % 3) * 0.6      # фасад к улице
	var d := 8.4 + (v % 2) * 1.2      # вглубь
	var fh := 0.6                      # цоколь
	var wh := 3.0                      # высота стен
	var is_log := v % 3 != 1
	var wall_col: Color = Color(0.98, 0.86, 0.70) if is_log else WALLS[v % WALLS.size()]
	var wall_cell := C_LOGS if is_log else C_PLANK_H
	var nal_cell := C_WIN if v % 2 == 0 else C_WIN_GREEN
	var roof_col: Color = ROOFS[v % ROOFS.size()]
	var top := fh + wh
	# цоколь
	_box(c + Vector3(0, fh * 0.5, 0), Vector3(w + 0.3, fh, d + 0.3), b, C_STONE, Color(0.95, 0.95, 0.95), 1.6)
	# стены
	var corners := [Vector3(-w / 2, 0, d / 2), Vector3(w / 2, 0, d / 2), Vector3(w / 2, 0, -d / 2), Vector3(-w / 2, 0, -d / 2)]
	for i in 4:
		var p0: Vector3 = c + b * corners[i] + Vector3(0, fh, 0)
		var p1: Vector3 = c + b * corners[(i + 1) % 4] + Vector3(0, fh, 0)
		var dir := (p1 - p0).normalized()
		_plane(p0, p1, p1 + Vector3(0, wh, 0), p0 + Vector3(0, wh, 0), wall_cell, wall_col, 1.2, dir, Vector3.UP, p0 + Vector3(0, wh, 0))
		# угол: торцы брёвен / белая доска
		if is_log:
			for k in 10:
				_cyl(p0 + Vector3(0, k * 0.3, 0) - dir * 0.0, 0.16, 0.16, 0.3, C_LOGS, wall_col.darkened(0.1), 6, 1.2, false)
		else:
			_box(p0 + Vector3(0, wh * 0.5, 0), Vector3(0.22, wh, 0.22), b, C_WHITE, TRIM)
	# окна: фасад — 3 окна, бока — по 2, зад — 1
	var wy := fh + 1.75
	var lit := v % 4 == 1
	var shut: Color = FENCES[(v + 2) % FENCES.size()] if is_log else TRIM
	for k in 3:
		var x := (k - 1) * w * 0.3
		_decal(c + b * Vector3(x, 0, d / 2 + 0.04) + Vector3(0, wy, 0), X, Vector3.UP, 1.25, 1.65, C_WIN_LIT if lit and k == 1 else nal_cell)
		for sd: float in [-1.0, 1.0]:   # ставни
			_box(c + b * Vector3(x + sd * 0.86, 0, d / 2 + 0.08) + Vector3(0, wy - 0.05, 0), Vector3(0.44, 1.45, 0.06), b, C_PLANK_V, shut, 0.9)
	for k in 2:
		var z := -d * 0.3 + k * d * 0.45
		_decal(c + b * Vector3(-w / 2 - 0.04, 0, z) + Vector3(0, wy, 0), -Z, Vector3.UP, 1.25, 1.65, nal_cell)
	_decal(c + b * Vector3(w / 2 + 0.04, 0, -d * 0.28) + Vector3(0, wy, 0), Z, Vector3.UP, 1.25, 1.65, nal_cell)
	_decal(c + b * Vector3(0, 0, -d / 2 - 0.04) + Vector3(0, wy, 0), -X, Vector3.UP, 1.25, 1.65, nal_cell)
	# дверь и крыльцо — на правом боку (+x локально), ближе к улице
	var dz := d * 0.18
	_decal(c + b * Vector3(w / 2 + 0.05, 0, dz) + Vector3(0, fh + 1.05, 0), Z, Vector3.UP, 1.05, 2.1, C_DOOR if v % 2 == 0 else C_DOOR2)
	var pc := c + b * Vector3(w / 2 + 0.85, 0, dz)
	_box(pc + Vector3(0, fh * 0.5, 0), Vector3(1.6, fh, 2.0), b, C_PLANK_H, WOOD.lightened(0.2), 1.0)
	for s: float in [-1.0, 1.0]:   # перила крыльца
		_box(c + b * Vector3(w / 2 + 0.85, 0, dz + s * 1.05) + Vector3(0, fh + 0.85, 0), Vector3(1.6, 0.07, 0.07), b, C_WHITE, TRIM)
		for k in 3:
			_box(c + b * Vector3(w / 2 + 0.2 + k * 0.5, 0, dz + s * 1.05) + Vector3(0, fh + 0.42, 0), Vector3(0.06, 0.84, 0.06), b, C_WHITE, TRIM)
	for k in 2:   # ступени
		var sh := fh * (k + 1) / 3.0
		_box(c + b * Vector3(w / 2 + 1.65 + (1 - k) * 0.3, 0, dz) + Vector3(0, sh * 0.5, 0), Vector3(0.3, sh, 1.4), b, C_PLANK_H, WOOD.lightened(0.1), 1.0)
	for s: float in [-1.0, 1.0]:   # столбики и козырёк
		_box(c + b * Vector3(w / 2 + 1.75, 0, dz + s * 1.1) + Vector3(0, fh + 1.1, 0), Vector3(0.12, 2.2, 0.12), b, C_WHITE, TRIM)
	# навес над крыльцом: односкатный, под свесом крыши
	var n0 := c + b * Vector3(w / 2, 0, dz - 1.25) + Vector3(0, fh + 2.45, 0)
	var n1 := c + b * Vector3(w / 2, 0, dz + 1.25) + Vector3(0, fh + 2.45, 0)
	var n2 := c + b * Vector3(w / 2 + 1.9, 0, dz + 1.25) + Vector3(0, fh + 2.15, 0)
	var n3 := c + b * Vector3(w / 2 + 1.9, 0, dz - 1.25) + Vector3(0, fh + 2.15, 0)
	_quad(n0, n1, n2, n3, Vector2(0, 0), Vector2(1.8, 0), Vector2(1.8, 1.4), Vector2(0, 1.4), C_ROOF, roof_col)
	var th := Vector3(0, -0.12, 0)
	_quad(n3, n2, n2 + th, n3 + th, Vector2(0, 0), Vector2(2, 0), Vector2(2, 0.1), Vector2(0, 0.1), C_WHITE, TRIM)
	# крыша: конёк вдоль глубины дома (фронтон к улице)
	_gable(c + Vector3(0, top, 0), w, d, 2.7, b, roof_col, wall_col, false, true, v)
	# труба
	_box(c + b * Vector3(-w * 0.18, 0, -d * 0.15) + Vector3(0, top + 2.4, 0), Vector3(0.6, 1.8, 0.6), b, C_BRICK, WHITE, 1.0)
	_box(c + b * Vector3(-w * 0.18, 0, -d * 0.15) + Vector3(0, top + 3.35, 0), Vector3(0.75, 0.12, 0.75), b, C_WHITE, DARK)
	# ящики с цветами под окнами фасада
	for k in 3:
		var x := (k - 1) * w * 0.3
		_box(c + b * Vector3(x, 0, d / 2 + 0.22) + Vector3(0, fh + 0.82, 0), Vector3(1.1, 0.22, 0.3), b, C_WOOD, WOOD, 1.0, C_FLOWERS, WHITE)
	# лавочка у фасада
	_bench(c + b * Vector3(-w * 0.25, 0, d / 2 + 0.9), b)
	_solid(c + Vector3(0, (fh + wh) * 0.5, 0), Vector3(w + 0.4, fh + wh, d + 0.4), yaw)
	_solid(pc + Vector3(0, fh * 0.5, 0), Vector3(1.6, fh, 2.0), yaw)

## Двускатная крыша: c — середина верха стен, w/d — размер (конёк вдоль локальной z, если along_z),
## rh — высота конька. Фронтоны заполняются досками; у дома — чердачное окно и белые причелины.
func _gable(c: Vector3, w: float, d: float, rh: float, b: Basis, roof_col: Color, wall_col: Color, small := false, along_z := true, v := 0) -> void:
	var ov := 0.45 if not small else 0.25
	# локальные оси: конёк вдоль R, скаты в стороны S
	var R := b.z if along_z else b.x
	var Sd := b.x if along_z else b.z
	var half_l := (d if along_z else w) * 0.5 + ov
	var half_s := (w if along_z else d) * 0.5
	var ridge := c + Vector3(0, rh, 0)
	var eave_drop := rh * ov / half_s
	for s: float in [-1.0, 1.0]:
		var e0 := c + Sd * s * (half_s + ov) - R * half_l - Vector3(0, eave_drop, 0)
		var e1 := c + Sd * s * (half_s + ov) + R * half_l - Vector3(0, eave_drop, 0)
		var r0 := ridge - R * half_l
		var r1 := ridge + R * half_l
		var slope_len := (r0 - e0).length()
		var uv_e0 := Vector2(-half_l, slope_len) / 1.4; var uv_e1 := Vector2(half_l, slope_len) / 1.4
		var uv_r0 := Vector2(-half_l, 0) / 1.4; var uv_r1 := Vector2(half_l, 0) / 1.4
		if s > 0:
			_quad(e0, e1, r1, r0, uv_e0, uv_e1, uv_r1, uv_r0, C_ROOF, roof_col)
		else:
			_quad(e1, e0, r0, r1, uv_e1, uv_e0, uv_r0, uv_r1, C_ROOF, roof_col)
		# торец ската (толщина)
		var th := Vector3(0, -0.14, 0)
		_quad(e0, e1, e1 + th, e0 + th, Vector2(0, 0), Vector2(4, 0), Vector2(4, 0.1), Vector2(0, 0.1), C_WHITE, TRIM)
	# конёк
	_box(ridge + Vector3(0, 0.04, 0), Vector3(0.28, 0.12, half_l * 2.0 + 0.05) if along_z else Vector3(half_l * 2.0 + 0.05, 0.12, 0.28), b, C_WHITE, roof_col.darkened(0.2))
	# фронтоны
	for s: float in [-1.0, 1.0]:
		var base := c + R * s * (half_l - ov)
		var a := base - Sd * half_s
		var bb := base + Sd * half_s
		var t := base + Vector3(0, rh, 0)
		var tile := 1.0
		_tri(a, bb, t, Vector2(0, 0), Vector2(half_s * 2.0, 0) / tile, Vector2(half_s, -rh) / tile, C_PLANK_V, wall_col)
		if small:
			continue
		# белые резные причелины по краю фронтона
		var out := R * s * 0.06
		_beam(a - Sd * ov - Vector3(0, eave_drop, 0) + out + R * s * ov, t + out + R * s * ov + Vector3(0, 0.1, 0), 0.22, C_WHITE, TRIM)
		_beam(bb + Sd * ov - Vector3(0, eave_drop, 0) + out + R * s * ov, t + out + R * s * ov + Vector3(0, 0.1, 0), 0.22, C_WHITE, TRIM)
		if s > 0:   # чердачное окно к улице
			_decal(base + R * 0.05 + Vector3(0, rh * 0.42, 0), Sd, Vector3.UP, 1.15, 1.15, C_ATTIC, wall_col.lightened(0.4))
			# полотенце (резная доска под коньком)
			_box(t + R * (ov + 0.1) - Vector3(0, 0.6, 0), Vector3(0.3, 1.0, 0.06) if along_z else Vector3(0.06, 1.0, 0.3), b, C_WHITE, TRIM)
	# подшивка свеса снизу: светлая
	for s: float in [-1.0, 1.0]:
		var e0 := c + Sd * s * (half_s + ov) - R * half_l - Vector3(0, eave_drop, 0)
		var e1 := c + Sd * s * (half_s + ov) + R * half_l - Vector3(0, eave_drop, 0)
		var i0 := c + Sd * s * half_s - R * half_l
		var i1 := c + Sd * s * half_s + R * half_l
		_quad(e0, e1, i1, i0, Vector2(0, 0), Vector2(half_l, 0), Vector2(half_l, 0.4), Vector2(0, 0.4), C_PLANK_H, TRIM.darkened(0.1))

func _bench(p: Vector3, b: Basis) -> void:
	_box(p + Vector3(0, 0.45, 0), Vector3(1.6, 0.08, 0.42), b, C_WOOD, WOOD, 1.0)
	_box(p + b * Vector3(0, 0, -0.2) + Vector3(0, 0.75, 0), Vector3(1.6, 0.4, 0.06), b, C_WOOD, WOOD, 1.0)
	for s: float in [-1.0, 1.0]:
		_box(p + b * Vector3(s * 0.65, 0, 0) + Vector3(0, 0.22, 0), Vector3(0.08, 0.44, 0.38), b, C_WHITE, DARK)

## Штакетник от a до b (на земле), с калиткой в точке gate (доля 0..1, < 0 — без калитки)
func _picket(a: Vector3, b: Vector3, col: Color, gate := -1.0, gate_w := 1.4) -> void:
	var d := b - a
	var L := d.length()
	var dir := d / L
	var side := dir.cross(Vector3.UP).normalized()
	_at((a + b) * 0.5)
	var h := 1.25
	var g0 := gate * L - gate_w * 0.5
	var g1 := gate * L + gate_w * 0.5
	var in_gate := func(t: float) -> bool: return gate >= 0.0 and t > g0 - 0.05 and t < g1 + 0.05
	# прожилины
	var segs := [[0.0, L]] if gate < 0.0 else [[0.0, g0], [g1, L]]
	for sg in segs:
		var t0: float = sg[0]
		var t1: float = sg[1]
		if t1 - t0 < 0.1: continue
		for y: float in [0.35, 0.95]:
			_beam(a + dir * t0 + Vector3(0, YI + y, 0) - side * 0.05, a + dir * t1 + Vector3(0, YI + y, 0) - side * 0.05, 0.07, C_WHITE, col.darkened(0.06))
		var m := a + dir * (t0 + t1) * 0.5
		_solid(m + Vector3(0, YI + 0.7, 0), Vector3(0.2, 1.4, t1 - t0), atan2(dir.x, dir.z))
	# столбы
	var t := 0.0
	while t <= L + 0.01:
		if not in_gate.call(t) or absf(t - g0) < 0.1 or absf(t - g1) < 0.1:
			_box(a + dir * t + Vector3(0, YI + h * 0.5, 0), Vector3(0.13, h + 0.1, 0.13), Basis(Vector3.UP, atan2(dir.x, dir.z)), C_WHITE, col.darkened(0.12))
		t += 2.4
	if gate >= 0.0:
		for gt: float in [g0, g1]:
			_box(a + dir * gt + Vector3(0, YI + 0.8, 0), Vector3(0.16, 1.6, 0.16), Basis(Vector3.UP, atan2(dir.x, dir.z)), C_WHITE, col.darkened(0.15))
	# штакетины: плоские доски с острым верхом
	t = 0.1
	var pw := 0.12
	while t < L - 0.05:
		if not in_gate.call(t):
			var p := a + dir * t + Vector3(0, YI, 0)
			var l := -dir * pw * 0.5
			var r := dir * pw * 0.5
			var hh := h - 0.12
			_quad(p + l + Vector3(0, 0.08, 0), p + r + Vector3(0, 0.08, 0), p + r + Vector3(0, hh, 0), p + l + Vector3(0, hh, 0),
				Vector2(0, 1), Vector2(0.1, 1), Vector2(0.1, 0), Vector2(0, 0), C_WHITE, col)
			_tri(p + l + Vector3(0, hh, 0), p + r + Vector3(0, hh, 0), p + Vector3(0, h, 0), Vector2(0, 0), Vector2(0.1, 0), Vector2(0.05, 0), C_WHITE, col)
		t += 0.24

## Жердевая изгородь фермы (столбы + 3 жерди)
func _rails(a: Vector3, b: Vector3, gate := -1.0, gate_w := 8.0) -> void:
	var d := b - a
	var L := d.length()
	var dir := d / L
	var yaw := atan2(dir.x, dir.z)
	var g0 := gate * L - gate_w * 0.5
	var g1 := gate * L + gate_w * 0.5
	var segs := [[0.0, L]] if gate < 0.0 else [[0.0, g0], [g1, L]]
	var col := Color(0.86, 0.68, 0.48)
	for sg in segs:
		var t0: float = sg[0]
		var t1: float = sg[1]
		if t1 - t0 < 0.2: continue
		var n := maxi(1, ceili((t1 - t0) / 3.0))
		for k in n + 1:
			var p := a + dir * (t0 + (t1 - t0) * k / n)
			_at(p)
			_box(p + Vector3(0, YI + 0.7, 0), Vector3(0.18, 1.4, 0.18), Basis(Vector3.UP, yaw), C_WOOD, col.darkened(0.2))
		for k in n:
			var p0 := a + dir * (t0 + (t1 - t0) * k / n)
			var p1 := a + dir * (t0 + (t1 - t0) * (k + 1) / n)
			_at(p0)
			for y: float in [0.45, 0.85, 1.2]:
				_beam(p0 + Vector3(0, YI + y, 0), p1 + Vector3(0, YI + y, 0), 0.1, C_WOOD, col)
		var m := a + dir * (t0 + t1) * 0.5
		_solid(m + Vector3(0, YI + 0.75, 0), Vector3(0.2, 1.5, t1 - t0), yaw)

## Участок: x0..x1 вдоль улицы, z_front — забор у улицы, глубина dep в сторону s (-1 север, +1 юг)
func _plot(x0: float, x1: float, z_front: float, s: float, v: int) -> void:
	var dep := 26.0
	var z_back := z_front + s * dep
	var fcol: Color = FENCES[v % FENCES.size()]
	# дом фасадом к улице (локальная +z = к улице); крыльцо — на локальной +x
	var yaw := 0.0 if s < 0 else PI
	var hw := 7.2 + (v % 3) * 0.6
	var hd := 8.4 + (v % 2) * 1.2
	var hx := x0 + (x1 - x0) * (0.38 if s < 0 else 0.62)
	var hz := z_front + s * (4.5 + hd * 0.5)
	var c := Vector3(hx, YI, hz)
	_house(c, yaw, v)
	var porch := c + Basis(Vector3.UP, yaw) * Vector3(hw / 2 + 2.1, 0, hd * 0.18)
	var gate_x := clampf(porch.x, x0 + 1.5, x1 - 1.5)
	_picket(Vector3(x0, 0, z_front), Vector3(x1, 0, z_front), fcol, (gate_x - x0) / (x1 - x0))
	_picket(Vector3(x1, 0, z_front), Vector3(x1, 0, z_back), fcol)
	_picket(Vector3(x1, 0, z_back), Vector3(x0, 0, z_back), fcol)
	_picket(Vector3(x0, 0, z_back), Vector3(x0, 0, z_front), fcol)
	_mark(x0, z_front, x1, z_back)
	# дорожка от калитки к крыльцу и палисадник с цветами у фасада
	_rect(gate_x - 0.7, minf(z_front, porch.z) - 0.2, gate_x + 0.7, maxf(z_front, porch.z) + 0.7, YI + 0.02, C_GRAVEL, WHITE, 2.0)
	var fz0 := z_front + s * 0.6
	var fz1 := z_front + s * 2.6
	_rect(hx - hw * 0.45, minf(fz0, fz1), hx + hw * 0.45, maxf(fz0, fz1), YI + 0.03, C_FLOWERS, WHITE, 2.0)
	# полоска цветов между забором и тротуаром
	_rect(x0 + 0.3, minf(z_front - s * 1.1, z_front - s * 0.15), x1 - 0.3, maxf(z_front - s * 1.1, z_front - s * 0.15), YI + 0.015, C_MEADOW, WHITE, 2.5)
	# почтовый ящик у калитки
	var mb := Vector3(gate_x + 1.2, YI, z_front - s * 0.35)
	_box(mb + Vector3(0, 0.55, 0), Vector3(0.08, 1.1, 0.08), Basis.IDENTITY, C_WOOD, WOOD.darkened(0.2), 1.0)
	_box(mb + Vector3(0, 1.2, 0), Vector3(0.36, 0.3, 0.26), Basis.IDENTITY, C_METAL, [Color(0.30, 0.55, 0.85), Color(0.25, 0.62, 0.40), Color(0.85, 0.30, 0.25)][v % 3], 0.5)
	if v % 2 == 0:
		_clothesline(Vector3(x0 + 4.0, YI, hz + s * (hd * 0.5 + 1.2)), Vector3(x0 + 11.0, YI, hz + s * (hd * 0.5 + 1.2)), v)
	else:
		_birdhouse(Vector3(x1 - 1.4, YI, z_front + s * 1.6), v)
	# огород за домом: грядки с бортиками
	var gz0 := hz + s * (hd * 0.5 + 2.5)
	for k in 3:
		var bx := x0 + 2.0 + k * 4.2
		var za := gz0
		var zb := gz0 + s * 7.0
		_at(Vector3(bx, YI, za))
		_rect(bx, minf(za, zb), bx + 3.0, maxf(za, zb), YI + 0.18, C_CABBAGE if (k + v) % 2 == 0 else C_SOIL, WHITE, 3.0)
		_box(Vector3(bx + 1.5, YI + 0.09, (za + zb) * 0.5), Vector3(3.2, 0.18, 7.2), Basis.IDENTITY, C_WOOD, WOOD.darkened(0.1), 1.0, C_SOIL, WHITE)
	# сарай в дальнем углу
	var shx := x1 - 3.5
	var shz := z_back - s * 3.2
	_shed(Vector3(shx, YI, shz), 0.0 if s > 0 else PI, v)
	_mark(shx - 3, shz - 3, shx + 3, shz + 3)
	# яблони
	_tree(Vector3(x0 + 3.2, YI, z_front + s * 3.5), 1, 0.85)
	_tree(Vector3(x1 - 4.0, YI, gz0 + s * 4.0), 1, 0.9 + (v % 3) * 0.1)
	# колодец или теплица
	if v % 3 == 0:
		_well(Vector3(x0 + 15.0, YI, gz0 + s * 9.0))
	elif v % 3 == 1:
		_greenhouse(Vector3(x0 + 7.5, YI, gz0 + s * 10.5))
	else:
		_woodpile(Vector3(x1 - 2.0, YI, hz), Basis(Vector3.UP, PI / 2))

## Бельевая верёвка между двумя столбиками, на ней — разноцветное бельё
func _clothesline(a: Vector3, b: Vector3, v: int) -> void:
	_at((a + b) * 0.5)
	for p: Vector3 in [a, b]:
		_box(p + Vector3(0, 1.0, 0), Vector3(0.1, 2.0, 0.1), Basis.IDENTITY, C_WOOD, WOOD.darkened(0.15), 1.0)
		_box(p + Vector3(0, 1.95, 0), Vector3(0.1, 0.08, 0.7), Basis.IDENTITY, C_WOOD, WOOD.darkened(0.15), 1.0)
	_beam(a + Vector3(0, 1.93, 0), b + Vector3(0, 1.93, 0), 0.025, C_WHITE, TRIM)
	var cols := [Color(0.95, 0.35, 0.35), Color(0.98, 0.98, 0.95), Color(0.40, 0.65, 0.95), Color(0.98, 0.82, 0.30), Color(0.60, 0.85, 0.55)]
	var L := a.distance_to(b)
	var dir := (b - a) / L
	var t := 0.6
	var k := v
	while t < L - 0.8:
		var w := 0.5 + float(k % 3) * 0.2
		var h := 0.5 + float(k % 2) * 0.35
		var col: Color = cols[k % cols.size()]
		var mid := a + dir * (t + w * 0.5) + Vector3(0, 1.92 - h * 0.5, 0)
		_box(mid, Vector3(w, h, 0.03), Basis(Vector3.UP, -atan2(dir.z, dir.x)), C_WHITE, col)
		t += w + 0.25
		k += 1

## Скворечник на шесте
func _birdhouse(p: Vector3, v: int) -> void:
	_at(p)
	_cyl(p, 0.05, 0.05, 2.6, C_BARK, WHITE, 6)
	var c := p + Vector3(0, 2.75, 0)
	_box(c, Vector3(0.3, 0.38, 0.3), Basis.IDENTITY, C_PLANK_V, [Color(0.95, 0.8, 0.5), Color(0.5, 0.75, 0.95), Color(0.95, 0.55, 0.5)][v % 3], 0.6)
	_box(c + Vector3(0, 0.24, 0), Vector3(0.42, 0.06, 0.42), Basis.IDENTITY, C_ROOF, ROOFS[v % ROOFS.size()], 1.0)
	_cyl(c + Vector3(0, 0.02, 0.151), 0.05, 0.05, 0.01, C_WHITE, DARK, 8)

func _shed(c: Vector3, yaw: float, v: int) -> void:
	var b := Basis(Vector3.UP, yaw)
	_at(c)
	var w := 4.0; var d := 3.0; var h := 2.4
	_box(c + Vector3(0, h * 0.5, 0), Vector3(w, h, d), b, C_PLANK_V, Color(0.82, 0.62, 0.42), 1.2)
	_decal(c + b * Vector3(0, 0, d / 2 + 0.03) + Vector3(0, 1.05, 0), b.x, Vector3.UP, 1.4, 2.0, C_SHED_DOOR)
	# односкатная крыша
	_box(c + Vector3(0, h + 0.25, 0), Vector3(w + 0.6, 0.12, d + 0.8), b, C_ROOF, ROOFS[(v + 2) % ROOFS.size()], 1.4)
	_solid(c + Vector3(0, h * 0.5, 0), Vector3(w, h, d), yaw)

func _well(c: Vector3) -> void:
	_at(c)
	_cyl(c, 0.9, 0.9, 0.9, C_LOGS, Color(0.95, 0.85, 0.7), 10, 1.2, true, C_WATER, Color(0.6, 0.7, 0.9))
	for s: float in [-1.0, 1.0]:
		_box(c + Vector3(s * 0.85, 1.2, 0), Vector3(0.14, 2.4, 0.14), Basis.IDENTITY, C_WOOD, WOOD)
	_beam(c + Vector3(-1.0, 1.9, 0), c + Vector3(1.0, 1.9, 0), 0.16, C_BARK, WHITE)
	for s: float in [-1.0, 1.0]:
		_quad(c + Vector3(-1.1, 2.5, 0), c + Vector3(1.1, 2.5, 0), c + Vector3(1.1, 2.0, s * 0.9), c + Vector3(-1.1, 2.0, s * 0.9),
			Vector2(0, 0), Vector2(1.6, 0), Vector2(1.6, 0.7), Vector2(0, 0.7), C_SHINGLE, ROOFS[1])
	_cyl(c + Vector3(0.2, 1.45, 0.0), 0.18, 0.16, 0.3, C_WOOD, WOOD.darkened(0.2), 8)   # ведро
	_solid_cyl(c, 1.0, 1.2)

func _greenhouse(c: Vector3) -> void:
	_at(c)
	var L := 6.0
	var r := 1.6
	var seg := 6
	var glass := Color(0.75, 0.92, 1.0)
	for i in seg:
		var a0 := PI * i / seg
		var a1 := PI * (i + 1) / seg
		var p0 := Vector3(cos(a0) * r, sin(a0) * r, 0)
		var p1 := Vector3(cos(a1) * r, sin(a1) * r, 0)
		_quad(c + p0 + Vector3(0, 0, -L / 2), c + p1 + Vector3(0, 0, -L / 2), c + p1 + Vector3(0, 0, L / 2), c + p0 + Vector3(0, 0, L / 2),
			Vector2(0, 0), Vector2(0.5, 0), Vector2(0.5, 2), Vector2(0, 2), C_WHITE, glass)
	for k in 4:   # дуги каркаса
		var z := -L / 2 + k * L / 3
		for i in seg:
			var a0 := PI * i / seg
			var a1 := PI * (i + 1) / seg
			_beam(c + Vector3(cos(a0) * (r + 0.03), sin(a0) * (r + 0.03), z), c + Vector3(cos(a1) * (r + 0.03), sin(a1) * (r + 0.03), z), 0.07, C_WHITE, TRIM)
	_rect(c.x - r * 0.8, c.z - L / 2 + 0.2, c.x + r * 0.8, c.z + L / 2 - 0.2, YI + 0.05, C_CABBAGE, Color(0.9, 1.0, 0.9), 2.0)
	_solid(c + Vector3(0, 0.8, 0), Vector3(r * 2, 1.6, L))

func _woodpile(c: Vector3, b: Basis) -> void:
	_at(c)
	for row in 3:
		for k in 6 - row:
			var p := c + b * Vector3((k - (5 - row) * 0.5) * 0.34, 0, 0) + Vector3(0, 0.17 + row * 0.3, 0)
			var ax := b.z
			_beam(p - ax * 0.6, p + ax * 0.6, 0.3, C_BARK, WHITE)
	_solid(c + Vector3(0, 0.5, 0), Vector3(2.2, 1.0, 1.3))

# ======================================================================= деревья
## kind: 0 берёза, 1 яблоня, 2 ель, 3 липа (круглая)
func _tree(p: Vector3, kind: int, s := 1.0) -> void:
	_at(p)
	var g := Color(0.45, 0.74, 0.32)
	match kind:
		0:
			var h := 6.5 * s
			_cyl(p, 0.17 * s, 0.11 * s, h, C_BIRCH, WHITE, 7, 1.0, false)
			_blob(p + Vector3(0, h * 1.0, 0), Vector3(1.2, 1.6, 1.2) * s, C_LEAVES, Color(0.5, 0.78, 0.34))
			_blob(p + Vector3(0.55 * s, h * 0.78, 0.3 * s), Vector3(1.0, 1.2, 1.0) * s, C_LEAVES, Color(0.46, 0.74, 0.32))
			_blob(p + Vector3(-0.5 * s, h * 0.66, -0.35 * s), Vector3(0.9, 1.1, 0.9) * s, C_LEAVES, Color(0.52, 0.8, 0.36))
			_solid_cyl(p, 0.25 * s, h)
			_trees.append([p.x, p.z, 1.6 * s])
		1:
			var h := 1.7 * s
			_cyl(p, 0.2 * s, 0.15 * s, h, C_BARK, WHITE, 7, 1.0, false)
			_blob(p + Vector3(0, h + 1.0 * s, 0), Vector3(2.0, 1.5, 2.0) * s, C_APPLE, g)
			_blob(p + Vector3(0.7 * s, h + 0.6 * s, 0.4 * s), Vector3(1.3, 1.1, 1.3) * s, C_APPLE, g.darkened(0.05))
			_solid_cyl(p, 0.3 * s, h)
			_trees.append([p.x, p.z, 1.8 * s])
		2:
			var h := 1.2 * s
			_cyl(p, 0.25 * s, 0.2 * s, h, C_BARK, WHITE, 6, 1.0, false)
			var dark := Color(0.26, 0.52, 0.34)
			for k in 3:
				var r := (2.4 - k * 0.65) * s
				_cyl(p + Vector3(0, h + k * 1.7 * s, 0), r, 0.05, 2.6 * s, C_LEAVES, dark.lightened(k * 0.06), 8, 1.5, false)
			_solid_cyl(p, 0.35 * s, 3.0)
			_trees.append([p.x, p.z, 2.2 * s])
		_:
			var h := 2.6 * s
			_cyl(p, 0.3 * s, 0.22 * s, h, C_BARK, WHITE, 7, 1.0, false)
			_blob(p + Vector3(0, h + 1.8 * s, 0), Vector3(2.8, 2.4, 2.8) * s, C_LEAVES, Color(0.38, 0.68, 0.3))
			_blob(p + Vector3(1.2 * s, h + 1.0 * s, 0.6 * s), Vector3(1.8, 1.6, 1.8) * s, C_LEAVES, Color(0.4, 0.7, 0.32))
			_solid_cyl(p, 0.4 * s, h)
			_trees.append([p.x, p.z, 2.8 * s])

func _houses() -> void:
	var v := 0
	var west := [Bridge.X3 + 30.0, Bridge.X3 + 52.0, Bridge.X3 + 74.0, Bridge.X3 + 96.0]
	var east := [cross_x + 12.0, cross_x + 34.0, cross_x + 56.0, cross_x + 78.0]
	for xs: Array in [west, east]:
		for x0: float in xs:
			for s: float in [-1.0, 1.0]:
				var x1: float = x0 + 20.0
				if x1 > x_end - 4.0:
					continue
				_plot(x0, x1, bz + s * (Bridge.WALK + 1.2), s, v)
				v += 1

# ======================================================================= площадь: магазин, остановка
func _square() -> void:
	# магазин — на южной стороне у перекрёстка (к западу от поперечной улицы)
	var c := Vector3(cross_x - 15.0, YI, bz + Bridge.WALK + 8.5)
	_shop(c, PI)
	_mark(c.x - 9, c.z - 7, c.x + 9, c.z + 7)
	# остановка — на северной стороне
	var bs := Vector3(cross_x - 14.0, YI, bz - Bridge.WALK - 2.2)
	_bus_stop(bs)
	_mark(bs.x - 4, bs.z - 3, bs.x + 4, bs.z + 2)
	# липы на площади
	_tree(Vector3(cross_x - 22.0, YI, bz - Bridge.WALK - 4.0), 3, 0.9)
	_tree(Vector3(cross_x + 6.5, YI, bz - Bridge.WALK - 4.0), 3, 0.8)

func _shop(c: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	_at(c)
	var w := 13.0; var d := 9.0; var h := 4.2
	var col := Color(0.62, 0.84, 0.96)
	_box(c + Vector3(0, 0.25, 0), Vector3(w + 0.4, 0.5, d + 0.4), b, C_STONE, WHITE, 1.6)
	for i in 4:
		var corners := [Vector3(-w / 2, 0, d / 2), Vector3(w / 2, 0, d / 2), Vector3(w / 2, 0, -d / 2), Vector3(-w / 2, 0, -d / 2)]
		var p0: Vector3 = c + b * corners[i] + Vector3(0, 0.5, 0)
		var p1: Vector3 = c + b * corners[(i + 1) % 4] + Vector3(0, 0.5, 0)
		var dir := (p1 - p0).normalized()
		_plane(p0, p1, p1 + Vector3(0, h, 0), p0 + Vector3(0, h, 0), C_PLANK_H, col, 1.2, dir, Vector3.UP, p0 + Vector3(0, h, 0))
		_box(p0 + Vector3(0, h * 0.5, 0), Vector3(0.25, h, 0.25), b, C_WHITE, TRIM)
	# витрины и дверь (фасад — локальная +z)
	for s: float in [-1.0, 1.0]:
		_decal(c + b * Vector3(s * 3.6, 0, d / 2 + 0.04) + Vector3(0, 2.3, 0), b.x, Vector3.UP, 4.2, 2.6, C_SHOP_WIN)
	_decal(c + b * Vector3(0, 0, d / 2 + 0.04) + Vector3(0, 1.55, 0), b.x, Vector3.UP, 1.2, 2.1, C_DOOR2)
	# вывеска МАГАЗИН
	_box(c + b * Vector3(0, 0, d / 2 + 0.12) + Vector3(0, h + 0.1, 0), Vector3(7.0, 1.6, 0.2), b, C_WHITE, Color(0.25, 0.45, 0.8))
	_decal(c + b * Vector3(0, 0, d / 2 + 0.23) + Vector3(0, h + 0.1, 0), b.x, Vector3.UP, 6.6, 1.4, C_SIGN_SHOP)
	# плоская крыша с бортиком и козырёк над входом
	_box(c + Vector3(0, h + 0.55, 0), Vector3(w + 0.8, 0.2, d + 0.8), b, C_ROOF, Color(0.5, 0.52, 0.6), 1.4)
	_box(c + b * Vector3(0, 0, d / 2 + 1.0) + Vector3(0, 3.0, 0), Vector3(4.5, 0.15, 2.0), b, C_ROOF, ROOFS[1], 1.4)
	for s: float in [-1.0, 1.0]:
		_box(c + b * Vector3(s * 2.1, 0, d / 2 + 1.85) + Vector3(0, 1.5, 0), Vector3(0.12, 3.0, 0.12), b, C_WHITE, TRIM)
	# крыльцо со ступенями
	_box(c + b * Vector3(0, 0, d / 2 + 1.0) + Vector3(0, 0.25, 0), Vector3(4.5, 0.5, 2.0), b, C_STONE, WHITE, 1.2)
	_bench(c + b * Vector3(-5.0, 0, d / 2 + 1.2), b)
	_box(c + b * Vector3(5.2, 0, d / 2 + 1.0) + Vector3(0, 0.45, 0), Vector3(0.6, 0.9, 0.6), b, C_WHITE, Color(0.3, 0.6, 0.4))   # урна
	_solid(c + Vector3(0, h * 0.5 + 0.25, 0), Vector3(w + 0.4, h + 0.5, d + 0.4), yaw)

func _bus_stop(c: Vector3) -> void:
	_at(c)
	var b := Basis.IDENTITY
	var col := Color(0.45, 0.66, 0.9)
	_box(c + Vector3(0, 1.3, -1.0), Vector3(5.0, 2.6, 0.12), b, C_PLANK_V, col, 1.0)   # задняя стенка
	for s: float in [-1.0, 1.0]:
		_box(c + Vector3(s * 2.5, 1.3, -0.3), Vector3(0.12, 2.6, 1.5), b, C_PLANK_V, col, 1.0)
	_box(c + Vector3(0, 2.7, -0.2), Vector3(5.6, 0.16, 2.2), b, C_ROOF, ROOFS[1], 1.4)
	_bench(c + Vector3(0, 0, -0.55), b)
	# табличка «А ОСТАНОВКА»
	_box(c + Vector3(3.4, 1.4, 0.8), Vector3(0.1, 2.8, 0.1), b, C_WHITE, DARK)
	_box(c + Vector3(3.4, 2.9, 0.8), Vector3(0.9, 0.9, 0.06), b, C_WHITE, WHITE)
	_decal(c + Vector3(3.4, 2.9, 0.84), Vector3.RIGHT, Vector3.UP, 0.85, 0.85, C_SIGN_BUS)
	_decal(c + Vector3(3.4, 2.9, 0.76), Vector3.LEFT, Vector3.UP, 0.85, 0.85, C_SIGN_BUS)
	_solid(c + Vector3(0, 1.3, -1.0), Vector3(5.0, 2.6, 0.3))

# ======================================================================= ферма
func _farm() -> void:
	var fz1 := bz - Bridge.WALK - 34.0       # южный забор фермы (за огородами северных домов)
	var fz0 := fz1 - 86.0
	var fx0 := cross_x - 82.0
	var fx1 := cross_x + 112.0
	# подтянуть к острову
	while not (inside(fx0, fz0, 12.0) and inside(fx1, fz0, 12.0)):
		fz0 += 2.0
	_mark(fx0, fz0, fx1, fz1)
	# изгородь с воротами напротив поперечной улицы
	var gate := (cross_x - fx0) / (fx1 - fx0)
	_rails(Vector3(fx0, 0, fz1), Vector3(fx1, 0, fz1), gate, 9.0)
	_rails(Vector3(fx1, 0, fz1), Vector3(fx1, 0, fz0))
	_rails(Vector3(fx1, 0, fz0), Vector3(fx0, 0, fz0))
	_rails(Vector3(fx0, 0, fz0), Vector3(fx0, 0, fz1))
	# арка «ФЕРМА» над воротами
	var g := Vector3(cross_x, YI, fz1)
	_at(g)
	for s: float in [-1.0, 1.0]:
		_cyl(g + Vector3(s * 4.8, 0, 0), 0.25, 0.22, 5.4, C_BARK, WHITE, 8)
		_solid_cyl(g + Vector3(s * 4.8, 0, 0), 0.3, 5.4)
	_beam(g + Vector3(-5.2, 5.2, 0), g + Vector3(5.2, 5.2, 0), 0.3, C_BARK, WHITE)
	_box(g + Vector3(0, 4.3, 0.02), Vector3(6.4, 1.6, 0.16), Basis.IDENTITY, C_WOOD, WOOD)
	_decal(g + Vector3(0, 4.3, 0.12), Vector3.RIGHT, Vector3.UP, 6.0, 1.4, C_SIGN_FARM)
	_decal(g + Vector3(0, 4.3, -0.08), Vector3.LEFT, Vector3.UP, 6.0, 1.4, C_SIGN_FARM)
	# дорога от поперечной улицы к воротам и грунтовка внутри
	_road_z(fz1, bz - 36.0, cross_x, 3.5, C_DIRT_ROAD, false)
	var yard_z0 := fz0 + 44.0
	_yard_z = yard_z0
	_road_z(yard_z0, fz1, cross_x, 3.2, C_DIRT_ROAD, false)
	# двор (утоптанная земля)
	_rect(cross_x - 30.0, yard_z0 - 6.0, cross_x + 52.0, yard_z0 + 22.0, YI + 0.025, C_DIRT, Color(1, 0.97, 0.94), 6.0)
	# амбар: ворота к двору (+z)
	var barn := Vector3(cross_x + 22.0, YI, yard_z0 - 22.0)
	_barn(barn, 18.0, 26.0)
	# силосы рядом
	for k in 2:
		_silo(Vector3(barn.x + 15.5, YI, barn.z - 7.0 + k * 9.0), 3.3, 15.0 - k * 2.0)
	# фермерский дом (2 этажа, веранда) — западнее двора, фасадом на восток
	_farmhouse(Vector3(cross_x - 22.0, YI, yard_z0 + 12.0), PI / 2)
	# курятник
	_coop(Vector3(cross_x - 8.0, YI, yard_z0 - 18.0))
	# пастбище с коровами — запад
	var px0 := fx0 + 3.0
	var px1 := cross_x - 36.0
	var pz0 := fz0 + 3.0
	var pz1 := fz0 + 40.0
	_rails(Vector3(px1, 0, pz0), Vector3(px1, 0, pz1), 0.5, 4.0)
	_rails(Vector3(px0, 0, pz1), Vector3(px1, 0, pz1))
	_rect(px0, pz0, px1, pz1, YI + 0.01, C_GRASS, Color(0.95, 1.0, 0.9), 5.0)
	for k in 6:
		_cow(Vector3(_rng.randf_range(px0 + 5, px1 - 5), YI, _rng.randf_range(pz0 + 5, pz1 - 5)), _rng.randf() * TAU, k)
	_trough(Vector3(px1 - 4.0, YI, pz1 - 4.0))
	_windpump(Vector3(px1 - 4.0, YI, pz1 - 11.0))
	# загон с овцами — восток
	var sx0 := cross_x + 64.0
	var sx1 := fx1 - 3.0
	var sz0 := yard_z0 - 4.0
	var sz1 := fz1 - 3.0
	_rails(Vector3(sx0, 0, sz0), Vector3(sx1, 0, sz0))
	_rails(Vector3(sx0, 0, sz0), Vector3(sx0, 0, sz1), 0.5, 4.0)
	_rails(Vector3(sx0, 0, sz1), Vector3(sx1, 0, sz1))
	for k in 7:
		_sheep(Vector3(_rng.randf_range(sx0 + 4, sx1 - 4), YI, _rng.randf_range(sz0 + 4, sz1 - 4)), _rng.randf() * TAU)
	_shed(Vector3(sx1 - 4.0, YI, sz0 + 4.0), PI, 3)
	# пшеничное поле с пугалом — северо-восток
	var wx0 := cross_x + 64.0
	var wx1 := fx1 - 3.0
	var wz0 := fz0 + 3.0
	var wz1 := yard_z0 - 10.0
	_field(wx0, wz0, wx1, wz1)
	_scarecrow(Vector3((wx0 + wx1) * 0.5, YI, (wz0 + wz1) * 0.5))
	# огород у фермерского дома
	for k in 4:
		var x0 := fx0 + 4.0 + k * 5.0
		_rect(x0, yard_z0 + 2.0, x0 + 3.6, fz1 - 4.0, YI + 0.15, C_CABBAGE if k % 2 == 0 else C_SOIL, WHITE, 3.0)
		_box(Vector3(x0 + 1.8, YI + 0.07, (yard_z0 + 2.0 + fz1 - 4.0) * 0.5), Vector3(3.8, 0.14, fz1 - 6.0 - yard_z0 + 0.2), Basis.IDENTITY, C_WOOD, WOOD.darkened(0.1), 1.0, C_SOIL, WHITE)
	# сено: рулоны и стог из тюков
	for k in 5:
		_bale_round(Vector3(barn.x - 14.0 + (k % 3) * 2.6, YI, barn.z + 16.0 + (k / 3) * 2.8), PI / 2)
	_bale_stack(Vector3(barn.x + 20.0, YI, yard_z0 + 6.0))
	# трактор с прицепом
	_tractor(Vector3(cross_x + 10.0, YI, yard_z0 + 10.0), PI * 0.85)
	# деревья вдоль изгороди
	var x := fx0 + 6.0
	while x < fx1 - 6.0:
		if absf(x - cross_x) > 12.0:
			_tree(Vector3(x, YI, fz1 + 3.5), 0 if int(x) % 3 else 3, 0.9)
		x += 17.0

func _barn(c: Vector3, w: float, d: float) -> void:
	_at(c)
	var red := Color(0.86, 0.26, 0.22)
	var wh := 6.0
	var b := Basis.IDENTITY
	# фундамент
	_box(c + Vector3(0, 0.2, 0), Vector3(w + 0.4, 0.4, d + 0.4), b, C_STONE, WHITE, 1.6)
	# стены
	var corners := [Vector3(-w / 2, 0, d / 2), Vector3(w / 2, 0, d / 2), Vector3(w / 2, 0, -d / 2), Vector3(-w / 2, 0, -d / 2)]
	for i in 4:
		var p0: Vector3 = c + corners[i] + Vector3(0, 0.4, 0)
		var p1: Vector3 = c + corners[(i + 1) % 4] + Vector3(0, 0.4, 0)
		var dir := (p1 - p0).normalized()
		_plane(p0, p1, p1 + Vector3(0, wh - 0.4, 0), p0 + Vector3(0, wh - 0.4, 0), C_PLANK_V, red, 1.6, dir, Vector3.UP, p0)
		_box(p0 + Vector3(0, wh * 0.5, 0), Vector3(0.35, wh, 0.35), b, C_WHITE, TRIM)
	# пояс по верху стен
	for s: float in [-1.0, 1.0]:
		_box(c + Vector3(s * w / 2, wh, 0), Vector3(0.3, 0.3, d + 0.3), b, C_WHITE, TRIM)
		_box(c + Vector3(0, wh, s * d / 2), Vector3(w + 0.3, 0.3, 0.3), b, C_WHITE, TRIM)
	# ломаная (мансардная) крыша, конёк вдоль z
	var prof := [Vector2(-w / 2 - 0.6, wh - 0.4), Vector2(-w * 0.3, wh + 3.8), Vector2(0, wh + 6.0), Vector2(w * 0.3, wh + 3.8), Vector2(w / 2 + 0.6, wh - 0.4)]
	var roof := Color(0.42, 0.46, 0.56)
	var hl := d / 2 + 0.7
	var acc := 0.0
	for k in prof.size() - 1:
		var p: Vector2 = prof[k]
		var q: Vector2 = prof[k + 1]
		var L := (q - p).length()
		var a0 := c + Vector3(p.x, p.y, -hl); var a1 := c + Vector3(p.x, p.y, hl)
		var b0 := c + Vector3(q.x, q.y, -hl); var b1 := c + Vector3(q.x, q.y, hl)
		_quad(a0, a1, b1, b0, Vector2(-hl, acc) / 1.6, Vector2(hl, acc) / 1.6, Vector2(hl, acc - L) / 1.6, Vector2(-hl, acc - L) / 1.6, C_ROOF, roof)
		acc -= L
		# белая окантовка торцов крыши
		for s: float in [-1.0, 1.0]:
			_beam(c + Vector3(p.x, p.y + 0.05, s * (hl + 0.05)), c + Vector3(q.x, q.y + 0.05, s * (hl + 0.05)), 0.28, C_WHITE, TRIM)
	# фронтоны (красные доски) — веер
	for s: float in [-1.0, 1.0]:
		var zc := c.z + s * d / 2
		var cen := Vector3(c.x, c.y + wh + 2.0, zc)
		var inner := [Vector2(-w / 2, wh), Vector2(-w * 0.3, wh + 3.8 - 0.2), Vector2(0, wh + 5.8), Vector2(w * 0.3, wh + 3.6), Vector2(w / 2, wh)]
		for k in inner.size() - 1:
			var p: Vector2 = inner[k]
			var q: Vector2 = inner[k + 1]
			var pa := Vector3(c.x + p.x, c.y + p.y, zc); var pb := Vector3(c.x + q.x, c.y + q.y, zc)
			_tri(cen, pa, pb, Vector2(cen.x, -cen.y) / 1.6, Vector2(pa.x, -pa.y) / 1.6, Vector2(pb.x, -pb.y) / 1.6, C_PLANK_V, red)
	# ворота (к двору, +z), сеновал над ними, балка для подъёма сена
	var f := c.z + d / 2 + 0.05
	_decal(Vector3(c.x, c.y + 2.6, f), Vector3.RIGHT, Vector3.UP, 6.0, 4.8, C_BARN_DOOR)
	_decal(Vector3(c.x, c.y + wh + 1.7, f), Vector3.RIGHT, Vector3.UP, 2.6, 2.4, C_HAYLOFT)
	_box(Vector3(c.x, c.y + wh + 3.6, f + 1.0), Vector3(0.3, 0.3, 2.4), b, C_WOOD, WOOD.darkened(0.2))
	_cyl(Vector3(c.x, c.y + wh + 2.4, f + 2.0), 0.15, 0.15, 1.1, C_WHITE, DARK, 6)
	# фонари над воротами
	for s: float in [-1.0, 1.0]:
		_box(Vector3(c.x + s * 3.6, c.y + 5.0, f + 0.25), Vector3(0.35, 0.45, 0.35), b, C_WHITE, GLOW)
	# задние ворота поменьше
	_decal(Vector3(c.x, c.y + 2.2, c.z - d / 2 - 0.05), Vector3.LEFT, Vector3.UP, 4.0, 4.0, C_BARN_DOOR)
	# окна по бокам
	for s: float in [-1.0, 1.0]:
		for k in 4:
			var z := c.z - d * 0.36 + k * d * 0.24
			var p := Vector3(c.x + s * (w / 2 + 0.05), c.y + 3.6, z)
			_box(p, Vector3(0.12, 1.3, 1.3), b, C_WHITE, TRIM)
			_decal(p + Vector3(s * 0.07, 0, 0), Vector3(0, 0, -s), Vector3.UP, 1.0, 1.0, C_WHITE, Color(0.45, 0.65, 0.9))
			_beam(p + Vector3(s * 0.08, -0.5, -0.5), p + Vector3(s * 0.08, 0.5, 0.5), 0.1, C_WHITE, TRIM)
	# башенка на коньке с флюгером-петушком
	var cup := c + Vector3(0, wh + 6.0, 0)
	_box(cup + Vector3(0, 0.8, 0), Vector3(2.2, 1.6, 2.2), b, C_PLANK_V, TRIM, 1.0)
	for s: float in [-1.0, 1.0]:
		_decal(cup + Vector3(0, 0.8, s * 1.12), Vector3.RIGHT, Vector3.UP, 1.4, 1.1, C_WHITE, DARK)
	_cyl(cup + Vector3(0, 1.6, 0), 1.75, 0.05, 1.5, C_ROOF, roof, 4, 1.4, false)
	_box(cup + Vector3(0, 3.6, 0), Vector3(0.06, 1.6, 0.06), b, C_WHITE, DARK)
	_box(cup + Vector3(0, 4.0, 0), Vector3(0.9, 0.08, 0.06), b, C_WHITE, DARK)
	_box(cup + Vector3(0.1, 4.35, 0), Vector3(0.6, 0.4, 0.05), b, C_WHITE, Color(0.2, 0.2, 0.24))   # петушок
	_box(cup + Vector3(0.35, 4.62, 0), Vector3(0.18, 0.25, 0.05), b, C_WHITE, Color(0.2, 0.2, 0.24))
	_solid(c + Vector3(0, (wh + 3.0) * 0.5, 0), Vector3(w + 0.6, wh + 3.0, d + 0.6))

func _silo(c: Vector3, r: float, h: float) -> void:
	_at(c)
	var col := Color(0.82, 0.86, 0.92)
	_cyl(c, r + 0.2, r + 0.2, 0.5, C_STONE, WHITE, 16, 1.6)
	_cyl(c + Vector3(0, 0.5, 0), r, r, h, C_SILO, col, 18, 2.0, false)
	for k in 4:   # обручи
		_cyl(c + Vector3(0, 2.0 + k * h / 4.0, 0), r + 0.06, r + 0.06, 0.25, C_WHITE, col.darkened(0.25), 18, 1.0, false)
	# купол
	_blob(c + Vector3(0, h + 0.5, 0), Vector3(r, r * 0.65, r), C_ROOF, Color(0.86, 0.3, 0.26), 1.4)
	# лестница
	var lx := c + Vector3(-r - 0.25, 0, 0)
	for s: float in [-1.0, 1.0]:
		_box(lx + Vector3(0, (h + 0.5) * 0.5, s * 0.3), Vector3(0.08, h + 0.5, 0.08), Basis.IDENTITY, C_WHITE, DARK)
	var y := 0.8
	while y < h:
		_box(lx + Vector3(0, y, 0), Vector3(0.06, 0.06, 0.6), Basis.IDENTITY, C_WHITE, DARK)
		y += 0.45
	_solid_cyl(c, r + 0.2, h + 1.0)
	_mark(c.x - r - 1, c.z - r - 1, c.x + r + 1, c.z + r + 1)

func _farmhouse(c: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	_at(c)
	var w := 11.0; var d := 9.0; var fh := 0.6; var fl := 3.0
	var col := Color(0.99, 0.92, 0.66)
	_box(c + Vector3(0, fh * 0.5, 0), Vector3(w + 0.3, fh, d + 0.3), b, C_STONE, WHITE, 1.6)
	var corners := [Vector3(-w / 2, 0, d / 2), Vector3(w / 2, 0, d / 2), Vector3(w / 2, 0, -d / 2), Vector3(-w / 2, 0, -d / 2)]
	for i in 4:
		var p0: Vector3 = c + b * corners[i] + Vector3(0, fh, 0)
		var p1: Vector3 = c + b * corners[(i + 1) % 4] + Vector3(0, fh, 0)
		var dir := (p1 - p0).normalized()
		_plane(p0, p1, p1 + Vector3(0, fl, 0), p0 + Vector3(0, fl, 0), C_LOGS, Color(0.98, 0.86, 0.7), 1.2, dir, Vector3.UP, p0 + Vector3(0, fl, 0))
		_plane(p0 + Vector3(0, fl, 0), p1 + Vector3(0, fl, 0), p1 + Vector3(0, fl * 2, 0), p0 + Vector3(0, fl * 2, 0), C_PLANK_H, col, 1.2, dir, Vector3.UP, p0 + Vector3(0, fl * 2, 0))
		_box(p0 + Vector3(0, fl, 0), Vector3(0.24, fl * 2, 0.24), b, C_WHITE, TRIM)
	# пояс между этажами
	_box(c + Vector3(0, fh + fl, 0), Vector3(w + 0.2, 0.2, d + 0.2), b, C_WHITE, TRIM)
	# окна: 2 этажа
	for fl_i in 2:
		var y := fh + fl * fl_i + 1.7
		for k in 4:
			var x := -w * 0.36 + k * w * 0.24
			if fl_i == 0 and k == 1:
				continue   # дверь
			_decal(c + b * Vector3(x, 0, d / 2 + 0.04) + Vector3(0, y, 0), b.x, Vector3.UP, 1.25, 1.65, C_WIN if fl_i == 0 else C_WIN_GREEN)
			_decal(c + b * Vector3(x, 0, -d / 2 - 0.04) + Vector3(0, y, 0), -b.x, Vector3.UP, 1.25, 1.65, C_WIN)
		for k in 2:
			var z := -d * 0.22 + k * d * 0.44
			_decal(c + b * Vector3(w / 2 + 0.04, 0, z) + Vector3(0, y, 0), -b.z, Vector3.UP, 1.25, 1.65, C_WIN_LIT if fl_i == 1 and k == 0 else C_WIN)
			_decal(c + b * Vector3(-w / 2 - 0.04, 0, z) + Vector3(0, y, 0), b.z, Vector3.UP, 1.25, 1.65, C_WIN)
	var dx := -w * 0.36 + w * 0.24
	_decal(c + b * Vector3(dx, 0, d / 2 + 0.05) + Vector3(0, fh + 1.05, 0), b.x, Vector3.UP, 1.1, 2.1, C_DOOR2)
	# веранда вдоль фасада: пол, столбы, перила, навес
	var vc := c + b * Vector3(0, 0, d / 2 + 1.4)
	_box(vc + Vector3(0, fh * 0.5, 0), Vector3(w, fh, 2.8), b, C_WOOD, WOOD, 1.0)
	_box(vc + Vector3(0, fh + 2.7, 0), Vector3(w + 0.4, 0.14, 3.2), b, C_ROOF, ROOFS[0], 1.4)
	for k in 5:
		var x := -w / 2 + 0.2 + k * (w - 0.4) / 4.0
		_box(vc + b * Vector3(x, 0, 1.25) + Vector3(0, fh + 1.35, 0), Vector3(0.16, 2.7, 0.16), b, C_WHITE, TRIM)
	for s: float in [-1.0, 1.0]:
		var xa := (dx - 1.2) if s < 0 else (dx + 1.2)
		var xb := -w / 2 + 0.2 if s < 0 else w / 2 - 0.2
		_beam(vc + b * Vector3(xa, 0, 1.25) + Vector3(0, fh + 0.9, 0), vc + b * Vector3(xb, 0, 1.25) + Vector3(0, fh + 0.9, 0), 0.1, C_WHITE, TRIM)
		var t := 0.0
		var L := absf(xb - xa)
		while t < L:
			var x := xa + signf(xb - xa) * t
			_box(vc + b * Vector3(x, 0, 1.25) + Vector3(0, fh + 0.45, 0), Vector3(0.06, 0.9, 0.06), b, C_WHITE, TRIM)
			t += 0.3
	for k in 2:   # ступени
		var sh := fh * (k + 1) / 3.0
		_box(vc + b * Vector3(dx, 0, 1.55 + (1 - k) * 0.3) + Vector3(0, sh * 0.5, 0), Vector3(1.8, sh, 0.3), b, C_WOOD, WOOD.darkened(0.08))
	_gable(c + Vector3(0, fh + fl * 2, 0), w, d, 3.0, b, ROOFS[1], col, false, false)
	_box(c + b * Vector3(w * 0.25, 0, 0) + Vector3(0, fh + fl * 2 + 2.6, 0), Vector3(0.7, 2.0, 0.7), b, C_BRICK, WHITE)
	_solid(c + Vector3(0, (fh + fl * 2) * 0.5, 0), Vector3(w + 0.4, fh + fl * 2, d + 0.4), yaw)
	_solid(vc + Vector3(0, fh * 0.5, 0), Vector3(w, fh, 2.8), yaw)
	_mark(c.x - 8, c.z - 8, c.x + 8, c.z + 8)

func _coop(c: Vector3) -> void:
	_at(c)
	var b := Basis.IDENTITY
	# домик на ножках
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(c + Vector3(sx * 1.6, 0.4, sz * 1.1), Vector3(0.15, 0.8, 0.15), b, C_WOOD, WOOD.darkened(0.2))
	_box(c + Vector3(0, 1.6, 0), Vector3(3.6, 1.6, 2.6), b, C_PLANK_V, Color(0.98, 0.9, 0.6), 1.0)
	_gable(c + Vector3(0, 2.4, 0), 3.6, 2.6, 1.2, b, ROOFS[1], Color(0.98, 0.9, 0.6), true, false)
	_decal(c + Vector3(1.0, 1.5, 1.33), Vector3.RIGHT, Vector3.UP, 0.6, 0.7, C_WHITE, DARK)
	# трапик
	_beam(c + Vector3(1.0, 0.8, 1.35), c + Vector3(1.0, 0.0, 3.0), 0.5, C_WOOD, WOOD)
	_solid(c + Vector3(0, 1.2, 0), Vector3(3.8, 2.4, 2.8))
	# выгул: низкая сетка-штакетник
	var r0 := Vector3(c.x - 4.0, 0, c.z + 1.5)
	var r1 := Vector3(c.x + 4.0, 0, c.z + 7.0)
	_picket(Vector3(r0.x, 0, r0.z), Vector3(r0.x, 0, r1.z), TRIM)
	_picket(Vector3(r0.x, 0, r1.z), Vector3(r1.x, 0, r1.z), TRIM, 0.5, 1.2)
	_picket(Vector3(r1.x, 0, r1.z), Vector3(r1.x, 0, r0.z), TRIM)
	_mark(c.x - 4.5, c.z - 2, c.x + 4.5, c.z + 7.5)
	# курочки
	for k in 6:
		var p := Vector3(_rng.randf_range(r0.x + 0.6, r1.x - 0.6), YI, _rng.randf_range(r0.z + 0.6, r1.z - 0.6))
		var yaw := _rng.randf() * TAU
		var bb := Basis(Vector3.UP, yaw)
		var col := WHITE if k % 3 else Color(0.85, 0.55, 0.3)
		_box(p + Vector3(0, 0.3, 0), Vector3(0.28, 0.26, 0.4), bb, C_WHITE, col)
		_box(p + bb * Vector3(0, 0, 0.22) + Vector3(0, 0.5, 0), Vector3(0.16, 0.2, 0.16), bb, C_WHITE, col)
		_box(p + bb * Vector3(0, 0, 0.24) + Vector3(0, 0.63, 0), Vector3(0.05, 0.08, 0.12), bb, C_WHITE, Color(0.9, 0.2, 0.2))
		_box(p + bb * Vector3(0, 0, 0.33) + Vector3(0, 0.5, 0), Vector3(0.06, 0.05, 0.08), bb, C_WHITE, Color(0.98, 0.75, 0.2))
		_box(p + bb * Vector3(0, 0, -0.22) + Vector3(0, 0.42, 0), Vector3(0.2, 0.2, 0.1), bb, C_WHITE, col)
		for s: float in [-1.0, 1.0]:
			_box(p + bb * Vector3(s * 0.07, 0, 0) + Vector3(0, 0.09, 0), Vector3(0.03, 0.18, 0.03), bb, C_WHITE, Color(0.98, 0.75, 0.2))

func _cow(p: Vector3, yaw: float, k: int) -> void:
	_at(p)
	var b := Basis(Vector3.UP, yaw)
	var body := p + Vector3(0, 1.15, 0)
	var brown := k % 3 == 2
	var hide := Color(0.85, 0.6, 0.42) if brown else WHITE
	_box(body, Vector3(1.0, 0.95, 2.0), b, C_COW, hide, 1.2)
	_box(body + b * Vector3(0, 0.15, 1.2), Vector3(0.55, 0.6, 0.7), b, C_COW, hide, 0.8)
	_box(body + b * Vector3(0, -0.02, 1.58), Vector3(0.5, 0.32, 0.12), b, C_WHITE, Color(0.98, 0.7, 0.72))   # нос
	for s: float in [-1.0, 1.0]:
		_box(body + b * Vector3(s * 0.3, 0.42, 1.18), Vector3(0.1, 0.18, 0.08), b, C_WHITE, Color(0.98, 0.95, 0.85))   # рожки
		_box(body + b * Vector3(s * 0.38, 0.3, 1.1), Vector3(0.22, 0.1, 0.14), b, C_WHITE, hide.darkened(0.1))       # уши
		_box(body + b * Vector3(s * 0.15, 0.25, 1.56), Vector3(0.08, 0.08, 0.03), b, C_WHITE, INK)                   # глаза
		for f: float in [-1.0, 1.0]:
			_box(p + b * Vector3(s * 0.33, 0, f * 0.72) + Vector3(0, 0.36, 0), Vector3(0.18, 0.72, 0.18), b, C_COW, hide, 1.0)
			_box(p + b * Vector3(s * 0.33, 0, f * 0.72) + Vector3(0, 0.06, 0), Vector3(0.2, 0.12, 0.2), b, C_WHITE, INK)
	_box(body + b * Vector3(0, -0.5, -0.4), Vector3(0.36, 0.18, 0.36), b, C_WHITE, Color(0.98, 0.7, 0.72))   # вымя
	_beam(body + b * Vector3(0, 0.35, -1.0), body + b * Vector3(0, -0.4, -1.15), 0.06, C_WHITE, hide.darkened(0.2))
	_solid(body + Vector3(0, -0.3, 0), Vector3(1.0, 1.6, 2.6), yaw)

func _sheep(p: Vector3, yaw: float) -> void:
	_at(p)
	var b := Basis(Vector3.UP, yaw)
	var body := p + Vector3(0, 0.75, 0)
	_blob(body, Vector3(0.55, 0.45, 0.75), C_WOOL, WHITE, 0.8)
	var head := body + b * Vector3(0, 0.15, 0.75)
	_box(head, Vector3(0.3, 0.34, 0.4), b, C_WHITE, Color(0.25, 0.22, 0.26))
	_blob(head + Vector3(0, 0.2, 0), Vector3(0.2, 0.12, 0.2), C_WOOL, WHITE, 0.8)
	for s: float in [-1.0, 1.0]:
		_box(head + b * Vector3(s * 0.22, 0.06, -0.05), Vector3(0.18, 0.08, 0.1), b, C_WHITE, Color(0.25, 0.22, 0.26))
		for f: float in [-1.0, 1.0]:
			_box(p + b * Vector3(s * 0.22, 0, f * 0.4) + Vector3(0, 0.22, 0), Vector3(0.1, 0.44, 0.1), b, C_WHITE, Color(0.25, 0.22, 0.26))
	_solid(body, Vector3(1.0, 1.0, 1.6), yaw)

func _trough(p: Vector3) -> void:
	_at(p)
	_box(p + Vector3(0, 0.35, 0), Vector3(2.6, 0.7, 0.9), Basis.IDENTITY, C_WOOD, WOOD, 1.0, C_WATER, WHITE)
	_solid(p + Vector3(0, 0.35, 0), Vector3(2.6, 0.7, 0.9))

func _windpump(p: Vector3) -> void:
	_at(p)
	var h := 10.0
	var top := p + Vector3(0, h, 0)
	var col := Color(0.78, 0.8, 0.86)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_beam(p + Vector3(sx * 1.6, 0, sz * 1.6), top + Vector3(sx * 0.35, 0, sz * 0.35), 0.14, C_WHITE, col)
	for k in 4:   # раскосы
		var y0 := k * h / 4.0
		var y1 := (k + 1) * h / 4.0
		var w0 := 1.6 - (1.25 * y0 / h)
		var w1 := 1.6 - (1.25 * y1 / h)
		for s: float in [-1.0, 1.0]:
			_beam(p + Vector3(-w0, y0, s * w0), p + Vector3(w1, y1, s * w1), 0.08, C_WHITE, col)
			_beam(p + Vector3(s * w0, y0, -w0), p + Vector3(s * w1, y1, w1), 0.08, C_WHITE, col)
	_box(top + Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 1.4), Basis.IDENTITY, C_WHITE, col.darkened(0.15))
	# колесо с лопастями (смотрит на юг)
	var hub := top + Vector3(0, 0.35, 0.9)
	for k in 12:
		var a := TAU * k / 12.0
		var dir := Vector3(cos(a), sin(a), 0)
		_quad(hub + dir * 0.4, hub + dir * 2.3 + dir.cross(Vector3(0, 0, 1)) * 0.35, hub + dir * 2.3 - dir.cross(Vector3(0, 0, 1)) * 0.05, hub + dir * 0.4 - dir.cross(Vector3(0, 0, 1)) * 0.1,
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.3), Vector2(0, 0.3), C_WHITE, Color(0.95, 0.95, 0.95) if k % 2 else Color(0.9, 0.3, 0.26))
	_box(top + Vector3(0, 0.35, -1.6), Vector3(0.05, 1.2, 1.6), Basis.IDENTITY, C_WHITE, Color(0.9, 0.3, 0.26))   # хвост
	_solid(p + Vector3(0, h * 0.5, 0), Vector3(2.6, h, 2.6))

func _field(x0: float, z0: float, x1: float, z1: float) -> void:
	_at(Vector3((x0 + x1) * 0.5, YI, (z0 + z1) * 0.5))
	# колосья: низкая «шуба» — две плоскости и верх
	var y := YI + 0.9
	_rect(x0, z0, x1, z1, y, C_WHEAT, WHITE, 3.0)
	for s: int in [0, 1]:
		var z := z0 if s == 0 else z1
		_plane(Vector3(x0, YI, z), Vector3(x1, YI, z), Vector3(x1, y, z), Vector3(x0, y, z), C_WHEAT, WHITE.darkened(0.08), 3.0, Vector3.RIGHT, Vector3.UP, Vector3(x0, y, z))
		var x := x0 if s == 0 else x1
		_plane(Vector3(x, YI, z0), Vector3(x, YI, z1), Vector3(x, y, z1), Vector3(x, y, z0), C_WHEAT, WHITE.darkened(0.08), 3.0, Vector3.BACK, Vector3.UP, Vector3(x, y, z0))

func _scarecrow(p: Vector3) -> void:
	_at(p)
	var b := Basis.IDENTITY
	_box(p + Vector3(0, 1.6, 0), Vector3(0.12, 3.2, 0.12), b, C_WOOD, WOOD)
	_box(p + Vector3(0, 2.4, 0), Vector3(2.2, 0.12, 0.12), b, C_WOOD, WOOD)
	_box(p + Vector3(0, 2.2, 0), Vector3(0.9, 1.0, 0.4), b, C_PLANK_V, Color(0.4, 0.6, 0.9))   # рубаха
	_blob(p + Vector3(0, 3.0, 0), Vector3(0.32, 0.36, 0.32), C_STRAW, WHITE, 0.8)
	_cyl(p + Vector3(0, 3.25, 0), 0.6, 0.6, 0.06, C_STRAW, Color(0.9, 0.8, 0.5), 10)
	_cyl(p + Vector3(0, 3.3, 0), 0.3, 0.25, 0.35, C_STRAW, Color(0.9, 0.8, 0.5), 10)
	for s: float in [-1.0, 1.0]:
		_blob(p + Vector3(s * 1.15, 2.4, 0), Vector3(0.18, 0.14, 0.14), C_STRAW, WHITE, 0.8)

func _bale_round(p: Vector3, yaw: float) -> void:
	_at(p)
	var b := Basis(Vector3.UP, yaw)
	var r := 0.75
	var L := 1.3
	var seg := 12
	var ax := b.z
	var up := Vector3.UP
	var side := ax.cross(up).normalized()
	var c := p + Vector3(0, r, 0)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := side * cos(a0) + up * sin(a0)
		var d1 := side * cos(a1) + up * sin(a1)
		_quad(c + d0 * r - ax * L / 2, c + d1 * r - ax * L / 2, c + d1 * r + ax * L / 2, c + d0 * r + ax * L / 2,
			Vector2(i / 3.0, 0), Vector2((i + 1) / 3.0, 0), Vector2((i + 1) / 3.0, 1), Vector2(i / 3.0, 1), C_STRAW, WHITE)
		for s: float in [-1.0, 1.0]:
			var e := c + ax * s * L / 2
			_tri(e, e + d0 * r, e + d1 * r, Vector2(0.5, 0.5), Vector2(0.5 + cos(a0) * 0.48, 0.5 - sin(a0) * 0.48), Vector2(0.5 + cos(a1) * 0.48, 0.5 - sin(a1) * 0.48), C_BALE, WHITE)
	_solid(c, Vector3(r * 2, r * 2, L), yaw)

func _bale_stack(p: Vector3) -> void:
	_at(p)
	for row in 3:
		for k in 4 - row:
			var q := p + Vector3((k - (3 - row) * 0.5) * 1.25, 0.3 + row * 0.6, 0)
			_box(q, Vector3(1.2, 0.58, 0.8), Basis.IDENTITY, C_STRAW, WHITE, 1.0)
	_solid(p + Vector3(0, 0.9, 0), Vector3(5.0, 1.8, 0.9))

func _tractor(p: Vector3, yaw: float) -> void:
	_at(p)
	var b := Basis(Vector3.UP, yaw)
	var red := Color(0.86, 0.22, 0.2)
	var dark := Color(0.2, 0.2, 0.24)
	_box(p + b * Vector3(0, 0, 0.6) + Vector3(0, 1.1, 0), Vector3(1.1, 0.9, 2.2), b, C_WHITE, red)              # капот
	_box(p + b * Vector3(0, 0, 1.72) + Vector3(0, 1.05, 0), Vector3(1.0, 0.7, 0.05), b, C_WHITE, Color(0.4, 0.4, 0.45))   # решётка
	_box(p + b * Vector3(0, 0, -0.9) + Vector3(0, 1.2, 0), Vector3(1.6, 0.6, 1.2), b, C_WHITE, red)
	# кабина: стойки, крыша, стёкла
	var cab := p + b * Vector3(0, 0, -0.9) + Vector3(0, 2.25, 0)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(cab + b * Vector3(sx * 0.75, 0, sz * 0.55), Vector3(0.08, 1.5, 0.08), b, C_WHITE, dark)
	_box(cab + Vector3(0, 0.8, 0), Vector3(1.8, 0.12, 1.5), b, C_WHITE, red)
	for s: float in [-1.0, 1.0]:
		_decal(cab + b * Vector3(0, 0, s * 0.56), b.x * s, Vector3.UP, 1.4, 1.3, C_WHITE, Color(0.5, 0.75, 0.95))
		_decal(cab + b * Vector3(s * 0.76, 0, 0), -b.z * s, Vector3.UP, 1.0, 1.3, C_WHITE, Color(0.5, 0.75, 0.95))
	_cyl(p + b * Vector3(0.35, 0, 1.2) + Vector3(0, 1.5, 0), 0.07, 0.07, 1.2, C_WHITE, dark, 6)   # выхлоп
	# колёса: задние большие, передние маленькие
	for s: float in [-1.0, 1.0]:
		for f: int in [0, 1]:
			var r := 0.85 if f == 0 else 0.5
			var wc := p + b * Vector3(s * (0.95 if f == 0 else 0.7), 0, -0.9 if f == 0 else 1.3) + Vector3(0, r, 0)
			var ax := b.x * s
			_wheel(wc, ax, r, 0.5 if f == 0 else 0.3, dark, Color(0.98, 0.78, 0.2))
	_solid(p + b * Vector3(0, 0, 0.2) + Vector3(0, 1.4, 0), Vector3(2.4, 2.8, 4.2), yaw)
	# прицеп с сеном
	var t := p + b * Vector3(0, 0, -4.2)
	_box(t + Vector3(0, 1.0, 0), Vector3(2.2, 0.25, 3.4), b, C_WOOD, WOOD)
	for s: float in [-1.0, 1.0]:
		_box(t + b * Vector3(s * 1.05, 0, 0) + Vector3(0, 1.4, 0), Vector3(0.1, 0.6, 3.4), b, C_PLANK_H, red, 1.0)
		_wheel(t + b * Vector3(s * 1.1, 0, 0) + Vector3(0, 0.5, 0), b.x * s, 0.5, 0.3, dark, Color(0.9, 0.9, 0.9))
	_blob(t + Vector3(0, 1.6, 0), Vector3(1.0, 0.6, 1.5), C_STRAW, WHITE, 1.0)
	_beam(t + b * Vector3(0, 0, 1.7) + Vector3(0, 0.9, 0), p + b * Vector3(0, 0, -1.6) + Vector3(0, 0.8, 0), 0.12, C_WHITE, dark)
	_solid(t + Vector3(0, 1.0, 0), Vector3(2.4, 2.0, 3.6), yaw)

func _wheel(c: Vector3, ax: Vector3, r: float, w: float, tyre: Color, hub: Color) -> void:
	var up := Vector3.UP
	var f := ax.cross(up).normalized()
	var seg := 12
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := f * cos(a0) + up * sin(a0)
		var d1 := f * cos(a1) + up * sin(a1)
		_quad(c + d0 * r, c + d1 * r, c + d1 * r + ax * w, c + d0 * r + ax * w, Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 0.2), Vector2(0, 0.2), C_WHITE, tyre)
		var o := c + ax * (w + 0.01)
		_tri(o, o + d0 * r, o + d1 * r, Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5), C_WHITE, tyre.lightened(0.1))
		_tri(o + ax * 0.01, o + ax * 0.01 + d0 * r * 0.55, o + ax * 0.01 + d1 * r * 0.55, Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5), C_WHITE, hub)

# ======================================================================= юг: пруд, беседка, сад
func _south() -> void:
	var pz := bz + Bridge.WALK + 52.0
	# пруд
	var pc := Vector2(cross_x + 26.0, pz + 18.0)
	var pts := []
	var rim := []
	for i in 30:
		var a := TAU * i / 30.0
		var r := 15.0 * (1.0 + 0.12 * sin(3.0 * a + 1.0))
		pts.append(pc + Vector2(cos(a), sin(a)) * r)
		rim.append(pc + Vector2(cos(a), sin(a)) * (r + 2.2))
	_at(Vector3(pc.x, YI, pc.y))
	_poly(rim, YI + 0.02, C_SAND, WHITE, 4.0)
	_poly(pts, YI + 0.05, C_WATER, WHITE, 6.0)
	_mark(pc.x - 19, pc.y - 19, pc.x + 19, pc.y + 19)
	# камыши
	for i in 14:
		var a := TAU * i / 14.0 + 0.2
		var p: Vector2 = pc + Vector2(cos(a), sin(a)) * 15.5 * (1.0 + 0.12 * sin(3.0 * a + 1.0))
		for k in 3:
			var q := Vector3(p.x + k * 0.25, YI, p.y + k * 0.18)
			_box(q + Vector3(0, 0.7, 0), Vector3(0.06, 1.4, 0.06), Basis.IDENTITY, C_WHITE, Color(0.4, 0.62, 0.3))
			_box(q + Vector3(0, 1.45, 0), Vector3(0.1, 0.3, 0.1), Basis.IDENTITY, C_WHITE, Color(0.5, 0.34, 0.22))
	# мостки и уточки
	_box(Vector3(pc.x - 15.0, YI + 0.25, pc.y), Vector3(5.0, 0.15, 1.4), Basis.IDENTITY, C_WOOD, WOOD)
	for k in 3:
		var dp := Vector3(pc.x + 2.0 + k * 1.4, YI + 0.1, pc.y - 3.0 + k * 0.9)
		_box(dp + Vector3(0, 0.12, 0), Vector3(0.3, 0.2, 0.45), Basis.IDENTITY, C_WHITE, Color(0.98, 0.85, 0.3))
		_box(dp + Vector3(0, 0.32, 0.18), Vector3(0.16, 0.16, 0.16), Basis.IDENTITY, C_WHITE, Color(0.98, 0.85, 0.3))
		_box(dp + Vector3(0, 0.3, 0.3), Vector3(0.08, 0.05, 0.1), Basis.IDENTITY, C_WHITE, Color(0.98, 0.5, 0.1))
	# беседка у пруда
	_gazebo(Vector3(pc.x - 26.0, YI, pc.y - 2.0))
	# дорожка от поперечной улицы
	_rect(cross_x - 1.2, bz + 40.0, cross_x + 1.2, pc.y - 2.0, YI + 0.02, C_GRAVEL, WHITE, 2.0)
	_rect(cross_x - 1.2, pc.y - 3.2, pc.x - 16.0, pc.y - 0.8, YI + 0.021, C_GRAVEL, WHITE, 2.0)
	# яблоневый сад к западу
	var ox0 := Bridge.X3 + 40.0
	var oz0 := bz + Bridge.WALK + 40.0
	for i in 6:
		for j in 4:
			var x := ox0 + i * 9.0
			var z := oz0 + j * 9.0 + (i % 2) * 3.0
			if inside(x, z, 16.0) and _free(x, z, 2.0):
				_tree(Vector3(x, YI, z), 1, 1.0 + 0.1 * ((i + j) % 3))
	_mark(ox0 - 4, oz0 - 4, ox0 + 50, oz0 + 32)

func _gazebo(c: Vector3) -> void:
	_at(c)
	var r := 3.0
	_cyl(c, r + 0.3, r + 0.3, 0.4, C_WOOD, WOOD, 6, 1.0, true, C_WOOD, WOOD)
	for k in 6:
		var a := TAU * k / 6.0
		var p := c + Vector3(cos(a), 0, sin(a)) * r
		_box(p + Vector3(0, 1.6, 0), Vector3(0.18, 2.4, 0.18), Basis.IDENTITY, C_WHITE, TRIM)
		if k != 0:
			var q := c + Vector3(cos(a + TAU / 6.0), 0, sin(a + TAU / 6.0)) * r
			_beam(p + Vector3(0, 1.2, 0), q + Vector3(0, 1.2, 0), 0.12, C_WHITE, TRIM)
			_beam(p + Vector3(0, 0.85, 0) + (c - p).normalized() * 0.5, q + Vector3(0, 0.85, 0) + (c - q).normalized() * 0.5, 0.4, C_WOOD, WOOD)
	_cyl(c + Vector3(0, 2.8, 0), r + 0.8, 0.1, 1.8, C_SHINGLE, ROOFS[0], 6, 1.4, false)
	_cyl(c + Vector3(0, 4.5, 0), 0.15, 0.02, 0.8, C_WHITE, Color(0.98, 0.8, 0.2), 6)
	_solid_cyl(c, r + 0.3, 0.4)
	_mark(c.x - 4, c.z - 4, c.x + 4, c.z + 4)

## Машины, в которые можно сесть (как узел Drive склеенного города: перед машины — по -Z точки)
func _drive_spots() -> void:
	var drive := Node3D.new()
	drive.name = "Drive"
	add_child(drive)
	var spots := [
		["cars_Ford", Vector3(cross_x - 34.0, YI + 0.05, bz + 2.4), -PI / 2],         # у обочины возле магазина
		["cars_Land_Rover", Vector3(cross_x + 34.0, YI + 0.05, _yard_z + 15.0), PI / 2],     # во дворе фермы
		["cars_Mercedes", Vector3(x_end - 2.0, YI + 0.05, bz - 2.4), PI / 2],        # у разворота к маяку
		["cars_Mercedes_001", Vector3(OPG_X + 20.0, YI + 0.05, OPG_Z - 5.5), PI],      # стоянка базы ОПГ
		["cars_Land_Rover_001", Vector3(OPG_X + 26.0, YI + 0.05, OPG_Z - 5.5), PI],
	]
	for sp in spots:
		var m := Marker3D.new()
		m.name = sp[0]
		m.set_meta("car", sp[0])
		m.transform = Transform3D(Basis(Vector3.UP, sp[2]), sp[1])
		drive.add_child(m)

# ======================================================================= маяк, указатели, фонари, лес
func _lighthouse() -> void:
	var c := Vector3(x_end + 40.0, YI, bz)
	while not inside(c.x, c.z, 8.0):
		c.x -= 2.0
	_at(c)
	_cyl(c, 5.0, 5.0, 0.5, C_STONE, WHITE, 16, 1.6)
	var h := 0.5
	for k in 7:
		var r := 3.2 - k * 0.16
		_cyl(c + Vector3(0, h, 0), r, r - 0.16, 3.0, C_WHITE, Color(0.9, 0.24, 0.22) if k % 2 == 0 else WHITE, 16, 1.0, false)
		h += 3.0
	_cyl(c + Vector3(0, h, 0), 3.0, 3.0, 0.35, C_WHITE, DARK, 16)
	_cyl(c + Vector3(0, h + 0.35, 0), 1.6, 1.6, 2.2, C_WHITE, GLOW, 12)
	_cyl(c + Vector3(0, h + 2.55, 0), 2.0, 0.2, 1.8, C_WHITE, Color(0.9, 0.24, 0.22), 12)
	# перила балкона
	for k in 16:
		var a := TAU * k / 16.0
		_box(c + Vector3(cos(a) * 2.85, h + 0.85, sin(a) * 2.85), Vector3(0.06, 0.9, 0.06), Basis.IDENTITY, C_WHITE, DARK)
	_cyl(c + Vector3(0, h + 1.25, 0), 2.9, 2.9, 0.08, C_WHITE, DARK, 16, 1.0, false)
	_decal(c + Vector3(-3.0, 1.55, 0), Vector3(0, 0, -1), Vector3.UP, 1.0, 2.1, C_DOOR2)
	_solid_cyl(c, 3.3, h + 4.0)
	_mark(c.x - 6, c.z - 6, c.x + 6, c.z + 6)

func _entry_signs() -> void:
	# у въезда на остров — указатель
	var p := Vector3(Bridge.X3 + 12.0, YI, bz + Bridge.WALK + 2.2)
	_at(p)
	for s: float in [-1.0, 1.0]:
		_box(p + Vector3(s * 1.4, 1.5, 0), Vector3(0.12, 3.0, 0.12), Basis.IDENTITY, C_WHITE, Color(0.6, 0.62, 0.68))
	_box(p + Vector3(0, 2.4, 0), Vector3(3.2, 1.9, 0.08), Basis.IDENTITY, C_WHITE, Color(0.16, 0.43, 0.78))
	_decal(p + Vector3(-1.62, 2.4, 0), Vector3(0, 0, 1), Vector3.UP, 1.8, 1.8, C_SIGN_VILLAGE)
	_decal(p + Vector3(0, 2.4, -0.05), Vector3.LEFT, Vector3.UP, 3.0, 1.8, C_SIGN_VILLAGE)
	_decal(p + Vector3(0, 2.4, 0.05), Vector3.RIGHT, Vector3.UP, 3.0, 1.8, C_SIGN_VILLAGE)
	_solid(p + Vector3(0, 1.5, 0), Vector3(3.2, 3.0, 0.3))
	# над въездом на мост в городе — портал с синим щитом
	var gx := Bridge.X0 + 18.0
	var gy := Bridge.y_at(gx)
	var g := Vector3(gx, gy, bz)
	_at(g)
	var hw := Bridge.WALK + 0.2
	for s: float in [-1.0, 1.0]:
		_box(g + Vector3(0, 3.4, s * hw), Vector3(0.35, 6.8, 0.35), Basis.IDENTITY, C_WHITE, Color(0.72, 0.75, 0.8))
	_beam(g + Vector3(0, 6.6, -hw), g + Vector3(0, 6.6, hw), 0.3, C_WHITE, Color(0.72, 0.75, 0.8))
	_beam(g + Vector3(0, 5.6, -hw), g + Vector3(0, 5.6, hw), 0.2, C_WHITE, Color(0.72, 0.75, 0.8))
	_box(g + Vector3(-0.1, 5.4, Bridge.ROAD * 0.5), Vector3(0.08, 2.4, 3.6), Basis.IDENTITY, C_WHITE, Color(0.16, 0.43, 0.78))
	_decal(g + Vector3(-0.16, 5.4, Bridge.ROAD * 0.5), Vector3(0, 0, 1), Vector3.UP, 3.4, 2.3, C_SIGN_VILLAGE)

func _street_lamps() -> void:
	var x := Bridge.X3 + 8.0
	while x < x_end:
		if absf(x - cross_x) > 6.0 and Highway.dist_to(Vector2(x, bz - 6.0)) > 9.0:
			var p := Vector3(x, YI, bz - Bridge.WALK - 0.4)
			_at(p)
			_cyl(p, 0.14, 0.11, 7.0, C_BARK, Color(0.9, 0.85, 0.8), 6, 1.0, false)
			_beam(p + Vector3(0, 6.6, 0), p + Vector3(0, 6.9, 1.6), 0.08, C_WHITE, DARK)
			_box(p + Vector3(0, 6.75, 1.75), Vector3(0.35, 0.18, 0.6), Basis.IDENTITY, C_WHITE, DARK)
			_box(p + Vector3(0, 6.63, 1.75), Vector3(0.28, 0.06, 0.48), Basis.IDENTITY, C_WHITE, GLOW)
			_solid_cyl(p, 0.2, 7.0)
		x += 26.0

## Цветущие поляны на свободной траве: неровные пятна луга
func _meadows() -> void:
	var placed := 0
	var tries := 0
	while placed < 40 and tries < 2000:
		tries += 1
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.15, 0.92)
		var x := icx + cos(a) * island_r(a) * r
		var z := bz + sin(a) * island_r(a) * r
		var rad := _rng.randf_range(3.0, 7.0)
		var ok := inside(x, z, rad + 12.0) and absf(z - bz) > rad + 8.0 and Highway.dist_to(Vector2(x, z)) > rad + 12.0
		if ok:
			for bx in _busy:
				if (bx as Rect2).grow(rad).has_point(Vector2(x, z)):
					ok = false
					break
		if not ok:
			continue
		var pts := []
		for i in 10:
			var aa := TAU * i / 10.0
			var rr := rad * _rng.randf_range(0.75, 1.1)
			pts.append(Vector2(x + cos(aa) * rr, z + sin(aa) * rr))
		_at(Vector3(x, YI, z))
		_poly(pts, YI + 0.015, C_MEADOW, WHITE, 3.0)
		placed += 1

func _forest() -> void:
	var placed := 0
	var tries := 0
	while placed < 150 and tries < 4000:
		tries += 1
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.2, 1.0)
		var x := icx + cos(a) * island_r(a) * r
		var z := bz + sin(a) * island_r(a) * r
		if not _free(x, z, 2.5):
			continue
		# не на дороге к пруду и не у моста
		if absf(z - bz) < 12.0:
			continue
		var kind := 0 if _rng.randf() < 0.45 else (2 if _rng.randf() < 0.6 else 3)
		_tree(Vector3(x, YI, z), kind, _rng.randf_range(0.8, 1.2))
		placed += 1

# ======================================================================= база ОПГ «Северные»
## Двухэтажное здание за забором из профлиста на кирпичных столбах: ворота, КПП со шлагбаумом,
## гараж и стоянка, мангал под навесом, флагшток. Внутри — интерьер scripts/world/gang_hq.gd
## (вход через «пикап» у двери: маркер OpgDoor, его ставит world.gd).
const OPG_X := 858.0    # центр здания
const OPG_Z := 330.0
const OPG_FX0 := 836.0; const OPG_FX1 := 892.0; const OPG_FZ0 := 298.0; const OPG_FZ1 := 346.0
const OPG_GATE := 880.0
const OPG_BRICK := Color(1.0, 0.92, 0.88)
const OPG_PLASTER := Color(1.0, 0.9, 0.7)
const OPG_FENCE := Color(0.42, 0.56, 0.46)

func _opg() -> void:
	var c := Vector3(OPG_X, YI, OPG_Z)
	_mark(OPG_FX0 - 3, OPG_FZ0 - 3, OPG_FX1 + 3, OPG_FZ1 + 3)
	# подъезд с главной улицы и асфальт двора
	_road_z(bz + Bridge.ROAD - 0.3, OPG_FZ0 + 0.4, OPG_GATE, 3.4, C_ASPH, false)
	_mark(OPG_GATE - 5, bz, OPG_GATE + 5, OPG_FZ0)
	var z := OPG_FZ0
	while z < OPG_FZ1 - 0.01:
		var zb := minf(z + 16.0, OPG_FZ1)
		_rect(OPG_FX0, z, OPG_FX1, zb, YI + 0.03, C_ASPH, Color(0.9, 0.9, 0.94), 6.0)
		z = zb
	# дорожка из плитки от ворот к крыльцу и вокруг здания
	_rect(c.x - 12.5, c.z - 9.6, c.x + 12.5, c.z + 9.6, YI + 0.034, C_PAVE, WHITE, 2.0)
	_opg_building(c)
	_opg_fence()
	_opg_gate()
	_opg_garage(Vector3(OPG_X + 24.0, YI, OPG_Z + 7.5))
	_opg_parking()
	_opg_bbq(Vector3(OPG_FX0 + 5.2, YI, OPG_Z - 2.0))
	_opg_yard_details()
	_opg_green()

func _opg_window(p: Vector3, n: Vector3, bars: bool) -> void:
	var r := Vector3.UP.cross(n)
	_decal(p + n * 0.04, r, Vector3.UP, 1.5, 1.6, C_OPG_BARS if bars else C_OPG_WIN)
	_box(p + n * 0.1 - Vector3(0, 0.86, 0), Vector3(1.7, 0.08, 0.2) if absf(n.z) > 0.5 else Vector3(0.2, 0.08, 1.7), Basis.IDENTITY, C_WHITE, TRIM)
	_box(p + n * 0.05 + Vector3(0, 0.88, 0), Vector3(1.8, 0.14, 0.1) if absf(n.z) > 0.5 else Vector3(0.1, 0.14, 1.8), Basis.IDENTITY, C_WHITE, TRIM)

func _opg_building(c: Vector3) -> void:
	_at(c)
	var W := 22.0; var D := 16.0
	var pl := 0.5; var f1 := 3.9; var f2 := 3.7
	var y1 := pl + f1       # верх первого этажа
	var y2 := y1 + 0.2 + f2 # верх стен
	_box(c + Vector3(0, pl * 0.5, 0), Vector3(W + 0.5, pl, D + 0.5), Basis.IDENTITY, C_STONE, Color(0.86, 0.86, 0.9), 1.6)
	_box(c + Vector3(0, pl + f1 * 0.5, 0), Vector3(W, f1, D), Basis.IDENTITY, C_BRICK, OPG_BRICK, 1.2)
	_box(c + Vector3(0, y1 + 0.1, 0), Vector3(W + 0.36, 0.22, D + 0.36), Basis.IDENTITY, C_WHITE, TRIM)
	_box(c + Vector3(0, y1 + 0.2 + f2 * 0.5, 0), Vector3(W, f2, D), Basis.IDENTITY, C_CONC, OPG_PLASTER, 2.0)
	# карниз = крыша, парапет
	_box(c + Vector3(0, y2 + 0.12, 0), Vector3(W + 0.5, 0.24, D + 0.5), Basis.IDENTITY, C_WHITE, TRIM, 1.0, C_CONC, Color(0.62, 0.62, 0.66))
	for s: float in [-1.0, 1.0]:
		_box(c + Vector3(0, y2 + 0.55, s * (D * 0.5 + 0.1)), Vector3(W + 0.5, 0.62, 0.3), Basis.IDENTITY, C_BRICK, OPG_BRICK, 1.2, C_WHITE, TRIM)
		_box(c + Vector3(s * (W * 0.5 + 0.1), y2 + 0.55, 0), Vector3(0.3, 0.62, D + 0.5), Basis.IDENTITY, C_BRICK, OPG_BRICK, 1.2, C_WHITE, TRIM)
	# белые лопатки по углам и водосточные трубы
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var k := c + Vector3(sx * (W * 0.5 - 0.15), 0, sz * (D * 0.5 - 0.15))
			_box(k + Vector3(0, (pl + y2) * 0.5, 0), Vector3(0.5, y2 - pl, 0.5), Basis.IDENTITY, C_WHITE, TRIM)
			var dp := c + Vector3(sx * (W * 0.5 - 0.7), 0, sz * (D * 0.5 + 0.12))
			_cyl(dp, 0.09, 0.09, y2 + 0.2, C_METAL, Color(0.78, 0.8, 0.84), 8)
			_box(dp + Vector3(0, y2 + 0.25, 0), Vector3(0.3, 0.2, 0.3), Basis.IDENTITY, C_METAL, Color(0.78, 0.8, 0.84))
	# окна: первый этаж с решётками, второй — с жалюзи
	var front := c.z - D * 0.5
	var back := c.z + D * 0.5
	for x: float in [-7.5, -3.5, 0.5, 4.5]:
		_opg_window(Vector3(c.x + x, YI + pl + 1.85, front), Vector3.FORWARD, true)
	for x: float in [-7.5, -3.5, 4.5, 8.5]:
		_opg_window(Vector3(c.x + x, YI + y1 + 2.0, front), Vector3.FORWARD, false)
	for x: float in [-8.0, -4.0, 0.0, 4.0, 8.0]:
		_opg_window(Vector3(c.x + x, YI + pl + 1.85, back), Vector3.BACK, true)
		_opg_window(Vector3(c.x + x, YI + y1 + 2.0, back), Vector3.BACK, false)
	for zz: float in [-4.0, 0.0, 4.0]:
		for s: float in [-1.0, 1.0]:
			var n := Vector3(s, 0, 0)
			_opg_window(Vector3(c.x + s * W * 0.5, YI + pl + 1.85, c.z + zz), n, true)
			_opg_window(Vector3(c.x + s * W * 0.5, YI + y1 + 2.0, c.z + zz), n, false)
	# герб на фасаде второго этажа
	_box(Vector3(c.x + 0.5, YI + y1 + 2.0, front - 0.06), Vector3(2.4, 2.4, 0.1), Basis.IDENTITY, C_WHITE, Color(0.9, 0.72, 0.3))
	_decal(Vector3(c.x + 0.5, YI + y1 + 2.0, front - 0.115), Vector3.LEFT, Vector3.UP, 2.2, 2.2, C_OPG_EMBLEM)
	# вход: крыльцо, железная дверь, козырёк с фонарями, вывеска
	var dx := c.x + 8.0
	_box(Vector3(dx, YI + pl * 0.5, front - 1.1), Vector3(3.4, pl, 2.2), Basis.IDENTITY, C_CONC, Color(0.82, 0.82, 0.86), 1.5)
	for k in 2:
		_box(Vector3(dx, YI + pl * (k + 1) / 3.0 * 0.5, front - 2.45 - (1 - k) * 0.3), Vector3(2.6, pl * (k + 1) / 3.0, 0.32), Basis.IDENTITY, C_CONC, Color(0.86, 0.86, 0.9), 1.5)
	_solid(Vector3(dx, YI + pl * 0.5, front - 1.1), Vector3(3.4, pl, 2.2))
	# ступени — пандус для коллизии (персонаж не шагает на уступы)
	var rp := CollisionShape3D.new()
	var rb := BoxShape3D.new()
	rb.size = Vector3(2.6, 0.1, 0.9)
	rp.shape = rb
	rp.position = Vector3(dx, YI + pl * 0.5 - 0.05, front - 2.55)
	rp.rotation.x = -atan2(pl, 0.72)
	_body.add_child(rp)
	_box(Vector3(dx, YI + pl + 1.22, front - 0.03), Vector3(1.6, 2.48, 0.06), Basis.IDENTITY, C_WHITE, DARK)
	_decal(Vector3(dx, YI + pl + 1.17, front - 0.065), Vector3.LEFT, Vector3.UP, 1.36, 2.34, C_OPG_DOOR)
	_box(Vector3(dx, YI + 3.15, front - 1.25), Vector3(3.8, 0.16, 2.5), Basis.IDENTITY, C_METAL, Color(0.42, 0.44, 0.5), 1.0)
	_box(Vector3(dx, YI + 3.06, front - 2.48), Vector3(3.8, 0.1, 0.06), Basis.IDENTITY, C_WHITE, Color(0.9, 0.72, 0.3))
	for s: float in [-1.0, 1.0]:
		_beam(Vector3(dx + s * 1.88, YI + 4.25, front - 0.05), Vector3(dx + s * 1.88, YI + 3.23, front - 2.4), 0.05, C_WHITE, DARK)
		_box(Vector3(dx + s * 1.05, YI + pl + 2.0, front - 0.12), Vector3(0.22, 0.32, 0.2), Basis.IDENTITY, C_WHITE, DARK)
		_box(Vector3(dx + s * 1.05, YI + pl + 1.95, front - 0.17), Vector3(0.16, 0.2, 0.12), Basis.IDENTITY, C_WHITE, GLOW)
	_box(Vector3(dx, YI + 3.78, front - 0.06), Vector3(3.6, 0.92, 0.1), Basis.IDENTITY, C_WHITE, DARK)
	_decal(Vector3(dx, YI + 3.78, front - 0.115), Vector3.LEFT, Vector3.UP, 3.44, 0.86, C_OPG_SIGN)
	# камера над дверью и кондиционеры
	_box(Vector3(dx - 1.6, YI + 3.9, front - 0.25), Vector3(0.16, 0.16, 0.4), Basis.IDENTITY, C_WHITE, TRIM)
	for p: Vector3 in [Vector3(c.x - 5.5, YI + y1 + 0.75, front - 0.25), Vector3(c.x + 2.5, YI + y1 + 0.75, front - 0.25), Vector3(c.x - 9.6, YI + 3.2, front - 0.25)]:
		_box(p, Vector3(0.9, 0.6, 0.3), Basis.IDENTITY, C_WHITE, Color(0.96, 0.96, 0.96))
		_cyl(p + Vector3(0.12, -0.2, -0.16), 0.2, 0.2, 0.01, C_WHITE, DARK, 12)
		_box(p + Vector3(0.12, 0, -0.161), Vector3(0.4, 0.4, 0.01), Basis.IDENTITY, C_WHITE, Color(0.5, 0.5, 0.55))
	# крыша: выход, кондиционеры, тарелка, антенна
	var rt := YI + y2 + 0.24
	_box(c + Vector3(-6, rt + 1.1 - YI, 3), Vector3(3.0, 2.2, 2.6), Basis.IDENTITY, C_CONC, OPG_PLASTER, 2.0, C_CONC, Color(0.6, 0.6, 0.64))
	for k in 3:
		_box(c + Vector3(2.0 + k * 2.2, rt + 0.45 - YI, 4.5), Vector3(1.6, 0.9, 1.0), Basis.IDENTITY, C_METAL, Color(0.86, 0.87, 0.9))
		_cyl(c + Vector3(2.0 + k * 2.2, rt + 0.9 - YI, 4.5), 0.38, 0.38, 0.03, C_WHITE, DARK, 12)
	var sd := c + Vector3(7.5, rt - YI, -4.0)
	_cyl(sd, 0.05, 0.05, 1.2, C_WHITE, DARK, 6)
	_blob(sd + Vector3(0, 1.4, 0), Vector3(0.55, 0.55, 0.12), C_WHITE, Color(0.94, 0.94, 0.96), 1.0)
	_cyl(sd + Vector3(-6.0, 0, 2.0), 0.04, 0.02, 4.0, C_WHITE, DARK, 6)
	for k in 3:
		_beam(sd + Vector3(-6.4, 2.6 + k * 0.5, 2.0), sd + Vector3(-5.6, 2.6 + k * 0.5, 2.0), 0.04, C_WHITE, DARK)
	_solid(c + Vector3(0, (y2 + 0.8) * 0.5, 0), Vector3(W + 0.3, y2 + 0.8, D + 0.3))
	# маркер двери: снаружи, лицом от здания (-z) — сюда world.gd ставит вход
	var m := Marker3D.new()
	m.name = "OpgDoor"
	m.position = Vector3(dx, YI, front)
	add_child(m)

func _opg_fence_run(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var L := d.length()
	var n := maxi(1, ceili(L / 4.0))
	var dir := d / L
	var yaw := atan2(dir.x, dir.z)
	var bs := Basis(Vector3.UP, yaw)
	for k in n + 1:
		var p := a + d * (float(k) / n)
		_at(p)
		_box(p + Vector3(0, 1.35, 0), Vector3(0.5, 2.7, 0.5), Basis.IDENTITY, C_BRICK, OPG_BRICK, 1.0)
		_box(p + Vector3(0, 2.76, 0), Vector3(0.62, 0.12, 0.62), Basis.IDENTITY, C_WHITE, TRIM)
		_box(p + Vector3(0, 2.86, 0), Vector3(0.36, 0.1, 0.36), Basis.IDENTITY, C_WHITE, Color(0.9, 0.72, 0.3))
		if k < n:
			var q := a + d * ((k + 0.5) / n)
			var seg := L / n - 0.5
			_box(q + Vector3(0, 1.25, 0), Vector3(0.06, 2.3, seg), bs, C_SILO, OPG_FENCE, 1.0)
			_box(q + Vector3(0, 2.44, 0), Vector3(0.1, 0.08, seg), bs, C_WHITE, DARK)
			_box(q + Vector3(0, 0.12, 0), Vector3(0.1, 0.08, seg), bs, C_WHITE, DARK)
	_solid((a + b) * 0.5 + Vector3(0, 1.4, 0), Vector3(0.5, 2.8, L), yaw)

func _opg_fence() -> void:
	var y := YI
	var g0 := OPG_GATE - 4.2
	var g1 := OPG_GATE + 4.2
	_opg_fence_run(Vector3(OPG_FX0, y, OPG_FZ0), Vector3(g0, y, OPG_FZ0))
	_opg_fence_run(Vector3(g1, y, OPG_FZ0), Vector3(OPG_FX1, y, OPG_FZ0))
	_opg_fence_run(Vector3(OPG_FX1, y, OPG_FZ0), Vector3(OPG_FX1, y, OPG_FZ1))
	_opg_fence_run(Vector3(OPG_FX1, y, OPG_FZ1), Vector3(OPG_FX0, y, OPG_FZ1))
	_opg_fence_run(Vector3(OPG_FX0, y, OPG_FZ1), Vector3(OPG_FX0, y, OPG_FZ0))

func _opg_gate() -> void:
	var y := YI
	var z0 := OPG_FZ0
	_at(Vector3(OPG_GATE, y, z0))
	# столбы ворот выше забора, с фонарями
	for s: float in [-1.0, 1.0]:
		var p := Vector3(OPG_GATE + s * 4.2, y, z0)
		_box(p + Vector3(0, 1.6, 0), Vector3(0.7, 3.2, 0.7), Basis.IDENTITY, C_BRICK, OPG_BRICK, 1.0)
		_box(p + Vector3(0, 3.26, 0), Vector3(0.84, 0.14, 0.84), Basis.IDENTITY, C_WHITE, TRIM)
		_cyl(p + Vector3(0, 3.33, 0), 0.16, 0.12, 0.08, C_WHITE, DARK, 8)
		_blob(p + Vector3(0, 3.55, 0), Vector3(0.2, 0.24, 0.2), C_WHITE, GLOW, 0.5)
		_solid(p + Vector3(0, 1.6, 0), Vector3(0.7, 3.2, 0.7))
		# створки распахнуты внутрь двора
		var dir := Vector3(-s * 0.2, 0, 0.98).normalized()
		var yaw := atan2(dir.x, dir.z)
		var mid := p + dir * 2.05 + Vector3(0, 1.3, 0)
		_box(mid, Vector3(0.08, 2.4, 3.9), Basis(Vector3.UP, yaw), C_SILO, OPG_FENCE.darkened(0.1), 1.0)
		for hy: float in [0.15, 1.3, 2.45]:
			_box(mid + Vector3(0, hy - 1.3, 0), Vector3(0.12, 0.08, 3.9), Basis(Vector3.UP, yaw), C_WHITE, DARK)
		_solid(mid, Vector3(0.12, 2.4, 3.9), yaw)
	# КПП: будка охраны справа от ворот
	var kp := Vector3(OPG_GATE + 7.6, y, z0 + 3.2)
	_box(kp + Vector3(0, 0.15, 0), Vector3(3.0, 0.3, 3.0), Basis.IDENTITY, C_CONC, Color(0.85, 0.85, 0.88), 1.5)
	_box(kp + Vector3(0, 1.6, 0), Vector3(2.6, 2.6, 2.6), Basis.IDENTITY, C_CONC, Color(0.96, 0.96, 0.94), 2.0)
	_box(kp + Vector3(0, 0.75, 0), Vector3(2.64, 0.9, 2.64), Basis.IDENTITY, C_WHITE, Color(0.36, 0.5, 0.78))
	_box(kp + Vector3(0, 3.0, 0), Vector3(3.3, 0.2, 3.3), Basis.IDENTITY, C_WHITE, TRIM, 1.0, C_METAL, Color(0.5, 0.52, 0.58))
	_decal(kp + Vector3(0, 1.85, -1.34), Vector3.LEFT, Vector3.UP, 1.6, 1.0, C_OPG_WIN)
	_decal(kp + Vector3(-1.34, 1.85, 0), Vector3.FORWARD * -1.0, Vector3.UP, 1.6, 1.0, C_OPG_WIN)
	_decal(kp + Vector3(0, 1.3, 1.34), Vector3.RIGHT, Vector3.UP, 0.9, 2.0, C_OPG_DOOR)
	_box(kp + Vector3(-1.1, 2.75, -1.45), Vector3(0.2, 0.2, 0.3), Basis.IDENTITY, C_WHITE, GLOW)
	_solid(kp + Vector3(0, 1.6, 0), Vector3(3.0, 3.2, 3.0))
	# шлагбаум: поднят
	var bp := Vector3(OPG_GATE + 3.6, y, z0 - 1.2)
	_box(bp + Vector3(0, 0.55, 0), Vector3(0.36, 1.1, 0.36), Basis.IDENTITY, C_WHITE, Color(0.95, 0.85, 0.2))
	_box(bp + Vector3(0, 1.12, 0), Vector3(0.44, 0.12, 0.44), Basis.IDENTITY, C_WHITE, DARK)
	var arm := Basis(Vector3.FORWARD, deg_to_rad(-72.0))
	for k in 6:
		var a := bp + Vector3(0, 1.15, 0) + arm * Vector3(-0.35 - k * 0.8, 0, 0)
		_box(a, Vector3(0.8, 0.12, 0.12), arm, C_WHITE, Color(0.92, 0.2, 0.2) if k % 2 == 0 else WHITE)
	_solid(bp + Vector3(0, 0.55, 0), Vector3(0.4, 1.1, 0.4))

func _opg_garage(c: Vector3) -> void:
	_at(c)
	var W := 13.0; var D := 9.0; var H := 3.6
	_box(c + Vector3(0, H * 0.5, 0), Vector3(W, H, D), Basis.IDENTITY, C_BRICK, OPG_BRICK, 1.2)
	_box(c + Vector3(0, H + 0.12, 0), Vector3(W + 0.4, 0.24, D + 0.4), Basis.IDENTITY, C_WHITE, TRIM, 1.0, C_CONC, Color(0.6, 0.6, 0.64))
	for k in 2:   # два подъёмных ворот
		var gx := c.x - 3.1 + k * 6.2
		_box(Vector3(gx, YI + 1.35, c.z - D * 0.5 - 0.03), Vector3(4.6, 2.7, 0.06), Basis.IDENTITY, C_WHITE, DARK)
		_box(Vector3(gx, YI + 1.3, c.z - D * 0.5 - 0.06), Vector3(4.3, 2.55, 0.04), Basis.IDENTITY, C_SILO, Color(0.86, 0.86, 0.9) if k == 0 else Color(0.7, 0.72, 0.78), 0.6)
		_box(Vector3(gx, YI + 2.85, c.z - D * 0.5 - 0.2), Vector3(4.8, 0.3, 0.4), Basis.IDENTITY, C_METAL, Color(0.6, 0.62, 0.68))
		_box(Vector3(gx, YI + 0.02, c.z - D * 0.5 - 1.2), Vector3(4.4, 0.04, 2.2), Basis.IDENTITY, C_CONC, Color(0.75, 0.75, 0.78), 2.0)
	_box(Vector3(c.x, YI + 3.25, c.z - D * 0.5 - 0.1), Vector3(0.22, 0.22, 0.2), Basis.IDENTITY, C_WHITE, GLOW)
	_solid(c + Vector3(0, H * 0.5, 0), Vector3(W, H, D))
	# у гаража: шины, бочки, канистры
	var t := Vector3(c.x + W * 0.5 + 0.9, YI, c.z - 2.0)
	for k in 4:
		_cyl(t + Vector3(0, k * 0.26, 0), 0.38, 0.38, 0.24, C_WHITE, Color(0.16, 0.16, 0.18), 12, 1.0, true, C_WHITE, Color(0.3, 0.3, 0.32))
	_solid_cyl(t, 0.4, 1.05)
	for k in 2:
		var bp := Vector3(c.x + W * 0.5 + 0.8, YI, c.z + 0.5 + k * 0.85)
		_cyl(bp, 0.32, 0.32, 0.9, C_METAL, [Color(0.25, 0.45, 0.8), Color(0.85, 0.25, 0.2)][k], 12)
		_solid_cyl(bp, 0.33, 0.9)

func _opg_parking() -> void:
	var y := YI + 0.04
	var z0 := OPG_Z - 9.0
	_at(Vector3(OPG_X + 23.0, y, z0))
	for k in 4:
		var x := OPG_X + 17.0 + k * 6.0
		_rect(x - 0.06, z0 - 2.6, x + 0.06, z0 + 2.6, y, C_WHITE, WHITE, 1.0)
	_rect(OPG_X + 17.0, z0 + 2.54, OPG_X + 35.0, z0 + 2.66, y, C_WHITE, WHITE, 1.0)

func _opg_bbq(c: Vector3) -> void:
	_at(c)
	# навес на четырёх столбах
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p := c + Vector3(sx * 2.4, 0, sz * 3.2)
			_box(p + Vector3(0, 1.3, 0), Vector3(0.16, 2.6, 0.16), Basis.IDENTITY, C_WOOD, WOOD, 1.0)
			_solid(p + Vector3(0, 1.3, 0), Vector3(0.2, 2.6, 0.2))
	_box(c + Vector3(0, 2.66, 0), Vector3(5.4, 0.12, 7.0), Basis.IDENTITY, C_WOOD, WOOD.darkened(0.1), 1.0)
	_box(c + Vector3(0, 2.85, 0), Vector3(5.6, 0.12, 7.2), Basis(Vector3.FORWARD, deg_to_rad(4.0)), C_ROOF, Color(0.42, 0.56, 0.46), 1.4)
	# стол и лавки
	var t := c + Vector3(0, 0, -0.8)
	_box(t + Vector3(0, 0.76, 0), Vector3(1.0, 0.06, 2.6), Basis.IDENTITY, C_WOOD, WOOD, 1.0)
	for s: float in [-1.0, 1.0]:
		_box(t + Vector3(0, 0.37, s * 1.0), Vector3(0.8, 0.74, 0.08), Basis.IDENTITY, C_WOOD, WOOD.darkened(0.15), 1.0)
		_box(t + Vector3(s * 0.95, 0.44, 0), Vector3(0.36, 0.06, 2.4), Basis.IDENTITY, C_WOOD, WOOD, 1.0)
		_box(t + Vector3(s * 0.95, 0.21, 0), Vector3(0.06, 0.42, 2.0), Basis.IDENTITY, C_WOOD, WOOD.darkened(0.15), 1.0)
	_solid(t + Vector3(0, 0.4, 0), Vector3(2.3, 0.8, 2.6))
	# на столе: бутылки, тарелки, шашлык
	for k in 3:
		_cyl(t + Vector3(0.15 * (k - 1), 0.79, -0.6 + k * 0.5), 0.05, 0.05, 0.26, C_WHITE, [Color(0.3, 0.55, 0.35), Color(0.6, 0.35, 0.2), Color(0.85, 0.9, 0.95)][k], 8)
		_cyl(t + Vector3(-0.25, 0.79, -0.8 + k * 0.7), 0.16, 0.16, 0.02, C_WHITE, WHITE, 12)
	# мангал на ножках, шампуры
	var g := c + Vector3(0, 0, 2.4)
	_box(g + Vector3(0, 0.75, 0), Vector3(1.1, 0.24, 0.4), Basis.IDENTITY, C_METAL, Color(0.25, 0.25, 0.28))
	_box(g + Vector3(0, 0.875, 0), Vector3(1.0, 0.01, 0.32), Basis.IDENTITY, C_WHITE, Color(1.0, 0.45, 0.15, 0.0))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(g + Vector3(sx * 0.5, 0.32, sz * 0.16), Vector3(0.04, 0.64, 0.04), Basis.IDENTITY, C_WHITE, DARK)
	for k in 5:
		var sx := g + Vector3(-0.4 + k * 0.2, 0.92, 0)
		_box(sx, Vector3(0.015, 0.015, 0.6), Basis.IDENTITY, C_WHITE, Color(0.8, 0.8, 0.84))
		for j in 3:
			_box(sx + Vector3(0, 0.02, -0.12 + j * 0.12), Vector3(0.06, 0.05, 0.08), Basis.IDENTITY, C_WHITE, Color(0.62, 0.3, 0.18))
	_solid(g + Vector3(0, 0.45, 0), Vector3(1.1, 0.9, 0.4))

func _opg_yard_details() -> void:
	var y := YI
	# флагшток с флагом-гербом
	var f := Vector3(OPG_X - 9.5, y, OPG_Z - 12.0)
	_at(f)
	_cyl(f, 0.5, 0.5, 0.3, C_CONC, Color(0.85, 0.85, 0.88), 10)
	_cyl(f + Vector3(0, 0.3, 0), 0.06, 0.05, 7.5, C_METAL, Color(0.86, 0.86, 0.9), 8)
	_blob(f + Vector3(0, 7.85, 0), Vector3(0.1, 0.1, 0.1), C_WHITE, Color(0.9, 0.72, 0.3))
	_box(f + Vector3(0.95, 6.9, 0), Vector3(1.8, 1.2, 0.03), Basis.IDENTITY, C_WHITE, Color(0.24, 0.08, 0.1))
	_decal(f + Vector3(0.95, 6.9, -0.02), Vector3.LEFT, Vector3.UP, 1.1, 1.1, C_OPG_EMBLEM)
	_decal(f + Vector3(0.95, 6.9, 0.02), Vector3.RIGHT, Vector3.UP, 1.1, 1.1, C_OPG_EMBLEM)
	_solid_cyl(f, 0.5, 2.0)
	# фонари во дворе
	for p: Vector3 in [Vector3(OPG_X - 6.0, y, OPG_FZ0 + 3.5), Vector3(OPG_X + 14.0, y, OPG_FZ0 + 3.5), Vector3(OPG_FX0 + 3.0, y, OPG_FZ1 - 3.0)]:
		_at(p)
		_cyl(p, 0.12, 0.1, 5.5, C_METAL, DARK, 6)
		_beam(p + Vector3(0, 5.3, 0), p + Vector3(0, 5.5, 1.1), 0.07, C_WHITE, DARK)
		_box(p + Vector3(0, 5.42, 1.25), Vector3(0.3, 0.16, 0.5), Basis.IDENTITY, C_WHITE, DARK)
		_box(p + Vector3(0, 5.32, 1.25), Vector3(0.24, 0.05, 0.4), Basis.IDENTITY, C_WHITE, GLOW)
		_solid_cyl(p, 0.15, 5.5)
	# скамейка у входа и урна
	var bn := Vector3(OPG_X + 3.0, y, OPG_Z - 10.2)
	_bench(bn, Basis(Vector3.UP, PI))
	_solid(bn + Vector3(0, 0.45, 0), Vector3(1.6, 0.9, 0.5))
	_cyl(Vector3(OPG_X + 4.4, y, OPG_Z - 10.1), 0.22, 0.25, 0.6, C_METAL, Color(0.3, 0.45, 0.35), 10)
	# ящики и поддоны у забора за зданием
	for k in 3:
		var cp := Vector3(OPG_X - 6.0 + k * 1.3, y, OPG_FZ1 - 1.2)
		_box(cp + Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 0.9), Basis(Vector3.UP, 0.1 * k), C_PLANK_H, WOOD, 0.9)
		_solid(cp + Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 0.9))
	# будка с собакой-сторожем
	var dh := Vector3(OPG_FX1 - 2.6, y, OPG_FZ0 + 9.0)
	_box(dh + Vector3(0, 0.45, 0), Vector3(1.1, 0.9, 1.3), Basis.IDENTITY, C_PLANK_H, Color(0.86, 0.62, 0.42), 0.8)
	_gable(dh + Vector3(0, 0.9, 0), 1.1, 1.3, 0.5, Basis.IDENTITY, ROOFS[1], Color(0.86, 0.62, 0.42), true, true)
	_decal(dh + Vector3(-0.56, 0.38, 0), Vector3.FORWARD * -1.0, Vector3.UP, 0.5, 0.6, C_WHITE, Color(0.15, 0.12, 0.12))
	_solid(dh + Vector3(0, 0.6, 0), Vector3(1.2, 1.2, 1.4))

## Газоны вдоль забора, клумбы у фасада и деревья — двор не сплошной асфальт.
func _opg_green() -> void:
	var y := YI + 0.045
	_rect(OPG_FX0 + 0.3, OPG_FZ1 - 4.2, OPG_X + 15.5, OPG_FZ1 - 0.3, y, C_MEADOW, WHITE, 2.5)
	_rect(OPG_FX0 + 0.3, OPG_FZ0 + 0.3, OPG_FX0 + 3.0, OPG_FZ1 - 4.2, y, C_MEADOW, WHITE, 2.5)
	_rect(OPG_FX1 - 3.2, OPG_FZ0 + 6.5, OPG_FX1 - 0.3, OPG_Z + 1.5, y, C_MEADOW, WHITE, 2.5)
	for z: float in [OPG_FZ0 + 4.0, OPG_FZ0 + 16.0, OPG_FZ0 + 27.0]:
		_tree(Vector3(OPG_FX0 + 1.6, YI, z), 0, 0.9)
	for x: float in [OPG_FX0 + 8.0, OPG_X - 1.0, OPG_X + 9.0]:
		_tree(Vector3(x, YI, OPG_FZ1 - 2.2), 1, 0.85)
	# клумбы перед фасадом (между окнами первого этажа)
	var front := OPG_Z - 8.0
	for x: float in [-9.5, -5.5, -1.5, 2.5]:
		var p := Vector3(OPG_X + x, YI, front - 0.75)
		_at(p)
		_box(p + Vector3(0, 0.18, 0), Vector3(1.9, 0.36, 0.9), Basis.IDENTITY, C_STONE, Color(0.9, 0.9, 0.92), 1.0)
		_box(p + Vector3(0, 0.37, 0), Vector3(1.7, 0.04, 0.7), Basis.IDENTITY, C_MEADOW, Color(0.55, 0.42, 0.3), 1.0)
		for k in 4:
			var fp := p + Vector3(-0.6 + k * 0.4, 0.5, 0.06 * ((k % 2) * 2 - 1))
			_blob(fp, Vector3(0.22, 0.17, 0.22), C_WHITE, Color(0.36, 0.66, 0.32), 1.0)
			_blob(fp + Vector3(0, 0.12, 0), Vector3(0.08, 0.06, 0.08), C_WHITE, [Color(0.95, 0.3, 0.35), Color(1.0, 0.85, 0.3), Color(0.95, 0.95, 1.0), Color(0.75, 0.45, 0.9)][k])
		_solid(p + Vector3(0, 0.2, 0), Vector3(1.9, 0.4, 0.9))
