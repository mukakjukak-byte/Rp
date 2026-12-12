extends RefCounted
## Генератор зданий нового города: сетка из модулей 3x3 м, текстуры — атлас tools/city2/paint.py,
## материал — assets/shaders/bgen.gdshader (UV — в модулях, UV2 — ячейка атласа, COLOR — цвет дома).
## Локальные координаты здания: фасад смотрит в +Z, x — вдоль фасада (центр в 0), низ — y = 0.
## Каждая функция типа здания дописывает геометрию в текущий SurfaceTool и коробки коллизии в cols.

const ATLAS := "res://assets/textures/bgen_atlas.png"
const SHADER := "res://assets/shaders/bgen.gdshader"
const FH := 3.0          # высота этажа и ширина модуля, м

var cells := {}          # имя ячейки -> индекс
var signs := {}          # текст вывески -> [ячейка, полоса]
var st: SurfaceTool
var cols: Array = []     # [Transform3D, size]
var tris := 0
static var _mat: ShaderMaterial

func _init() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/city2/cells.json"))
	cells = j.cells
	signs = j.signs

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load(SHADER)
		_mat.set_shader_parameter("atlas", load(ATLAS))
	return _mat

func begin() -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cols = []

func commit() -> ArrayMesh:
	st.index()
	st.generate_tangents() if false else null
	var m := st.commit()
	return m

func _cell(name: String) -> Vector2:
	var i: int = int(cells[name])
	return Vector2(i % 8, i / 8)

## Четырёхугольник a(низ-лево) b(низ-право) c(верх-право) d(верх-лево), смотрит туда, откуда обход против часовой.
## uv0 — UV в точке d (верх-лево), uv1 — в точке b (низ-право), в модулях.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, cell: String, uv0: Vector2, uv1: Vector2, col := Color.WHITE) -> void:
	var n := (b - a).cross(d - a).normalized()
	var c2 := _cell(cell)
	var uvs := [Vector2(uv0.x, uv1.y), uv1, Vector2(uv1.x, uv0.y), uv0]
	var vs := [a, b, c, d]
	st.set_normal(n)
	st.set_color(col)
	st.set_uv2(c2)
	for k in [0, 2, 1, 0, 3, 2]:
		st.set_uv(uvs[k])
		st.add_vertex(vs[k])
	tris += 2

## Стена-прямоугольник: начало p (низ), направление вдоль r (единичный), нормаль задаёт порядок; ширина w, высота h.
## Текстура: u — по ширине в модулях (u0 смещение), v — сверху вниз; v_top — v верхнего края.
func wall(p: Vector3, r: Vector3, w: float, h: float, cell: String, col := Color.WHITE, u0 := 0.0, v_top := 0.0) -> void:
	var up := Vector3.UP * h
	quad(p, p + r * w, p + r * w + up, p + up, cell, Vector2(u0, v_top), Vector2(u0 + w / FH, v_top + h / FH), col)

## Ряд модулей одного этажа: names — ячейка на каждый модуль, подряд одинаковые склеиваются в один квад.
func row(p: Vector3, r: Vector3, names: Array, y: float, col := Color.WHITE, h := FH) -> void:
	var i := 0
	while i < names.size():
		var j := i
		while j + 1 < names.size() and names[j + 1] == names[i]:
			j += 1
		var n := j - i + 1
		if names[i] != "":
			wall(p + r * (i * FH) + Vector3.UP * y, r, n * FH, h, names[i], col, 0.0, (FH - h) / FH)
		i = j + 1

## Коробка (центр, размер), ячейки граней: {"side": ..., "top": ..., "bottom": ...}; UV по метрам/3.
func box(c: Vector3, s: Vector3, side: String, top := "", col := Color.WHITE, bottom := "", basis := Basis.IDENTITY, v_side := Vector2(-1, -1)) -> void:
	var h := s * 0.5
	var P := func(x: float, y: float, z: float) -> Vector3: return c + basis * Vector3(x * h.x, y * h.y, z * h.z)
	# боковые грани: +Z, -Z, +X, -X
	var faces := [
		[P.call(-1, -1, 1), P.call(1, -1, 1), P.call(1, 1, 1), P.call(-1, 1, 1), s.x],
		[P.call(1, -1, -1), P.call(-1, -1, -1), P.call(-1, 1, -1), P.call(1, 1, -1), s.x],
		[P.call(1, -1, 1), P.call(1, -1, -1), P.call(1, 1, -1), P.call(1, 1, 1), s.z],
		[P.call(-1, -1, -1), P.call(-1, -1, 1), P.call(-1, 1, 1), P.call(-1, 1, -1), s.z],
	]
	for f in faces:
		var vt := 1.0 - s.y / FH if v_side.x < 0 else v_side.x
		var vb := 1.0 if v_side.x < 0 else v_side.y
		quad(f[0], f[1], f[2], f[3], side, Vector2(0, vt), Vector2(f[4] / FH, vb), col)
	if top != "":
		quad(P.call(-1, 1, 1), P.call(1, 1, 1), P.call(1, 1, -1), P.call(-1, 1, -1), top, Vector2.ZERO, Vector2(s.x / FH, s.z / FH), col)
	if bottom != "":
		quad(P.call(-1, -1, -1), P.call(1, -1, -1), P.call(1, -1, 1), P.call(-1, -1, 1), bottom, Vector2.ZERO, Vector2(s.x / FH, s.z / FH), col)

