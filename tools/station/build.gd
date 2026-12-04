extends "res://tools/kit/build_kit.gd"
## Мультяшный вокзал «Central Station»: кирпичный зал со сводчатой кровлей и веерным витражом,
## башня с часами, два крыла, платформа под навесом, путь с поездом. Фасад +Z, участок 35 x 35 м.
## Текстуры — tools/station/paint.py. godot --headless -s tools/station/build.gd -> assets/parts/station.tscn

const HW := 12.0     # полуширина зала
const HZ0 := -6.0
const HZ1 := 6.0
const HH := 9.0      # высота стен зала
const RISE := 6.0    # подъём свода

func _init() -> void:
	kit_begin("res://tools/station/uv.json")
	_hall()
	_wings()
	_tower(Vector3(-14.6, 0, 3.0))
	_front()
	_platform()
	kit_save("station", "res://assets/models/city/station.png", "res://assets/parts/station.tscn")
	quit()

func _hall() -> void:
	_tbox(Vector3(0, 0.25, 0), Vector3(HW * 2 + 0.3, 0.5, HZ1 - HZ0 + 0.3), R("stone"), 1.0, R("stone"))
	# фасад и тыл: по 3 секции 8 x 9 м
	for zz in [HZ1, HZ0]:
		var out := Vector3(0, 0, 1 if zz > 0 else -1)
		for i in 3:
			var x0 := -HW + i * 8.0
			var reg := R("hall_door" if i == 1 else "hall_bay")
			if zz > 0:
				_q(Vector3(x0, HH, zz), Vector3(x0 + 8, HH, zz), Vector3(x0 + 8, 0, zz), Vector3(x0, 0, zz), reg, out)
			else:
				_q(Vector3(x0 + 8, HH, zz), Vector3(x0, HH, zz), Vector3(x0, 0, zz), Vector3(x0 + 8, 0, zz), reg, out)
	for sx in [-1.0, 1.0]:
		var x: float = sx * HW
		_tquad(Vector3(x, HH, HZ1 if sx > 0 else HZ0), Vector3(x, HH, HZ0 if sx > 0 else HZ1), Vector3(x, 0, HZ0 if sx > 0 else HZ1), Vector3(x, 0, HZ1 if sx > 0 else HZ0), R("brick"), 2.56, 2.56, Vector3(sx, 0, 0))
	_box(Vector3(0, HH + 0.15, 0), Vector3(HW * 2 + 0.6, 0.3, HZ1 - HZ0 + 0.6), {"side": R("sw_cream"), "top": R("sw_cream")})
	# свод: полуэллипс поперёк фасада, ось вдоль z; фронтоны с веерным витражом
	var n := 12
	var e := 0.5
	var prof := []
	for i in n + 1:
		var a := PI * i / n
		prof.append(Vector2(-cos(a) * (HW + e), HH + 0.3 + sin(a) * RISE))
	for i in n:
		var p0: Vector2 = prof[i]
		var p1: Vector2 = prof[i + 1]
		var out := Vector3((p0.x + p1.x) / 2, ((p0.y + p1.y) / 2 - HH) * 2.0, 0).normalized()
		var zf := HZ1 + e
		var zb := HZ0 - e
		_tquad(Vector3(p0.x, p0.y, zf), Vector3(p1.x, p1.y, zf), Vector3(p1.x, p1.y, zb), Vector3(p0.x, p0.y, zb), R("roof"), 2.56, 2.56, out)
		_q(Vector3(p0.x, p0.y, zb), Vector3(p1.x, p1.y, zb), Vector3(p1.x, p1.y, zf), Vector3(p0.x, p0.y, zf), R("sw_cream"), -out)
	var g := R("gable")
	for zz in [HZ1, HZ0]:
		var out := Vector3(0, 0, 1 if zz > 0 else -1)
		var c := Vector3(0, HH + 0.3, zz)
		for i in n:
			var a0 := PI * i / n
			var a1 := PI * (i + 1) / n
			var p0 := Vector3(-cos(a0) * HW, HH + 0.3 + sin(a0) * (RISE - 0.3), zz)
			var p1 := Vector3(-cos(a1) * HW, HH + 0.3 + sin(a1) * (RISE - 0.3), zz)
			var uv := func(p: Vector3): return Vector2(g.position.x + g.size.x * (p.x + HW) / (2 * HW), g.position.y + g.size.y * (1.0 - (p.y - HH - 0.3) / (RISE - 0.3)))
			_tri(c, p0, p1, uv.call(c), uv.call(p0), uv.call(p1), out)
		# белая арка-обрамление фронтона
		for i in n:
			var a0 := PI * i / n
			var a1 := PI * (i + 1) / n
			var m := (a0 + a1) / 2
			var pm := Vector3(-cos(m) * HW, HH + 0.3 + sin(m) * (RISE - 0.15), zz + out.z * 0.12)
			var seg := Vector2(-cos(a1) * HW + cos(a0) * HW, sin(a1) * (RISE - 0.3) - sin(a0) * (RISE - 0.3))
			_xf = Transform3D(Basis(Vector3(0, 0, 1), atan2(seg.y, seg.x)), pm)
			_box(Vector3.ZERO, Vector3(seg.length() + 0.12, 0.3, 0.24), {"side": R("sw_cream")})
			_xf = Transform3D.IDENTITY
	_col(Vector3(0, HH / 2, 0), Vector3(HW * 2, HH, HZ1 - HZ0))
	_col(Vector3(0, HH + RISE / 2, 0), Vector3(HW * 1.6, RISE, HZ1 - HZ0))

