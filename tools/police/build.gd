extends SceneTree
## Мультяшный полицейский участок (образец): геометрия по текстурам tools/police/paint.py.
## godot --headless -s tools/police/build.gd  -> assets/parts/police_station.tscn
## Модель смотрит фасадом в +Z, низ — y = 0.

var UV: Dictionary
var _st: SurfaceTool

func R(name: String, f := Rect2(0, 0, 1, 1)) -> Rect2:
	var r: Array = UV[name]
	var w: float = r[2] - r[0]
	var h: float = r[3] - r[1]
	return Rect2(r[0] + w * f.position.x, r[1] + h * f.position.y, w * f.size.x, h * f.size.y)

func _init() -> void:
	UV = JSON.parse_string(FileAccess.get_file_as_string("res://tools/police/uv.json"))
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var H := 7.1
	# --- главный корпус 11 x 8 м
	_wall_box(Vector3(-5.5, 0, -4), Vector3(5.5, H, 4), {"front": R("front"), "back": R("back"), "left": R("side"), "right": R("side")})
	_box(Vector3(0, H + 0.2, 0), Vector3(11.5, 0.4, 8.5), {"side": R("sw_blue"), "top": R("roof"), "bottom": R("sw_white")})   # карниз-крыша
	_box(Vector3(0, H - 0.04, 0), Vector3(11.24, 0.1, 8.24), {"side": R("sw_white")})                                       # белый поясок
	# --- гараж 4 x 7 м
	var HW := 4.1
	_wall_box(Vector3(5.5, 0, -4), Vector3(9.5, HW, 3), {"front": R("wing_front"), "back": R("wing_side", Rect2(0, 0, 4.0 / 7.0, 1)), "right": R("wing_side")}, ["left"])
	_box(Vector3(7.55, HW + 0.18, -0.5), Vector3(4.3, 0.36, 7.4), {"side": R("sw_blue"), "top": R("roof"), "bottom": R("sw_white")})
	_box(Vector3(7.5, 3.72, 3.12), Vector3(0.6, 0.16, 0.24), {"side": R("lamp")})                                          # фонарь над воротами
	# --- портик: пол, ступени, колонны, козырёк, вывеска
	_box(Vector3(0, 0.16, 5.05), Vector3(6.2, 0.32, 2.1), {"side": R("sw_stone"), "top": R("sw_stone")})
	_box(Vector3(0, 0.08, 6.45), Vector3(5.2, 0.16, 0.7), {"side": R("sw_stone")})
	for sx in [-1.0, 1.0]:
		var cx: float = sx * 2.45
		_box(Vector3(cx, 0.32 + 1.33, 5.6), Vector3(0.46, 2.66, 0.46), {"side": R("sw_white")})
		_box(Vector3(cx, 0.32 + 0.12, 5.6), Vector3(0.62, 0.24, 0.62), {"side": R("sw_navy")})                         # база
		_box(Vector3(cx, 2.98 - 0.08, 5.6), Vector3(0.62, 0.16, 0.62), {"side": R("sw_navy")})                         # капитель
		_box(Vector3(sx * 1.6, 2.35, 4.17), Vector3(0.3, 0.46, 0.3), {"side": R("lamp")})                             # синие фонари
		_box(Vector3(sx * 1.6, 2.62, 4.17), Vector3(0.4, 0.08, 0.4), {"side": R("sw_navy")})
		_box(Vector3(sx * 1.6, 2.06, 4.1), Vector3(0.12, 0.14, 0.2), {"side": R("sw_navy")})
	_box(Vector3(0, 3.15, 5.0), Vector3(6.3, 0.34, 2.45), {"side": R("sw_blue"), "top": R("sw_white"), "bottom": R("sw_white")})
	_box(Vector3(0, 3.32 + 0.47, 5.95), Vector3(5.0, 0.94, 0.22), {"front": R("sign"), "side": R("sw_blue")})
	# --- фронтон со значком и флаг
	_box(Vector3(0, H + 0.4 + 0.75, 3.95), Vector3(4.8, 1.5, 0.5), {"front": R("badge"), "side": R("sw_cream"), "top": R("sw_blue")})
	_box(Vector3(0, H + 0.4 + 1.58, 3.95), Vector3(5.0, 0.16, 0.62), {"side": R("sw_blue")})
	_box(Vector3(0, H + 1.66 + 1.2, 3.95), Vector3(0.08, 2.4, 0.08), {"side": R("sw_metal")})
	_box(Vector3(0, H + 1.66 + 2.42, 3.95), Vector3(0.16, 0.16, 0.16), {"side": R("sw_gold")})
	_box(Vector3(0.64, H + 1.66 + 1.95, 3.95), Vector3(1.2, 0.7, 0.04), {"front": R("flag"), "back": R("flag"), "side": R("sw_blue")})
	# --- крыша: кондиционеры, антенна с красным огоньком
	_box(Vector3(-3.0, H + 0.4 + 0.4, -1.6), Vector3(1.3, 0.8, 0.95), {"side": R("sw_metal"), "top": R("sw_grey")})
	_box(Vector3(2.4, H + 0.4 + 0.35, -2.2), Vector3(1.0, 0.7, 0.8), {"side": R("sw_metal"), "top": R("sw_grey")})
	_box(Vector3(4.3, H + 0.4 + 1.6, -2.8), Vector3(0.12, 3.2, 0.12), {"side": R("sw_grey")})
	_box(Vector3(4.3, H + 0.4 + 3.25, -2.8), Vector3(0.24, 0.24, 0.24), {"side": R("sw_red")})
	_box(Vector3(4.3, H + 0.4 + 1.2, -2.8), Vector3(0.7, 0.06, 0.06), {"side": R("sw_grey")})
	# --- подоконники
	for cx in [-3.95, 3.95]:
		_sill(Vector3(cx, 0.85, 4.0), 1.5, Vector3(0, 0, 1))
		_awning(cx, 1.8, 4.0, 2.62)
	for cx in [-4.0, -1.35, 1.35, 4.0]:
		_sill(Vector3(cx, 4.25, 4.0), 1.3, Vector3(0, 0, 1))
		_sill(Vector3(cx, 4.25, -4.0), 1.3, Vector3(0, 0, -1))
	for cx in [-4.0, 1.35, 4.0]:
		_sill(Vector3(cx, 0.85, -4.0), 1.3, Vector3(0, 0, -1))
	for cz in [-2.6, 0.0, 2.6]:
		_sill(Vector3(-5.5, 0.85, cz), 1.4, Vector3(-1, 0, 0))
		_sill(Vector3(-5.5, 4.25, cz), 1.3, Vector3(-1, 0, 0))
		_sill(Vector3(5.5, 4.25, cz), 1.3, Vector3(1, 0, 0))
	for cz in [-1.8, 1.8]:
		_sill(Vector3(9.5, 1.4, -0.5 - cz), 1.2, Vector3(1, 0, 0))
	_st.index()
	_st.generate_tangents()
	var mesh := _st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/models/city/police_station.png")
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.resource_name = "police_station"
	mesh.surface_set_material(0, mat)
	var root := Node3D.new()
	root.name = "police_station"
	var mi := MeshInstance3D.new()
	mi.name = "Mesh0"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root
	var body := StaticBody3D.new()
	body.name = "Body"
	root.add_child(body)
	body.owner = root
	for b in [[Vector3(0, H / 2, 0), Vector3(11, H, 8)], [Vector3(7.5, HW / 2, -0.5), Vector3(4, HW, 7)],
			[Vector3(0, 0.16, 5.05), Vector3(6.2, 0.32, 2.1)], [Vector3(-2.45, 1.6, 5.6), Vector3(0.5, 3.2, 0.5)], [Vector3(2.45, 1.6, 5.6), Vector3(0.5, 3.2, 0.5)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[1]
		cs.shape = bs
		cs.position = b[0]
		body.add_child(cs)
		cs.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	print("police_station: ", error_string(ResourceSaver.save(ps, "res://assets/parts/police_station.tscn")), ", треугольников ", mesh.surface_get_array_len(0) / 3)
	quit()

## Стены коробкой (без крыши): лица с текстурой фасада. skip — какие стороны не строить.
func _wall_box(lo: Vector3, hi: Vector3, faces: Dictionary, skip := []) -> void:
	var tl := func(x, y, z): return Vector3(x, y, z)
	if not "front" in skip:
		_quad(Vector3(lo.x, hi.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z), faces["front"])
	if not "back" in skip:
		_quad(Vector3(hi.x, hi.y, lo.z), Vector3(lo.x, hi.y, lo.z), Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), faces["back"])
	if not "right" in skip:
		_quad(Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), faces["right"])
	if not "left" in skip:
		_quad(Vector3(lo.x, hi.y, lo.z), Vector3(lo.x, hi.y, hi.z), Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, lo.y, lo.z), faces["left"])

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