func collide(c: Vector3, s: Vector3, basis := Basis.IDENTITY) -> void:
	cols.append([Transform3D(basis, c), s])

## Плоская крыша с парапетом: кровля, бортик по периметру (снаружи — «roof_edge»).
func flat_roof(w: float, d: float, y: float, wall_col: Color, par := 0.6) -> void:
	quad(Vector3(-w / 2, y, d / 2), Vector3(w / 2, y, d / 2), Vector3(w / 2, y, -d / 2), Vector3(-w / 2, y, -d / 2), "roof_flat", Vector2.ZERO, Vector2(w / FH, d / FH))
	var t := 0.25
	var vt := 1.0 - par / FH
	box(Vector3(0, y + par / 2, d / 2 - t / 2), Vector3(w, par, t), "roof_edge", "concrete", wall_col, "", Basis.IDENTITY, Vector2(vt, 1.0))
	box(Vector3(0, y + par / 2, -d / 2 + t / 2), Vector3(w, par, t), "roof_edge", "concrete", wall_col, "", Basis.IDENTITY, Vector2(vt, 1.0))
	box(Vector3(w / 2 - t / 2, y + par / 2, 0), Vector3(t, par, d - 2 * t), "roof_edge", "concrete", wall_col, "", Basis.IDENTITY, Vector2(vt, 1.0))
	box(Vector3(-w / 2 + t / 2, y + par / 2, 0), Vector3(t, par, d - 2 * t), "roof_edge", "concrete", wall_col, "", Basis.IDENTITY, Vector2(vt, 1.0))

## Четыре стены коробки: front/back/left/right — массивы этажей, каждый этаж — массив ячеек модулей.
func shell(w: float, d: float, floors: Array, back: Array, side: Array, col: Color) -> void:
	var nf := floors.size()
	for f in nf:
		var y := f * FH
		row(Vector3(-w / 2, 0, d / 2), Vector3.RIGHT, floors[f], y, col)
		row(Vector3(w / 2, 0, -d / 2), Vector3.LEFT, back[f], y, col)
		row(Vector3(w / 2, 0, d / 2), Vector3.FORWARD, side[f], y, col)
		row(Vector3(-w / 2, 0, -d / 2), Vector3.BACK, side[f], y, col)

func _sign_uv(txt: String) -> Array:
	var s: Array = signs[txt]
	var k: int = int(s[1])
	return [Vector2(int(s[0]) % 8, int(s[0]) / 8), Vector2(0.0, k / 3.0 + 0.004), Vector2(1.0, (k + 1) / 3.0 - 0.004)]

## Вывеска (короб 0.25 м) на фасаде: центр c, ширина w, высота h, нормаль +Z (по basis).
func signboard(txt: String, c: Vector3, w: float, h: float, basis := Basis.IDENTITY, on_bottom := false) -> void:
	var s: Array = _sign_uv(txt)
	# щит в пропорциях надписи (tools/city2/paint.py): буквы не растягиваются
	var asp := float((signs[txt] as Array)[2]) if (signs[txt] as Array).size() > 2 else 3.0
	if w / h > asp:
		w = h * asp
	else:
		h = w / asp
	if on_bottom:      # c — середина нижнего края щита (вывеска стоит на крыше)
		c += basis * Vector3(0, h / 2, 0)
	box(c - basis * Vector3(0, 0, 0.12), Vector3(w, h, 0.22), "metal", "metal", Color.WHITE, "", basis)
	var p := c + basis * Vector3(0, 0, 0.005)
	var a: Vector3 = p + basis * Vector3(-w / 2, -h / 2, 0)
	var b: Vector3 = p + basis * Vector3(w / 2, -h / 2, 0)
	var cc: Vector3 = p + basis * Vector3(w / 2, h / 2, 0)
	var d: Vector3 = p + basis * Vector3(-w / 2, h / 2, 0)
	var c2: Vector2 = s[0]
	var n := (b - a).cross(d - a).normalized()
	st.set_normal(n)
	st.set_color(Color(1, 1, 1, 0.0))   # светится
	st.set_uv2(c2)
	var uv0: Vector2 = s[1]
	var uv1: Vector2 = s[2]
	var uvs := [Vector2(uv0.x, uv1.y), uv1, Vector2(uv1.x, uv0.y), uv0]
	var vs := [a, b, cc, d]
	for k in [0, 2, 1, 0, 3, 2]:
		st.set_uv(uvs[k])
		st.add_vertex(vs[k])
	tris += 2

