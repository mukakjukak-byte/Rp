class_name DoorPickup
extends Node3D
## «Пикап» входа/выхода как в CRMP: жёлтая стрелка вниз крутится и покачивается над точкой,
## над ней надпись. Наступил — экран гаснет, игрок переносится к парному пикапу, экран светлеет.
## Срабатывает только пешком; после переноса взводится, лишь когда игрок отойдёт.

const RADIUS := 0.8
const ARM_DIST := 1.4
const FADE := 0.28

static var _busy := false
static var _fader: ColorRect

var title := ""
var subtitle := ""
var target: Node3D          # куда переносит (Marker/узел), игрок встаёт в его позицию
var target_yaw := 0.0       # куда смотреть после переноса (model.rotation.y)
var player: Player
var _armed := true
var _arrow: Node3D
var _label: Label3D
var _t := 0.0

static func make(p_title: String, p_sub: String) -> DoorPickup:
	var d := DoorPickup.new()
	d.title = p_title
	d.subtitle = p_sub
	return d

func _ready() -> void:
	_arrow = Node3D.new()
	add_child(_arrow)
	var mi := MeshInstance3D.new()
	mi.mesh = _arrow_mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.82, 0.1)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.72, 0.05)
	m.emission_energy_multiplier = 0.55
	m.roughness = 0.35
	m.metallic_specular = 0.8
	mi.material_override = m
	_arrow.add_child(mi)
	# тёмная обводка стрелки — как у всего мультяшного мира
	var ol := MeshInstance3D.new()
	ol.mesh = mi.mesh
	ol.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var om := StandardMaterial3D.new()
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.albedo_color = Color(0.25, 0.16, 0.05)
	om.cull_mode = BaseMaterial3D.CULL_FRONT
	om.grow = true
	om.grow_amount = 0.025
	ol.material_override = om
	_arrow.add_child(ol)
	# светлое пятно на полу под стрелкой
	var spot := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.3, 1.3)
	spot.mesh = pm
	spot.position.y = 0.04
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, depth_draw_never, cull_disabled;\nuniform float t = 0.0;\nvoid fragment(){ float r = length(UV - 0.5) * 2.0; float ring = smoothstep(0.12, 0.0, abs(r - 0.78 - 0.06 * sin(t * 3.0))); float a = (1.0 - smoothstep(0.0, 1.0, r)) * 0.35 + ring * 0.6; ALBEDO = vec3(1.0, 0.78, 0.15) * a; }"
	sm.shader = sh
	spot.material_override = sm
	add_child(spot)
	# надпись
	var l := Label3D.new()
	l.text = title + ("\n" + subtitle if subtitle != "" else "")
	l.font_size = 64
	l.pixel_size = 0.005
	l.outline_size = 18
	l.modulate = Color(1.0, 0.92, 0.35)
	l.outline_modulate = Color(0.08, 0.05, 0.02)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	l.fixed_size = false
	l.position.y = 2.2
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.width = 600
	add_child(l)
	_label = l
	_arrow.position.y = 1.05
	_arrow.scale = Vector3.ONE * 1.35
	set_meta("spot", spot)

## Объёмная стрелка остриём вниз: прямоугольный «хвост» + треугольный наконечник, выдавленные по Z.
func _arrow_mesh() -> ArrayMesh:
	var outline := PackedVector2Array([
		Vector2(-0.13, 0.42), Vector2(0.13, 0.42), Vector2(0.13, 0.06), Vector2(0.3, 0.06),
		Vector2(0.0, -0.32), Vector2(-0.3, 0.06), Vector2(-0.13, 0.06)])
	var d := 0.09
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# лицевые грани (выпуклые части: хвост и наконечник отдельно)
	var tris := [[0, 1, 2], [0, 2, 6], [5, 3, 4]]
	for s: float in [1.0, -1.0]:
		st.set_normal(Vector3(0, 0, s))
		for t: Array in tris:
			var idx: Array = t if s > 0 else [t[0], t[2], t[1]]
			for i: int in idx:
				st.add_vertex(Vector3(outline[i].x, outline[i].y, s * d))
	# боковые грани
	var n := outline.size()
	for i in n:
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var e := (b - a).normalized()
		var nn := Vector3(e.y, -e.x, 0)
		if nn.dot(Vector3(a.x + b.x, a.y + b.y, 0)) < 0.0:
			nn = -nn
		st.set_normal(nn)
		var q := [Vector3(a.x, a.y, d), Vector3(b.x, b.y, d), Vector3(b.x, b.y, -d), Vector3(a.x, a.y, -d)]
		var o := [0, 1, 2, 0, 2, 3] if nn.dot((q[1] - q[0]).cross(q[2] - q[0])) > 0.0 else [0, 2, 1, 0, 3, 2]
		for k: int in o:
			st.add_vertex(q[k])
	return st.commit()

func _process(delta: float) -> void:
	_t += delta
	_arrow.rotation.y = _t * 2.2
	_arrow.position.y = 1.05 + sin(_t * 2.6) * 0.12
	var spot: MeshInstance3D = get_meta("spot")
	(spot.material_override as ShaderMaterial).set_shader_parameter("t", _t)
	# камера вплотную (сразу после входа, у стены) — стрелка и надпись не лезут в кадр
	var cam := get_viewport().get_camera_3d()
	if cam:
		var cd := cam.global_position.distance_to(global_position + Vector3(0, 1.4, 0))
		var a := clampf((cd - 1.8) / 1.2, 0.0, 1.0)
		_arrow.visible = a > 0.02
		_label.modulate.a = a
		_label.outline_modulate.a = a
		_label.visible = a > 0.02

func _physics_process(_delta: float) -> void:
	if player == null or target == null or _busy:
		return
	var d := player.global_position - global_position
	var hd := Vector2(d.x, d.z).length()
	if not _armed:
		if hd > ARM_DIST:
			_armed = true
		return
	if player.car == null and hd < RADIUS and absf(d.y) < 1.6:
		_go()

func _go() -> void:
	_busy = true
	_armed = false
	var f := _get_fader()
	var tw := create_tween()
	tw.tween_property(f, "color:a", 1.0, FADE)
	await tw.finished
	var pos := target.global_position + Vector3(0, 0.1, 0)
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	if player.model:
		player.model.rotation.y = target_yaw
	var rig := player.camera_rig as CameraRig
	if rig:
		rig.yaw = target_yaw
		rig.pitch = -0.22
		rig.snap()
	# парный пикап на той стороне не должен сразу сработать
	for p in get_tree().get_nodes_in_group("door_pickup"):
		var dp := p as DoorPickup
		if dp.global_position.distance_to(pos) < ARM_DIST + 1.0:
			dp._armed = false
	await get_tree().create_timer(0.12).timeout
	var tw2 := create_tween()
	tw2.tween_property(f, "color:a", 0.0, FADE)
	await tw2.finished
	_busy = false

func _enter_tree() -> void:
	add_to_group("door_pickup")

func _get_fader() -> ColorRect:
	if is_instance_valid(_fader):
		return _fader
	var cl := CanvasLayer.new()
	cl.layer = 50
	get_tree().root.add_child(cl)
	_fader = ColorRect.new()
	_fader.color = Color(0, 0, 0, 0)
	_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fader.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(_fader)
	return _fader