func _wings() -> void:
	var h := 7.0
	for sx in [-1.0, 1.0]:
		var xi: float = sx * HW
		var xo: float = sx * 17.2
		var z0 := -4.5
		var z1 := 4.8
		# фасад крыла (2 секции x 2 этажа), бок (4 x 2), тыл
		for f in 2:
			var y0 := f * 3.5
			var y1 := y0 + 3.5
			_wbays(Vector3(minf(xi, xo), 0, z1), Vector3(maxf(xi, xo), 0, z1), 2, y0, y1, Vector3(0, 0, 1))
			if sx > 0:
				_wbays(Vector3(xo, 0, z1), Vector3(xo, 0, z0), 4, y0, y1, Vector3(1, 0, 0))
			else:
				_wbays(Vector3(xo, 0, z0), Vector3(xo, 0, z1), 4, y0, y1, Vector3(-1, 0, 0))
			_wbays(Vector3(maxf(xi, xo), 0, z0), Vector3(minf(xi, xo), 0, z0), 2, y0, y1, Vector3(0, 0, -1))
		var cx: float = (xi + xo) / 2
		_box(Vector3(cx, h + 0.2, (z0 + z1) / 2), Vector3(absf(xo - xi) + 0.5, 0.4, z1 - z0 + 0.5), {"side": R("sw_cream"), "top": R("sw_grey")})
		_box(Vector3(cx, 3.5, (z0 + z1) / 2), Vector3(absf(xo - xi) + 0.2, 0.18, z1 - z0 + 0.2), {"side": R("sw_cream")})
		_tbox(Vector3(cx, 0.25, (z0 + z1) / 2), Vector3(absf(xo - xi) + 0.3, 0.5, z1 - z0 + 0.3), R("stone"), 1.0, R("stone"))
		for zc in [z0, z1]:
			_box(Vector3(xo, h / 2, zc), Vector3(0.45, h, 0.45), {"side": R("sw_cream")})
		_col(Vector3(cx, h / 2, (z0 + z1) / 2), Vector3(absf(xo - xi), h, z1 - z0))

func _wbays(p0: Vector3, p1: Vector3, nb: int, y0: float, y1: float, out: Vector3) -> void:
	var t := (p1 - p0) / nb
	for i in nb:
		var a := p0 + t * i
		var b := a + t
		var lit := (int(a.x * 3 + a.z * 7 + y0) % 3) == 0
		_q(a + Vector3(0, y1, 0), b + Vector3(0, y1, 0), b + Vector3(0, y0, 0), a + Vector3(0, y0, 0), R("wing_1" if lit else "wing_0"), out)