# ============================================================== панельный дом (9 этажей и т.п.)
## n — модулей по фасаду, entr — индексы модулей с подъездами, floors — этажей.
func panel(n: int, floors: int, col: Color, entr: Array, seed: int, depth := 12.0) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	var w := n * FH
	var d := depth
	var front := []
	var back := []
	var side := []
	var nd := int(round(d / FH))
	for f in floors:
		var fr := []
		var bk := []
		for i in n:
			if i in entr:
				fr.append("P_entrance" if f == 0 else "P_stair")
			else:
				fr.append("P_ground" if f == 0 else ("P_win2" if rng.randf() < 0.3 else "P_win"))
			bk.append("P_ground" if f == 0 else ("P_win2" if rng.randf() < 0.25 else "P_win"))
		front.append(fr); back.append(bk)
		var sd := []
		for i in nd:
			sd.append("P_win" if (i == nd / 2 and f > 0) else "P_blank")
		side.append(sd)
	shell(w, d, front, back, side, col)
	var H := floors * FH
	flat_roof(w, d, H, col)
	collide(Vector3(0, H / 2, 0), Vector3(w, H, d))
	# балконы: по два у каждого подъезда (лоджии по краям секции), с 2-го этажа
	var bal_col := col.lerp(Color.WHITE, 0.35)
	for i in n:
		if i in entr:
			continue
		var near := false
		for e in entr:
			if absi(i - int(e)) == 1:
				near = true
		if not near:
			continue
		var glazed := rng.randf() < 0.5
		for f in range(1, floors):
			var x := -w / 2 + (i + 0.5) * FH
			_balcony(Vector3(x, f * FH, d / 2), glazed and f % 3 != 0, bal_col)
	# подъезды: козырёк, крыльцо
	for e in entr:
		var x := -w / 2 + (int(e) + 0.5) * FH
		box(Vector3(x, 2.85, d / 2 + 0.7), Vector3(2.8, 0.16, 1.4), "concrete", "concrete", Color(0.95, 0.95, 0.95), "concrete")
		box(Vector3(x, 0.15, d / 2 + 0.7), Vector3(2.6, 0.3, 1.4), "concrete", "concrete", Color(0.88, 0.88, 0.88))
		collide(Vector3(x, 0.15, d / 2 + 0.7), Vector3(2.6, 0.3, 1.4))
		# лифтовая будка на крыше
		box(Vector3(x, H + 1.3, 0), Vector3(3.0, 2.6, 4.0), "P_blank", "roof_flat", col)
	# кондиционеры на заднем фасаде
	for k in n / 3:
		var x := -w / 2 + rng.randi_range(0, n - 1) * FH + 2.4
		var y := rng.randi_range(1, floors - 1) * FH + 1.2
		box(Vector3(x, y, -d / 2 - 0.2), Vector3(0.8, 0.55, 0.35), "ac_unit", "white", Color.WHITE, "", Basis.IDENTITY, Vector2(0.0, 1.0))

func _balcony(p: Vector3, glazed: bool, col: Color) -> void:
	# плита и фронт с перилами 1.1 м (или остеклённая лоджия до 2.9 м)
	box(p + Vector3(0, 0.08, 0.6), Vector3(2.9, 0.16, 1.2), "concrete", "concrete", Color(0.9, 0.9, 0.9), "concrete")
	var fh := 2.75 if glazed else 1.1
	var v0 := 1.0 - fh / FH
	box(p + Vector3(0, 0.16 + fh / 2, 1.16), Vector3(2.9, fh, 0.08), "P_balcony", "concrete", col, "", Basis.IDENTITY, Vector2(v0, 1.0))
	box(p + Vector3(-1.41, 0.16 + fh / 2, 0.6), Vector3(0.08, fh, 1.1), "P_balcony", "concrete", col, "", Basis.IDENTITY, Vector2(v0, 1.0))
	box(p + Vector3(1.41, 0.16 + fh / 2, 0.6), Vector3(0.08, fh, 1.1), "P_balcony", "concrete", col, "", Basis.IDENTITY, Vector2(v0, 1.0))

