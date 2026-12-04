extends SceneTree
## Строит здания по рисунку пользователя: фасад и боковая стена — прямо из рисунка,
## объёмная вальмовая крыша (пекарня, ресторан), труба, карниз (фиолетовый дом).
## Данные — tools/ref/ref_buildings.json (tools/ref_buildings.py). Пишет assets/parts/ref_<имя>.tscn
## и размеры в assets/parts/sizes.json. Модель смотрит фасадом в +Z, низ — y = 0.
## godot --headless -s tools/make_ref_buildings.gd

const OVERHANG := 0.25

var _st: SurfaceTool

func _init() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/ref/ref_buildings.json"))
	var sizes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/parts/sizes.json"))
	for name: String in meta:
		var b: Dictionary = meta[name]
		var key: String = "ref_" + name
		var hw: float = float(b.w) / 2.0
		var hd: float = float(b.depth) / 2.0
		var h: float = b.h
		var f: Array = b.front
		var s: Array = b.side
		_st = SurfaceTool.new()
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# фасад
		_quad(Vector3(-hw, h, hd), Vector3(hw, h, hd), Vector3(hw, 0, hd), Vector3(-hw, 0, hd),
			Vector2(f[0], f[1]), Vector2(f[2], f[1]), Vector2(f[2], f[3]), Vector2(f[0], f[3]))
		# боковые стены — нарисованная боковая стена (ребро у фасада совпадает)
		_quad(Vector3(hw, h, hd), Vector3(hw, h, -hd), Vector3(hw, 0, -hd), Vector3(hw, 0, hd),
			Vector2(s[0], s[1]), Vector2(s[2], s[1]), Vector2(s[2], s[3]), Vector2(s[0], s[3]))
		_quad(Vector3(-hw, h, -hd), Vector3(-hw, h, hd), Vector3(-hw, 0, hd), Vector3(-hw, 0, -hd),
			Vector2(s[2], s[1]), Vector2(s[0], s[1]), Vector2(s[0], s[3]), Vector2(s[2], s[3]))
		_quad(Vector3(hw, h, -hd), Vector3(-hw, h, -hd), Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd),
			Vector2(s[0], s[1]), Vector2(s[2], s[1]), Vector2(s[2], s[3]), Vector2(s[0], s[3]))
		var top := h
		if b.has("roof"):
			top = _hip_roof(b, hw, hd, h)
		else:
			var c: Array = b.cornice
			var cuv := Rect2(c[0], c[1], c[2] - c[0], c[3] - c[1])
			_box(Vector3(0, h - 0.15, 0), Vector3(hw * 2 + 0.6, 0.3, hd * 2 + 0.6), cuv)          # карниз
			var mid: Vector2 = cuv.get_center()
			_quad(Vector3(-hw, h, -hd), Vector3(hw, h, -hd), Vector3(hw, h, hd), Vector3(-hw, h, hd), mid, mid, mid, mid)
		_st.index()
		var mesh := _st.commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://assets/models/city/%s.png" % key)
		mat.resource_name = key
		mesh.surface_set_material(0, mat)
		var root := Node3D.new()
		root.name = key
		var mi := MeshInstance3D.new()
		mi.name = "Mesh0"
		mi.mesh = mesh
		root.add_child(mi)
		mi.owner = root
		var body := StaticBody3D.new()
		body.name = "Body"
		root.add_child(body)
		body.owner = root
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var bs := BoxShape3D.new()
		bs.size = Vector3(hw * 2, h, hd * 2)
		cs.shape = bs
		cs.position.y = h / 2
		body.add_child(cs)
		cs.owner = root
		var ps := PackedScene.new()
		ps.pack(root)
		var err := ResourceSaver.save(ps, "res://assets/parts/%s.tscn" % key)
		sizes[key] = [snappedf(hw * 2, 0.01), snappedf(top, 0.01), snappedf(hd * 2, 0.01)]
		print("%s: %.1f x %.1f x %.1f м, %s" % [key, hw * 2, top, hd * 2, error_string(err)])
		root.free()
	var fa := FileAccess.open("res://assets/parts/sizes.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(sizes, "\t", true) + "\n")
	quit()

## Вальмовая крыша: передний скат — нарисованная крыша (трапеция рисунка), задний — тот же,
## боковые треугольники — черепица из середины рисунка. Возвращает высоту конька.
func _hip_roof(b: Dictionary, hw: float, hd: float, h: float) -> float:
	var r: Dictionary = b.roof
	var ex := hw + OVERHANG
	var ez := hd + OVERHANG
	var rh: float = r.h
	var rx := maxf(ex - maxf(float(r.ridge_inset), 0.3), 0.3)
	var e: Array = r.eave
	var g: Array = r.ridge
	var t: Array = r.tile
	var rl := Vector3(-rx, h + rh, 0)
	var rr := Vector3(rx, h + rh, 0)
	var fl := Vector3(-ex, h, ez)
	var fr := Vector3(ex, h, ez)
	var bl := Vector3(-ex, h, -ez)
	var br := Vector3(ex, h, -ez)
	var uv_rl := Vector2(g[0], g[1])
	var uv_rr := Vector2(g[2], g[3])
	var uv_el := Vector2(e[0], e[1])
	var uv_er := Vector2(e[2], e[3])
	_quad(rl, rr, fr, fl, uv_rl, uv_rr, uv_er, uv_el)            # передний скат
	_quad(rr, rl, bl, br, uv_rl, uv_rr, uv_er, uv_el)            # задний скат
	var tt := Vector2((t[0] + t[2]) / 2.0, t[1])
	var tl := Vector2(t[0], t[3])
	var tr := Vector2(t[2], t[3])
	_tri(rr, br, fr, tt, tr, tl)                                 # правый скат
	_tri(rl, fl, bl, tt, tr, tl)                                 # левый скат
	var mid := (tl + tr) * 0.5
	_quad(Vector3(-ex, h, ez), Vector3(ex, h, ez), Vector3(ex, h, -ez), Vector3(-ex, h, -ez), mid, mid, mid, mid)  # свес снизу
	if b.has("chimney"):
		var c: Dictionary = b.chimney
		var cu: Array = c.uv
		var cw: float = c.w
		_box(Vector3(float(c.x), h + rh * 0.5 + 0.35, ez * 0.25), Vector3(cw, rh + 0.7, cw),
			Rect2(cu[0], cu[1], cu[2] - cu[0], cu[3] - cu[1]))
	return h + rh

## Четырёхугольник a-b-c-d по часовой, если смотреть снаружи (левый верх, правый верх, правый низ, левый низ).
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	_tri(a, b, c, ua, ub, uc)
	_tri(a, c, d, ua, uc, ud)

func _tri(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	var n := (c - a).cross(b - a).normalized()
	for p in [[a, ua], [b, ub], [c, uc]]:
		_st.set_normal(n)
		_st.set_uv(p[1])
		_st.add_vertex(p[0])

## Коробка (труба, карниз): все грани — один участок рисунка.
func _box(center: Vector3, size: Vector3, r: Rect2) -> void:
	var hx := size.x / 2
	var hy := size.y / 2
	var hz := size.z / 2
	var u0 := r.position
	var u1 := Vector2(r.end.x, r.position.y)
	var u2 := r.end
	var u3 := Vector2(r.position.x, r.end.y)
	var c := center
	_quad(c + Vector3(-hx, hy, hz), c + Vector3(hx, hy, hz), c + Vector3(hx, -hy, hz), c + Vector3(-hx, -hy, hz), u0, u1, u2, u3)
	_quad(c + Vector3(hx, hy, -hz), c + Vector3(-hx, hy, -hz), c + Vector3(-hx, -hy, -hz), c + Vector3(hx, -hy, -hz), u0, u1, u2, u3)
	_quad(c + Vector3(hx, hy, hz), c + Vector3(hx, hy, -hz), c + Vector3(hx, -hy, -hz), c + Vector3(hx, -hy, hz), u0, u1, u2, u3)
	_quad(c + Vector3(-hx, hy, -hz), c + Vector3(-hx, hy, hz), c + Vector3(-hx, -hy, hz), c + Vector3(-hx, -hy, -hz), u0, u1, u2, u3)
	_quad(c + Vector3(-hx, hy, -hz), c + Vector3(hx, hy, -hz), c + Vector3(hx, hy, hz), c + Vector3(-hx, hy, hz), u0, u1, u2, u3)
	_quad(c + Vector3(-hx, -hy, hz), c + Vector3(hx, -hy, hz), c + Vector3(hx, -hy, -hz), c + Vector3(-hx, -hy, -hz), u0, u1, u2, u3)
