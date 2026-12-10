class_name CameraRig
extends Node3D
## Камера от третьего лица: вращение пальцем/мышью, пружина от стен.

@export var distance := 4.2
@export var height := 1.55
var target: Node3D
var yaw := 0.0
var pitch := -0.28
var sensitivity_touch := 0.006
var sensitivity_mouse := 0.004

var _switch_t := 1.0     # время с последней смены цели (0..1)
var _manual_t := 9.0     # сколько секунд камеру не трогали (за рулём она сама встаёт за машиной)
var _pitch_node: Node3D
var _arm: SpringArm3D
var camera: Camera3D

func _ready() -> void:
	# камера двигается в _process сама — интерполяция физики ей не нужна
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_pitch_node = Node3D.new()
	add_child(_pitch_node)
	_arm = SpringArm3D.new()
	_arm.spring_length = distance
	_arm.margin = 0.25
	var sphere := SphereShape3D.new()
	sphere.radius = 0.25
	_arm.shape = sphere
	_pitch_node.add_child(_arm)
	camera = Camera3D.new()
	camera.fov = 68.0
	camera.far = 900.0
	_arm.add_child(camera)
	camera.current = true
	if target is CollisionObject3D:
		_arm.add_excluded_object((target as CollisionObject3D).get_rid())

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate(event.relative * sensitivity_mouse)
	elif event is InputEventMouseButton and event.pressed and not DisplayServer.is_touchscreen_available():
		if event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = clampf(distance - 0.4, 2.0, 9.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = clampf(distance + 0.4, 2.0, 9.0)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Сменить, за кем следит камера (игрок / машина).
func set_target(n: Node3D, dist: float, h: float) -> void:
	if target is CollisionObject3D:
		_arm.remove_excluded_object((target as CollisionObject3D).get_rid())
	target = n
	_switch_t = 0.0
	_manual_t = 9.0
	distance = dist
	height = h
	if n is CollisionObject3D:
		_arm.add_excluded_object((n as CollisionObject3D).get_rid())

func _rotate(d: Vector2) -> void:
	if d.length() > 0.0001:
		_manual_t = 0.0
	yaw -= d.x
	pitch = clampf(pitch - d.y, -1.25, 0.55)

func _process(delta: float) -> void:
	_rotate(GameInput.consume_look() * sensitivity_touch)
	_manual_t += delta
	_switch_t = minf(_switch_t + delta, 1.0)
	var fov_goal := 68.0
	var dist_goal := distance
	if target:
		# позиция цели между тиками физики (интерполированная) — без дрожания на телефоне
		var tp := target.get_global_transform_interpolated().origin
		var goal := tp + Vector3(0, height, 0)
		# после смены цели (сели/вышли) камера мягко «перелетает», потом держится плотно
		var follow := lerpf(5.0, 30.0, _switch_t * _switch_t)
		global_position = global_position.lerp(goal, 1.0 - exp(-follow * delta))
		if target is VehicleBody3D:
			var car := target as VehicleBody3D
			var v: Vector3 = car.linear_velocity
			var fwd := target.get_global_transform_interpolated().basis.z   # перед машины = +Z
			var spd := v.length()
			# за рулём: камера плавно заходит за машину, если её не крутят пальцем
			if spd > 1.5 and _manual_t > 1.0:
				var k := clampf((spd - 1.5) / 6.0, 0.0, 1.0)
				var rate := lerpf(1.2, 3.2, clampf(spd / 25.0, 0.0, 1.0)) * k
				yaw = lerp_angle(yaw, atan2(-fwd.x, -fwd.z), 1.0 - exp(-rate * delta))
				pitch = lerpf(pitch, -0.16, 1.0 - exp(-1.5 * delta))
			# на скорости камера чуть отъезжает и шире угол — чувство скорости
			var sk := clampf(spd / 30.0, 0.0, 1.0)
			fov_goal = lerpf(68.0, 80.0, sk * sk)
			dist_goal = distance + 1.2 * sk
			# встряска после удара
			var sh: float = car.get("shake") if car.get("shake") != null else 0.0
			if sh > 0.01:
				var t := Time.get_ticks_msec() * 0.05
				_pitch_node.rotation.z = sin(t * 1.7) * 0.02 * sh
				global_position += Vector3(sin(t * 2.3), sin(t * 3.1), cos(t * 1.9)) * 0.12 * sh
			else:
				_pitch_node.rotation.z = 0.0
	rotation = Vector3(0, yaw, 0)
	_pitch_node.rotation.x = pitch
	_arm.spring_length = lerpf(_arm.spring_length, dist_goal, 1.0 - exp(-5.0 * delta))
	camera.fov = lerpf(camera.fov, fov_goal, 1.0 - exp(-3.0 * delta))

func snap() -> void:
	if target:
		global_position = target.global_position + Vector3(0, height, 0)
		_switch_t = 1.0