# ============================================================== хрущёвка 5 этажей
func khrush(n: int, col: Color, entr: Array, seed: int) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	var floors := 5
	var w := n * FH
	var d := 12.0
	var front := []; var back := []; var side := []
	for f in floors:
		var fr := []; var bk := []
		for i in n:
			if i in entr:
				fr.append("K_entrance" if f == 0 else "K_stair")
			else:
				fr.append("K_win2" if rng.randf() < 0.3 else "K_win")
			bk.append("K_win2" if rng.randf() < 0.3 else "K_win")
		front.append(fr); back.append(bk)
		side.append(["K_blank", "K_blank", "K_blank", "K_blank"])
	shell(w, d, front, back, side, col)
	var H := floors * FH
	flat_roof(w, d, H, col, 0.45)
	# цоколь — настоящая полоса
	box(Vector3(0, 0.2, 0), Vector3(w + 0.1, 0.4, d + 0.1), "concrete", "", Color(0.72, 0.7, 0.72))
	collide(Vector3(0, H / 2, 0), Vector3(w, H, d))
	for e in entr:
		var x := -w / 2 + (int(e) + 0.5) * FH
		box(Vector3(x, 2.75, d / 2 + 0.6), Vector3(2.2, 0.14, 1.2), "concrete", "concrete", Color(0.95, 0.95, 0.95), "concrete")
		box(Vector3(x, 0.15, d / 2 + 0.7), Vector3(2.2, 0.3, 1.4), "concrete", "concrete", Color(0.88, 0.88, 0.88))
		collide(Vector3(x, 0.15, d / 2 + 0.7), Vector3(2.2, 0.3, 1.4))
	# открытые балконы-«клетки» с металлическими перилами
	for i in n:
		if i in entr or (i % 3) != 1:
			continue
		for f in range(1, floors):
			var x := -w / 2 + (i + 0.5) * FH
			var p := Vector3(x, f * FH, d / 2)
			box(p + Vector3(0, 0.06, 0.5), Vector3(2.4, 0.12, 1.0), "concrete", "concrete", Color(0.9, 0.9, 0.9), "concrete")
			box(p + Vector3(0, 0.12 + 0.55, 0.97), Vector3(2.4, 1.1, 0.06), "railing", "", col, "", Basis.IDENTITY, Vector2(1.0 - 1.1 / FH, 1.0))

# ============================================================== кирпичный/штукатурный дом с магазинами внизу
## style: "B" (красный кирпич) или "S" (штукатурка, красится); shops — {модуль: вывеска}
func townhouse(n: int, floors: int, style: String, col: Color, shops: Dictionary, seed: int, depth := 12.0) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	var w := n * FH
	var d := depth
	var front := []; var back := []; var side := []
	var nd := int(round(d / FH))
	var door_i := n / 2
	for f in floors:
		var fr := []; var bk := []
		for i in n:
			if f == 0:
				if shops.has(i):
					fr.append(style + "_shop")
				elif i == door_i:
					fr.append(style + "_door")
				else:
					fr.append(style + "_win")
			else:
				fr.append(style + ("_win2" if rng.randf() < 0.3 else "_win"))
			bk.append(style + "_win" if f > 0 else style + "_blank")
		front.append(fr); back.append(bk)
		var sd := []
		for i in nd:
			sd.append(style + "_blank")
		side.append(sd)
	shell(w, d, front, back, side, col)
	var H := floors * FH
	# карниз: выступающий пояс
	box(Vector3(0, H + 0.25, 0.1), Vector3(w + 0.5, 0.5, d + 0.3), "band", "roof_flat", col.lerp(Color.WHITE, 0.6), "concrete", Basis.IDENTITY, Vector2(0.0, 0.5 / FH))
	flat_roof(w, d, H + 0.5, col.lerp(Color.WHITE, 0.6), 0.4)
	# межэтажный пояс над первым этажом
	box(Vector3(0, FH - 0.05, d / 2 + 0.06), Vector3(w + 0.1, 0.22, 0.14), "concrete", "concrete", col.lerp(Color.WHITE, 0.7))
	collide(Vector3(0, H / 2, 0), Vector3(w, H, d))
	for i in shops:
		var x := -w / 2 + (int(i) + 0.5) * FH
		signboard(shops[i], Vector3(x, 2.72, d / 2 + 0.25), 2.8, 0.7)

# ============================================================== офис (стекло)
func office(n: int, nd: int, floors: int, col: Color, seed: int, curtain := true) -> void:
	var w := n * FH
	var d := nd * FH
	var front := []; var back := []; var side := []
	var cell := "glass_curtain" if curtain else "glass_band"
	for f in floors:
		var fr := []; var bk := []; var sd := []
		for i in n:
			fr.append("glass_lobby" if (f == 0 and i == n / 2) else cell)
			bk.append(cell)
		for i in nd:
			sd.append(cell)
		front.append(fr); back.append(bk); side.append(sd)
	shell(w, d, front, back, side, col)
	var H := floors * FH
	flat_roof(w, d, H, col, 0.9)
	box(Vector3(0, H + 1.6, -d * 0.15), Vector3(w * 0.4, 3.2, d * 0.35), "composite", "roof_flat", col)
	box(Vector3(0, 3.2, d / 2 + 1.5), Vector3(7.0, 0.3, 3.0), "composite", "concrete", col, "concrete")
	collide(Vector3(0, H / 2, 0), Vector3(w, H, d))