func _tower(c: Vector3) -> void:
	var w := 4.2
	var h := 17.5
	var hw := w / 2
	# стены башни секциями по 3.5 м, часы сверху на 4 сторонах
	for f in 5:
		var y0 := f * 3.5
		var y1 := y0 + 3.5
		_side4(c, hw, y0, y1, R("tower"))
	_box(c + Vector3(0, h + 0.15, 0), Vector3(w + 0.5, 0.3, w + 0.5), {"side": R("sw_cream")})
	var cy := h + 0.3 + 1.6
	_side4(c, hw, h + 0.3, h + 0.3 + 3.2, R("sw_brick"))
	for k in 4:
		var yaw := PI / 2 * k
		_xf = Transform3D(Basis(Vector3.UP, yaw), c)
		_q(Vector3(-1.4, cy + 1.4, hw + 0.03), Vector3(1.4, cy + 1.4, hw + 0.03), Vector3(1.4, cy - 1.4, hw + 0.03), Vector3(-1.4, cy - 1.4, hw + 0.03), R("clock"), Vector3(0, 0, 1))
		_xf = Transform3D.IDENTITY
	_box(c + Vector3(0, h + 3.65, 0), Vector3(w + 0.6, 0.3, w + 0.6), {"side": R("sw_cream")})
	# шатёр и золотой шпиль
	var b := h + 3.8
	var top := c + Vector3(0, b + 4.2, 0)
	var corners := [Vector3(-hw - 0.3, b, hw + 0.3), Vector3(hw + 0.3, b, hw + 0.3), Vector3(hw + 0.3, b, -hw - 0.3), Vector3(-hw - 0.3, b, -hw - 0.3)]
	var rr := R("roof")
	for k in 4:
		var p0: Vector3 = c + corners[k]
		var p1: Vector3 = c + corners[(k + 1) % 4]
		_tri(p0, p1, top, Vector2(rr.position.x, rr.end.y), rr.end, Vector2(rr.get_center().x, rr.position.y), ((p0 + p1) / 2 - c - Vector3(0, b, 0)).normalized() + Vector3(0, 0.6, 0))
	_box(top + Vector3(0, 0.6, 0), Vector3(0.14, 1.4, 0.14), {"side": R("sw_gold")})
	_box(top + Vector3(0, 1.4, 0), Vector3(0.36, 0.36, 0.36), {"side": R("sw_gold")})
	_col(c + Vector3(0, (h + 3.8) / 2, 0), Vector3(w, h + 3.8, w))

func _side4(c: Vector3, hw: float, y0: float, y1: float, r: Rect2) -> void:
	for k in 4:
		_xf = Transform3D(Basis(Vector3.UP, PI / 2 * k), c)
		_q(Vector3(-hw, y1, hw), Vector3(hw, y1, hw), Vector3(hw, y0, hw), Vector3(-hw, y0, hw), r, Vector3(0, 0, 1))
		_xf = Transform3D.IDENTITY

func _front() -> void:
	# ступени, стеклянный козырёк на колоннах, вывеска
	for k in 2:
		_tbox(Vector3(0, 0.25 - k * 0.125, HZ1 + 0.45 + k * 0.5), Vector3(9.0, 0.5 - k * 0.25, 0.5), R("stone"), 1.0, R("stone"))
	_box(Vector3(0, 4.0, HZ1 + 1.6), Vector3(9.0, 0.25, 3.2), {"side": R("sw_teal_d"), "top": R("sw_glass"), "bottom": R("sw_white")})
	for x in [-4.2, 4.2]:
		_box(Vector3(x, 2.0, HZ1 + 3.0), Vector3(0.22, 4.0, 0.22), {"side": R("sw_iron")})
		_col(Vector3(x, 2.0, HZ1 + 3.0), Vector3(0.3, 4.0, 0.3))
	_box(Vector3(0, 4.85, HZ1 + 0.2), Vector3(10.0, 1.3, 0.2), {"front": R("sign"), "side": R("sw_teal_d")})
	_col(Vector3(0, 0.25, HZ1 + 0.7), Vector3(9.0, 0.5, 1.0))
	# фонари на площади
	for x in [-9.0, 9.0, -4.5, 4.5]:
		var p := Vector3(x, 0, HZ1 + (8.0 if absf(x) > 6 else 9.5))
		_prism(p, 0.18, 0.0, 0.3, 8, R("sw_iron"), R("sw_iron"))
		_prism(p, 0.07, 0.3, 3.4, 6, R("sw_iron"), R("sw_iron"))
		_box(p + Vector3(0, 3.65, 0), Vector3(0.36, 0.5, 0.36), {"side": R("lamp"), "top": R("sw_iron"), "bottom": R("sw_iron")})
		_box(p + Vector3(0, 3.96, 0), Vector3(0.5, 0.12, 0.5), {"side": R("sw_iron")})
		_col(p + Vector3(0, 1.7, 0), Vector3(0.3, 3.4, 0.3))

