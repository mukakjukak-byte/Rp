extends "res://tools/kit/build_kit.gd"
## Мультяшная пальма для пляжа и набережной (как пальмы у виллы: изогнутый ствол, кокосы, 8 листьев).
## Текстура — атлас виллы (tools/villa). godot --headless -s tools/veg/palm.gd -> assets/parts/veg_palm.tscn

var _rng := RandomNumberGenerator.new()

func _init() -> void:
	kit_begin("res://tools/villa/uv.json")
	_palm(Vector3.ZERO, 6.8, 11.0)
	kit_save("veg_palm", "res://assets/models/city/villa_1.png", "res://assets/parts/veg_palm.tscn")
	quit()

func _palm(base: Vector3, h: float, seed_v: float) -> void:
	_rng.seed = int(seed_v * 101 + 7)
	var lean := Vector3(1, 0, 0.3).normalized() * 1.1
	var segs := 8
	var prev := base
	for i in segs:
		var t1 := float(i + 1) / segs
		var p := base + Vector3(0, h * t1, 0) + lean * t1 * t1
		var r := lerpf(0.32, 0.18, t1)
		_prism_between(prev, p, r, 7, R("trunk"))
		prev = p
	var top := prev
	_col(base + Vector3(0, 1.5, 0), Vector3(0.6, 3.0, 0.6))
	for k in 3:
		var a := TAU * k / 3.0
		_prism(top + Vector3(cos(a) * 0.22, -0.35, sin(a) * 0.22), 0.15, 0.0, 0.28, 6, R("sw_coco"), R("sw_coco"))
	var nl := 9
	for k in nl:
		var yaw := TAU * k / nl + _rng.randf() * 0.3
		var droop := deg_to_rad(_rng.randf_range(16, 34))
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), -droop)
		_xf = Transform3D(b, top)
		_box(Vector3(1.45, 0, 0), Vector3(2.9, 0.06, 0.8), {"side": R("sw_green"), "top": R("leaf"), "bottom": R("leaf")})
		_xf = Transform3D(b * Basis(Vector3(0, 0, 1), -0.55), top + b * Vector3(2.8, 0, 0))
		_box(Vector3(0.65, 0, 0), Vector3(1.3, 0.05, 0.6), {"side": R("sw_green"), "top": R("leaf"), "bottom": R("leaf")})
		_xf = Transform3D.IDENTITY