# ============================================================== магазин/супермаркет/ТЦ (1–2 этажа)
func store(n: int, nd: int, floors: int, col: Color, txt: String, seed: int) -> void:
	var w := n * FH
	var d := nd * FH
	var front := []; var back := []; var side := []
	for f in floors:
		var fr := []; var bk := []; var sd := []
		for i in n:
			if f == 0:
				fr.append("shop_door" if i == n / 2 else ("shopfront" if absi(i - n / 2) <= 2 else "composite"))
				bk.append("service_door" if i == 1 else "composite")
			else:
				fr.append("composite")
				bk.append("composite")
		for i in nd:
			sd.append("composite")
		front.append(fr); back.append(bk); side.append(sd)
	shell(w, d, front, back, side, col)
	var H := floors * FH
	flat_roof(w, d, H, col, 1.2)
	# широкий козырёк над входом и вывеска на парапете
	box(Vector3(0, 2.95, d / 2 + 1.2), Vector3(w * 0.6, 0.25, 2.4), "composite", "composite", col, "white")
	signboard(txt, Vector3(0, H + 0.25, d / 2 + 0.2), minf(w * 0.75, 18.0), 2.4, Basis.IDENTITY, true)
	collide(Vector3(0, H / 2, 0), Vector3(w, H, d))

# ============================================================== автосалон: двухсветный стеклянный зал
func autosalon(n: int, nd: int, col: Color) -> void:
	var w := n * FH
	var d := nd * FH
	var hh := 7.0
	# фасад и бок со стороны площадки — стекло во всю высоту; зад — кассеты
	for side_i in 4:
		var r: Vector3; var p: Vector3; var len: float; var glassy: bool
		match side_i:
			0: p = Vector3(-w / 2, 0, d / 2); r = Vector3.RIGHT; len = w; glassy = true
			1: p = Vector3(w / 2, 0, -d / 2); r = Vector3.LEFT; len = w; glassy = false
			2: p = Vector3(w / 2, 0, d / 2); r = Vector3.FORWARD; len = d; glassy = true
			_: p = Vector3(-w / 2, 0, -d / 2); r = Vector3.BACK; len = d; glassy = false
		var cell := "showroom" if glassy else "composite"
		wall(p, r, len, hh, cell, col, 0.0, 1.0 - hh / FH)
	# стеклянный фасад изнутри: тот же квад, развёрнутый внутрь (видно из зала)
	wall(Vector3(w / 2, 0, d / 2 - 0.02), Vector3.LEFT, w, hh, "showroom", col, 0.0, 1.0 - hh / FH)
	wall(Vector3(w / 2 - 0.02, 0, -d / 2), Vector3.BACK, d, hh, "showroom", col, 0.0, 1.0 - hh / FH)
	# внутренняя задняя стена и пол зала
	wall(Vector3(-w / 2, 0, -d / 2 + 0.02), Vector3.RIGHT, w, hh, "white", Color(0.92, 0.94, 0.98), 0.0, 1.0 - hh / FH)
	wall(Vector3(-w / 2 + 0.02, 0, d / 2), Vector3.FORWARD, d, hh, "white", Color(0.92, 0.94, 0.98), 0.0, 1.0 - hh / FH)
	quad(Vector3(-w / 2, 0.03, d / 2), Vector3(w / 2, 0.03, d / 2), Vector3(w / 2, 0.03, -d / 2), Vector3(-w / 2, 0.03, -d / 2), "white", Vector2.ZERO, Vector2(w / FH, d / FH), Color(0.86, 0.88, 0.92))
	# потолок изнутри и кровля
	quad(Vector3(-w / 2, hh - 0.02, -d / 2), Vector3(w / 2, hh - 0.02, -d / 2), Vector3(w / 2, hh - 0.02, d / 2), Vector3(-w / 2, hh - 0.02, d / 2), "white", Vector2.ZERO, Vector2(w / FH, d / FH), Color(0.95, 0.95, 0.95))
	flat_roof(w, d, hh, col, 1.0)
	# портал-рамка входа и вывеска
	box(Vector3(0, hh + 1.6, d / 2 + 0.3), Vector3(w * 0.55, 2.2, 0.6), "composite", "composite", col)
	signboard("АВТОСАЛОН", Vector3(0, hh + 1.6, d / 2 + 0.62), w * 0.48, 1.7)
	# колонны-ребра по фасаду
	for i in n / 2 + 1:
		var x := -w / 2 + i * 2.0 * FH
		box(Vector3(clampf(x, -w / 2 + 0.2, w / 2 - 0.2), hh / 2, d / 2 + 0.1), Vector3(0.35, hh, 0.35), "composite", "composite", col)
	# коллизия: стены по периметру (внутрь можно зайти через проём в центре фасада)
	var t := 0.3
	collide(Vector3(0, hh / 2, -d / 2), Vector3(w, hh, t))
	collide(Vector3(-w / 2, hh / 2, 0), Vector3(t, hh, d))
	collide(Vector3(w / 2, hh / 2, 0), Vector3(t, hh, d))
	var gap := 4.0
	collide(Vector3(-(w + gap) / 4, hh / 2, d / 2), Vector3((w - gap) / 2, hh, t))
	collide(Vector3((w + gap) / 4, hh / 2, d / 2), Vector3((w - gap) / 2, hh, t))
	collide(Vector3(0, hh + 0.5, 0), Vector3(w, 1.0, d))