## Подоконник под окном: center — середина нижнего края окна на стене, n — наружу.
func _sill(center: Vector3, w: float, n: Vector3) -> void:
	var size := Vector3(w + 0.24, 0.09, 0.2) if absf(n.z) > 0.5 else Vector3(0.2, 0.09, w + 0.24)
	_box(center + n * 0.1 + Vector3(0, -0.06, 0), size, {"side": R("sw_white")})

## Маркиза над окном фасада: наклонная полосатая крыша + боковины + оборка.
func _awning(cx: float, w: float, wall_z: float, y: float) -> void:
	var d := 0.75
	var a := Vector3(cx - w / 2, y + 0.35, wall_z)
	var b := Vector3(cx + w / 2, y + 0.35, wall_z)
	var c := Vector3(cx + w / 2, y, wall_z + d)
	var e := Vector3(cx - w / 2, y, wall_z + d)
	var r := R("awning")
	_quad(a, b, c, e, r)
	_quad(e + Vector3(0, 0, 0), c, c + Vector3(0, -0.2, 0), e + Vector3(0, -0.2, 0), R("awning", Rect2(0, 0.7, 1, 0.3)))
	var sr := R("sw_blue")
	_tri(b, Vector3(cx + w / 2, y, wall_z), c, sr.position, sr.position, sr.position)
	_tri(a, e, Vector3(cx - w / 2, y, wall_z), sr.position, sr.position, sr.position)
	_quad(e + Vector3(0, -0.2, 0), c + Vector3(0, -0.2, 0), Vector3(cx + w / 2, y - 0.2, wall_z), Vector3(cx - w / 2, y - 0.2, wall_z), R("sw_blue"))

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