func _platform() -> void:
	var x0 := -17.4
	var x1 := 17.4
	var pz0 := -13.2
	var pz1 := -6.0
	var ph := 0.9
	# платформа: плитка сверху, жёлтый край к путям
	_tbox(Vector3(0, ph / 2, (pz0 + pz1) / 2), Vector3(x1 - x0, ph, pz1 - pz0), R("stone"), 1.0, R("platform"))
	_tquad(Vector3(x0, ph + 0.005, pz0 + 0.64), Vector3(x1, ph + 0.005, pz0 + 0.64), Vector3(x1, ph + 0.005, pz0), Vector3(x0, ph + 0.005, pz0), R("edge"), 2.56, 0.64, Vector3.UP)
	_col(Vector3(0, ph / 2, (pz0 + pz1) / 2), Vector3(x1 - x0, ph, pz1 - pz0))
	# пандусы с торцов платформы (подняться с земли)
	for sx in [-1.0, 1.0]:
		pass
	# навес на колоннах
	for i in 6:
		var x := -15.0 + i * 6.0
		_prism(Vector3(x, 0, -9.6), 0.16, ph, ph + 4.0, 8, R("sw_teal_d"), R("sw_teal_d"))
		_col(Vector3(x, ph + 2.0, -9.6), Vector3(0.35, 4.0, 0.35))
	_box(Vector3(0, ph + 4.0, -9.6), Vector3(x1 - x0, 0.25, 0.3), {"side": R("sw_teal_d")})
	var yr := ph + 4.1
	_roof(Vector3(x0, yr, -13.8), Vector3(x1, yr, -13.8), Vector3(x1, yr + 1.2, -9.6), Vector3(x0, yr + 1.2, -9.6), Vector3(0, 1, -0.3), "roof", 2.56)
	_roof(Vector3(x1, yr, -5.8), Vector3(x0, yr, -5.8), Vector3(x0, yr + 1.2, -9.6), Vector3(x1, yr + 1.2, -9.6), Vector3(0, 1, 0.3), "roof", 2.56)
	_q(Vector3(x0, yr, -13.8), Vector3(x1, yr, -13.8), Vector3(x1, yr + 1.2, -9.6), Vector3(x0, yr + 1.2, -9.6), R("sw_white"), Vector3(0, -1, 0.3))
	_q(Vector3(x1, yr, -5.8), Vector3(x0, yr, -5.8), Vector3(x0, yr + 1.2, -9.6), Vector3(x1, yr + 1.2, -9.6), R("sw_white"), Vector3(0, -1, -0.3))
	# скамейки на платформе
	for x in [-12.0, -3.0, 3.0, 12.0]:
		_box(Vector3(x, ph + 0.45, -8.2), Vector3(2.0, 0.1, 0.5), {"side": R("sw_iron"), "top": R("sw_brick")})
		_box(Vector3(x, ph + 0.75, -7.95), Vector3(2.0, 0.5, 0.08), {"side": R("sw_brick")})
		for dx in [-0.8, 0.8]:
			_box(Vector3(x + dx, ph + 0.2, -8.2), Vector3(0.08, 0.4, 0.45), {"side": R("sw_iron")})
		_col(Vector3(x, ph + 0.5, -8.1), Vector3(2.0, 1.0, 0.6))
	# путь: щебень со шпалами, рельсы, упоры
	var tz := -15.6
	_tquad(Vector3(x0, 0.06, tz - 1.8), Vector3(x1, 0.06, tz - 1.8), Vector3(x1, 0.06, tz + 1.8), Vector3(x0, 0.06, tz + 1.8), R("track"), 2.56, 2.56, Vector3.UP)
	for dz in [-0.72, 0.72]:
		_box(Vector3(0, 0.16, tz + dz), Vector3(x1 - x0, 0.14, 0.1), {"side": R("sw_rail"), "top": R("sw_metal")})
	for sx in [-1.0, 1.0]:
		var bx: float = sx * 17.0
		_box(Vector3(bx, 0.55, tz), Vector3(0.5, 1.1, 2.6), {"side": R("bufstop"), "top": R("sw_iron")})
		_col(Vector3(bx, 0.55, tz), Vector3(0.5, 1.1, 2.6))
	# поезд: локомотив + 2 вагона
	_car(Vector3(10.8, 0, tz), 10.0, "loco", true)
	_car(Vector3(-1.4, 0, tz), 12.0, "wagon_r", false)
	_car(Vector3(-14.0, 0, tz), 12.0, "wagon_b", false)