# ============================================================== гаражный ряд
func garages(n: int, colors: Array, seed: int) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	var w := n * FH
	var d := 6.0
	var h := 2.9
	for i in n:
		var c: Color = colors[rng.randi_range(0, colors.size() - 1)]
		wall(Vector3(-w / 2 + i * FH, 0, d / 2), Vector3.RIGHT, FH, h, "garage_door", c, 0.0, 1.0 - h / FH)
	wall(Vector3(w / 2, 0, -d / 2), Vector3.LEFT, w, h, "garage_wall", Color.WHITE, 0.0, 1.0 - h / FH)
	wall(Vector3(w / 2, 0, d / 2), Vector3.FORWARD, d, h, "garage_wall", Color.WHITE, 0.0, 1.0 - h / FH)
	wall(Vector3(-w / 2, 0, -d / 2), Vector3.BACK, d, h, "garage_wall", Color.WHITE, 0.0, 1.0 - h / FH)
	# крыша с напуском вперёд (рубероид), торец — металл
	box(Vector3(0, h + 0.1, 0.25), Vector3(w + 0.3, 0.2, d + 0.7), "metal", "roof_flat", Color.WHITE, "metal")
	collide(Vector3(0, h / 2, 0), Vector3(w, h, d))

# ============================================================== склад/ангар
func warehouse(n: int, nd: int, col: Color, gates: int) -> void:
	var w := n * FH
	var d := nd * FH
	var h := 6.0
	var front := []
	for i in n:
		front.append("roller_gate" if (i % maxi(1, n / maxi(1, gates)) == 1) else "ribs")
	var p := Vector3(-w / 2, 0, d / 2)
	for f in 2:
		var names := front if f == 0 else []
		if f == 1:
			for i in n: names.append("ribs")
		row(p, Vector3.RIGHT, names, f * FH, col)
	wall(Vector3(w / 2, 0, -d / 2), Vector3.LEFT, w, h, "ribs", col, 0.0, 1.0 - h / FH)
	# торцы с двускатным фронтоном
	var ridge := 2.0
	for s: float in [-1.0, 1.0]:
		var x := w / 2 * s
		var r := Vector3.FORWARD if s > 0 else Vector3.BACK
		var z0 := d / 2 if s > 0 else -d / 2
		wall(Vector3(x, 0, z0), r, d, h, "ribs", col, 0.0, 1.0 - h / FH)
		var a := Vector3(x, h, z0)
		var b := Vector3(x, h, -z0)
		var c := Vector3(x, h + ridge, 0)
		st.set_normal(Vector3(s, 0, 0)); st.set_color(col); st.set_uv2(_cell("ribs"))
		var vs := [a, b, c] if s > 0 else [b, a, c]
		var uvs := [Vector2(0, 1), Vector2(d / FH, 1), Vector2(d / FH / 2, 1 - ridge / FH)]
		for k in [0, 2, 1]:
			st.set_uv(uvs[k]); st.add_vertex(vs[k])
		tris += 1
	# скаты кровли
	for s: float in [-1.0, 1.0]:
		var e := Vector3(0, h - 0.1, (d / 2 + 0.4) * s)
		var top := Vector3(0, h + ridge, 0)
		var a := Vector3(-w / 2 - 0.3, e.y, e.z)
		var b := Vector3(w / 2 + 0.3, e.y, e.z)
		var c := Vector3(w / 2 + 0.3, top.y, 0)
		var dd := Vector3(-w / 2 - 0.3, top.y, 0)
		if s > 0:
			quad(a, b, c, dd, "roof_metal", Vector2.ZERO, Vector2(w / FH, (d / 2) / FH), Color(0.75, 0.78, 0.82))
		else:
			quad(b, a, dd, c, "roof_metal", Vector2.ZERO, Vector2(w / FH, (d / 2) / FH), Color(0.75, 0.78, 0.82))
	collide(Vector3(0, h / 2, 0), Vector3(w, h, d))

