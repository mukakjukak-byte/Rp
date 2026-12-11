class_name SkyClouds
extends MeshInstance3D
## Мультяшные облака вокруг города: кольца картинок (assets/textures/clouds.png, tools/make_clouds.py),
## всегда вокруг камеры, медленно плывут. Один меш — один вызов отрисовки.

const RINGS := [[780.0, 20, 110.0, 230.0, 230.0, 380.0], [620.0, 12, 230.0, 330.0, 200.0, 300.0], [430.0, 8, 300.0, 380.0, 150.0, 230.0], [230.0, 6, 380.0, 430.0, 150.0, 220.0]]   # радиус, штук, высота от..до, ширина от..до
var cam: Camera3D
var speed := 0.004

func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	extra_cull_margin = 16384.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in RINGS:
		var r: float = ring[0]
		var n: int = ring[1]
		for i in n:
			var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / n
			var y := rng.randf_range(ring[2], ring[3])
			var w := rng.randf_range(ring[4], ring[5])
			var h := w * 0.5
			var c := Vector3(cos(a) * r, y, sin(a) * r)
			# картинка смотрит на точку под камерой: высокие облака над головой наклонены к земле
			var nrm := (-c).normalized()
			var side := Vector3.UP.cross(nrm).normalized() * w * 0.5
			var upv := nrm.cross(side).normalized() * h * 0.5
			var v := rng.randi() % 8
			var u0 := (v % 4) * 0.25; var v0 := (v / 4) * 0.5
			var flip := rng.randf() < 0.5
			var ua := u0 + (0.25 if flip else 0.0); var ub := u0 + (0.0 if flip else 0.25)
			var p := [c - side - upv, c + side - upv, c + side + upv, c - side + upv]
			var uv := [Vector2(ua, v0 + 0.5), Vector2(ub, v0 + 0.5), Vector2(ub, v0), Vector2(ua, v0)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_uv(uv[k])
				st.add_vertex(p[k])
	mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/sky_cloud.gdshader")
	m.set_shader_parameter("clouds", preload("res://assets/textures/clouds.png"))
	m.render_priority = -10
	material_override = m

func _process(delta: float) -> void:
	if cam == null:
		cam = get_viewport().get_camera_3d()
	if cam:
		var p := cam.global_position
		global_position = Vector3(p.x, 0.0, p.z)
	rotation.y += speed * delta
