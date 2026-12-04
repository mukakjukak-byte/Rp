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

var _pitch_node: Node3D
var _arm: SpringArm3D
var camera: Camera3D

func _ready() -> void:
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

func _rotate(d: Vector2) -> void:
	yaw -= d.x
	pitch = clampf(pitch - d.y, -1.25, 0.55)

func _process(delta: float) -> void:
	_rotate(GameInput.consume_look() * sensitivity_touch)
	if target:
		var goal := target.global_position + Vector3(0, height, 0)
		global_position = global_position.lerp(goal, minf(1.0, 16.0 * delta))
	rotation = Vector3(0, yaw, 0)
	_pitch_node.rotation = Vector3(pitch, 0, 0)
	_arm.spring_length = lerpf(_arm.spring_length, distance, minf(1.0, 6.0 * delta))

func snap() -> void:
	if target:
		global_position = target.global_position + Vector3(0, height, 0)