# ============================================================== частный дом
func house(n: int, nd: int, floors: int, col: Color, roof_col: Color, seed: int, tiles := true) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	var w := n * FH
	var d := nd * FH
	var front := []; var back := []; var side := []
	for f in floors:
		var fr := []; var bk := []; var sd := []
		for i in n:
			fr.append("H_door" if (f == 0 and i == n / 2) else "H_win")
			bk.append("H_win" if rng.randf() < 0.6 else "H_blank")
		for i in nd:
			sd.append("H_win" if i == nd / 2 else "H_blank")
		front.append(fr); back.append(bk); side.append(sd)
	# дом на кирпичном фундаменте 0.5 м
	box(Vector3(0, 0.25, 0), Vector3(w + 0.2, 0.5, d + 0.2), "brick", "", Color.WHITE)
	var base := Vector3(0, 0.5, 0)
	var nf := floors
	for f in nf:
		var y := 0.5 + f * FH
		row(Vector3(-w / 2, 0, d / 2), Vector3.RIGHT, front[f], y, col)
		row(Vector3(w / 2, 0, -d / 2), Vector3.LEFT, back[f], y, col)
		row(Vector3(w / 2, 0, d / 2), Vector3.FORWARD, side[f], y, col)
		row(Vector3(-w / 2, 0, -d / 2), Vector3.BACK, side[f], y, col)
	var H := 0.5 + nf * FH
	var ridge := d * 0.42
	var ov := 0.5
	# фронтоны
	for s: float in [-1.0, 1.0]:
		var x := w / 2 * s
		var a := Vector3(x, H, d / 2 * s)
		var b := Vector3(x, H, -d / 2 * s)
		var c := Vector3(x, H + ridge, 0)
		st.set_normal(Vector3(s, 0, 0)); st.set_color(col); st.set_uv2(_cell("H_blank"))
		var uvs := [Vector2(0, 1), Vector2(d / FH, 1), Vector2(d / FH / 2, 1 - ridge / FH)]
		var vs := [a, b, c]
		for k in [0, 2, 1]:
			st.set_uv(uvs[k]); st.add_vertex(vs[k])
		tris += 1
	var rc := "roof_tiles" if tiles else "roof_metal"
	var slope := Vector2(d / 2 + ov, ridge + ov * ridge / (d / 2)).length()
	for s: float in [-1.0, 1.0]:
		var e := Vector3(0, H - ov * ridge / (d / 2), (d / 2 + ov) * s)
		var a := Vector3(-w / 2 - ov, e.y, e.z)
		var b := Vector3(w / 2 + ov, e.y, e.z)
		var c := Vector3(w / 2 + ov, H + ridge, 0)
		var dd := Vector3(-w / 2 - ov, H + ridge, 0)
		var uv1 := Vector2((w + 2 * ov) / FH, slope / FH)
		if s > 0:
			quad(a, b, c, dd, rc, Vector2.ZERO, uv1, roof_col)
			quad(b, a, Vector3(-w / 2 - ov, H + ridge - 0.12, 0), Vector3(w / 2 + ov, H + ridge - 0.12, 0), "metal", Vector2.ZERO, Vector2(1, 0.3))
		else:
			quad(b, a, dd, c, rc, Vector2.ZERO, uv1, roof_col)
			quad(a, b, Vector3(w / 2 + ov, H + ridge - 0.12, 0), Vector3(-w / 2 - ov, H + ridge - 0.12, 0), "metal", Vector2.ZERO, Vector2(1, 0.3))
	# крыльцо с навесом
	var dx := -w / 2 + (n / 2 + 0.5) * FH
	box(Vector3(dx, 0.25, d / 2 + 0.9), Vector3(2.4, 0.5, 1.8), "concrete", "concrete", Color(0.85, 0.85, 0.85))
	box(Vector3(dx, 2.95, d / 2 + 0.9), Vector3(2.6, 0.12, 1.9), "metal", rc, roof_col, "white")
	for sx: float in [-1.1, 1.1]:
		box(Vector3(dx + sx, 1.7, d / 2 + 1.7), Vector3(0.14, 2.4, 0.14), "white", "", Color(0.95, 0.95, 0.95))
	box(Vector3(dx, 0.08, d / 2 + 2.05), Vector3(1.4, 0.16, 0.5), "concrete", "concrete", Color(0.85, 0.85, 0.85))
	# труба
	box(Vector3(w * 0.25, H + ridge * 0.7, -d * 0.12), Vector3(0.6, ridge * 0.9, 0.6), "brick", "metal", Color.WHITE)
	collide(Vector3(0, H / 2, 0), Vector3(w, H, d))
	collide(Vector3(dx, 0.25, d / 2 + 0.9), Vector3(2.4, 0.5, 1.8))
	collide(Vector3(dx, 0.08, d / 2 + 2.05), Vector3(1.4, 0.16, 0.5))