func _car(c: Vector3, len: float, side_r: String, loco: bool) -> void:
	var w := 2.9
	var y0 := 0.75
	var h := 3.0 if not loco else 3.2
	var hl := len / 2 - 0.2
	var s := R(side_r)
	_q(Vector3(c.x - hl, y0 + h, c.z + w / 2), Vector3(c.x + hl, y0 + h, c.z + w / 2), Vector3(c.x + hl, y0, c.z + w / 2), Vector3(c.x - hl, y0, c.z + w / 2), s, Vector3(0, 0, 1))
	_q(Vector3(c.x + hl, y0 + h, c.z - w / 2), Vector3(c.x - hl, y0 + h, c.z - w / 2), Vector3(c.x - hl, y0, c.z - w / 2), Vector3(c.x + hl, y0, c.z - w / 2), s, Vector3(0, 0, -1))
	var endr := R("loco_front") if loco else R("sw_dark")
	_q(Vector3(c.x + hl, y0 + h, c.z + w / 2), Vector3(c.x + hl, y0 + h, c.z - w / 2), Vector3(c.x + hl, y0, c.z - w / 2), Vector3(c.x + hl, y0, c.z + w / 2), endr, Vector3(1, 0, 0))
	_q(Vector3(c.x - hl, y0 + h, c.z - w / 2), Vector3(c.x - hl, y0 + h, c.z + w / 2), Vector3(c.x - hl, y0, c.z + w / 2), Vector3(c.x - hl, y0, c.z - w / 2), R("sw_dark"), Vector3(-1, 0, 0))
	# крыша-полукруг
	var col := "sw_white" if not loco else "sw_red"
	var n := 5
	for i in n:
		var a0 := PI * i / n
		var a1 := PI * (i + 1) / n
		var p0 := Vector2(cos(a0) * w / 2, sin(a0) * 0.45)
		var p1 := Vector2(cos(a1) * w / 2, sin(a1) * 0.45)
		var out := Vector3(0, (p0.y + p1.y), (p0.x + p1.x))
		_q(Vector3(c.x - hl, y0 + h + p0.y, c.z + p0.x), Vector3(c.x + hl, y0 + h + p0.y, c.z + p0.x), Vector3(c.x + hl, y0 + h + p1.y, c.z + p1.x), Vector3(c.x - hl, y0 + h + p1.y, c.z + p1.x), R(col), out)
		for ex in [-1.0, 1.0]:
			_tri(Vector3(c.x + ex * hl, y0 + h, c.z), Vector3(c.x + ex * hl, y0 + h + p0.y, c.z + p0.x), Vector3(c.x + ex * hl, y0 + h + p1.y, c.z + p1.x), R(col).get_center(), R(col).get_center(), R(col).get_center(), Vector3(ex, 0, 0))
	# тележки и колёса
	for bx in [-hl + 1.6, hl - 1.6]:
		_box(Vector3(c.x + bx, 0.45, c.z), Vector3(2.4, 0.4, w - 0.3), {"side": R("sw_dark")})
		for wx in [-0.65, 0.65]:
			for wz in [-1.0, 1.0]:
				_prism_between(Vector3(c.x + bx + wx, 0.45, c.z + wz * 0.72 - 0.08 * wz), Vector3(c.x + bx + wx, 0.45, c.z + wz * 0.72 + 0.12 * wz), 0.42, 10, R("sw_wheel"))
	if loco:
		_box(Vector3(c.x - 1.0, y0 + h + 0.7, c.z), Vector3(1.2, 0.6, 1.4), {"side": R("sw_iron"), "top": R("sw_dark")})
	_col(Vector3(c.x, (y0 + h) / 2 + 0.2, c.z), Vector3(len - 0.4, y0 + h, w))
