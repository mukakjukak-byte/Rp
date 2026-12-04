extends SceneTree
## Общие инструменты для моделей зданий (вилла, вокзал...): сетка из квадов с атласом, коробки, призмы,
## плитки, скаты крыш, коллизии и сохранение сцены. Скрипт здания: extends "res://tools/kit/build_kit.gd".

var UV: Dictionary
var _st: SurfaceTool
var _xf := Transform3D.IDENTITY     # для повёрнутых деталей
var _shapes := []                   # коллизии: [центр, размер, базис]

func kit_begin(uv_path: String) -> void:
	UV = JSON.parse_string(FileAccess.get_file_as_string(uv_path))
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)

## Сохраняет модель: одна сетка с одним материалом (атлас) + StaticBody со всеми коллизиями.
func kit_save(name: String, tex_path: String, out_path: String, meta := {}) -> void:
	_st.index()
	var mesh := _st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(tex_path)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.resource_name = name
	mesh.surface_set_material(0, mat)
	var root := Node3D.new()
	root.name = name
	for k in meta:
		root.set_meta(k, meta[k])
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
	print(name, ": ", error_string(ResourceSaver.save(ps, out_path)), ", треугольников ", mesh.get_faces().size() / 3, ", коллизий ", _shapes.size())

func R(name: String, f := Rect2(0, 0, 1, 1)) -> Rect2:
	var r: Array = UV[name]
	var w: float = r[2] - r[0]
	var h: float = r[3] - r[1]
	return Rect2(r[0] + w * f.position.x, r[1] + h * f.position.y, w * f.size.x, h * f.size.y)

func _col(c: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	_shapes.append([_xf * c, size, _xf.basis * basis])

## Плоский прямоугольник на высоте y, лицом вверх, плитками tile м.
func _tflat(r: Rect2, y: float, reg: Rect2, tile: float) -> void:
	_tquad(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y), reg, tile, tile, Vector3.UP)

## Скат крыши полосами (черепица рядами, без растяжки по высоте). bl, br — свес, tr, tl — конёк.
func _roof(bl: Vector3, br: Vector3, tr: Vector3, tl: Vector3, out: Vector3, reg_name := "roof", row := 1.28) -> void:
	var slant := bl.lerp(br, 0.5).distance_to(tl.lerp(tr, 0.5))
	var n := maxi(1, roundi(slant / row))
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
			_q(a.lerp(b, u0), a.lerp(b, u1), d.lerp(c, u1), d.lerp(c, u0), R(reg_name, Rect2(0, 0, 1, 0.5)), out)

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