# ============================================================== админздание/школа: штукатурка, колонны, флаг
func civic(n: int, floors: int, col: Color, txt: String, seed: int, portico := true) -> void:
	var w := n * FH
	var d := 15.0
	var front := []; var back := []; var side := []
	for f in floors:
		var fr := []; var bk := []; var sd := []
		for i in n:
			fr.append("S_door" if (f == 0 and i == n / 2) else "A_win")
			bk.append("A_win")
		for i in 5:
			sd.append("A_win" if i % 2 == 1 else "S_blank")
		front.append(fr); back.append(bk); side.append(sd)
	shell(w, d, front, back, side, col)
	var H := floors * FH
	box(Vector3(0, H + 0.3, 0.1), Vector3(w + 0.6, 0.6, d + 0.4), "band", "roof_flat", col.lerp(Color.WHITE, 0.6), "concrete", Basis.IDENTITY, Vector2(0.0, 0.6 / FH))
	flat_roof(w, d, H + 0.6, col.lerp(Color.WHITE, 0.6), 0.5)
	collide(Vector3(0, H / 2, 0), Vector3(w, H, d))
	if portico:
		var pw := 5 * FH
		var ph := minf(H, 2 * FH)
		box(Vector3(0, ph + 0.25, d / 2 + 2.2), Vector3(pw + 0.6, 0.5, 4.6), "band", "roof_flat", col.lerp(Color.WHITE, 0.6), "white", Basis.IDENTITY, Vector2(0.0, 0.5 / FH))
		for i in 6:
			var x := -pw / 2 + i * pw / 5.0
			box(Vector3(x, ph / 2, d / 2 + 4.0), Vector3(0.6, ph, 0.6), "white", "", Color(0.97, 0.96, 0.93))
			collide(Vector3(x, ph / 2, d / 2 + 4.0), Vector3(0.6, ph, 0.6))
		box(Vector3(0, 0.15, d / 2 + 2.4), Vector3(pw + 1.0, 0.3, 4.8), "concrete", "concrete", Color(0.9, 0.9, 0.9))
		collide(Vector3(0, 0.15, d / 2 + 2.4), Vector3(pw + 1.0, 0.3, 4.8))
		signboard(txt, Vector3(0, ph + 0.5, d / 2 + 4.4), pw * 0.9, 2.0, Basis.IDENTITY, true)   # крупно, над портиком
	else:
		signboard(txt, Vector3(0, 3.7, d / 2 + 0.25), 12.0, 1.3)
	# флагшток
	box(Vector3(w / 2 - 2.0, H + 0.6 + 3.0, d / 2 - 1.0), Vector3(0.12, 6.0, 0.12), "white", "", Color(0.9, 0.9, 0.9))

# ============================================================== заборы
## Отрезок забора от a до b (локально, y = 0): kind — "concrete" (2.5 м, бетонные панели), "wood" (1.6 м),
## "prof" (2.0 м, профлист на столбах), "brick" (1.8 м кирпич).
func fence(a: Vector3, b: Vector3, kind: String, col := Color.WHITE, gate_at := -1.0) -> void:
	var v := b - a
	var L := v.length()
	if L < 0.1:
		return
	var r := v / L
	var nrm := r.cross(Vector3.UP)
	var h: float = {"concrete": 2.5, "wood": 1.6, "prof": 2.0, "brick": 1.8}[kind]
	var cell: String = {"concrete": "fence_concrete", "wood": "fence_wood", "prof": "fence_prof", "brick": "brick"}[kind]
	var t := 0.12 if kind != "brick" else 0.25
	var basis := Basis(r, Vector3.UP, -nrm)
	var segs := [[0.0, L]]
	if gate_at >= 0.0:
		segs = [[0.0, maxf(0.0, gate_at - 1.6)], [minf(L, gate_at + 1.6), L]]
	for s in segs:
		var l: float = s[1] - s[0]
		if l < 0.05:
			continue
		var c: Vector3 = a + r * ((float(s[0]) + float(s[1])) * 0.5) + Vector3.UP * h / 2
		box(c, Vector3(l, h, t), cell, "concrete" if kind != "wood" else "metal", col, "", basis, Vector2(1.0 - h / FH, 1.0))
		collide(c, Vector3(l, h, t + 0.1), basis)
	# столбы
	var step: float = {"concrete": 3.0, "wood": 2.5, "prof": 2.5, "brick": 3.0}[kind]
	var k := 0.0
	while k <= L + 0.01:
		var pc := a + r * k + Vector3.UP * (h + 0.1) / 2
		var ps := 0.25 if kind != "brick" else 0.45
		box(pc, Vector3(ps, h + 0.1, ps), "concrete" if kind == "concrete" else ("brick" if kind == "brick" else "metal"), "concrete" if kind != "wood" else "metal", Color(0.9, 0.9, 0.9) if kind == "concrete" else Color.WHITE, "", basis)
		k += step
