class_name Player
extends CharacterBody3D
## Управляемый персонаж: ходьба/бег относительно камеры, прыжок, анимации.

const WALK_SPEED := 2.3
const RUN_SPEED := 6.2
const ACCEL := 14.0
const AIR_ACCEL := 4.0
const JUMP_VELOCITY := 5.6
const GRAVITY := 18.0
const TURN_SPEED := 12.0

var camera_rig: Node3D      # задаётся миром, нужен для направления движения
var model: CharacterModel
var _air_time := 0.0
var _land_timer := 0.0
var _wave_timer := 0.0
var _dancing := false
var spawn_point := Vector3.ZERO  # куда вернуть игрока, если он упал под карту

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50)
	model = CharacterModel.new()
	model.name = "Model"
	add_child(model)

func _physics_process(delta: float) -> void:
	if global_position.y < -40.0:
		global_position = spawn_point + Vector3(0, 1.0, 0)
		velocity = Vector3.ZERO
	var input := _read_move()
	var running := Input.is_action_pressed("run") or GameInput.run_toggle or GameInput.touch_move.length() > 0.92
	var target_speed := (RUN_SPEED if running else WALK_SPEED) * minf(input.length(), 1.0)
	# направление относительно камеры
	var dir := Vector3.ZERO
	if input.length() > 0.05:
		var yaw: float = camera_rig.yaw if camera_rig else 0.0
		var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
		var right := Vector3(cos(yaw), 0, -sin(yaw))
		dir = (fwd * input.y + right * input.x).normalized()
	var hv := Vector3(velocity.x, 0, velocity.z)
	var accel := ACCEL if is_on_floor() else AIR_ACCEL
	hv = hv.move_toward(dir * target_speed, accel * target_speed * delta + accel * delta)
	velocity.x = hv.x
	velocity.z = hv.z

	if is_on_floor():
		if _air_time > 0.45:
			_land_timer = 0.18
		_air_time = 0.0
		if Input.is_action_just_pressed("jump") or GameInput.jump_requested:
			velocity.y = JUMP_VELOCITY
	else:
		_air_time += delta
		velocity.y -= GRAVITY * delta
	GameInput.jump_requested = false
	if Input.is_action_just_pressed("wave") or GameInput.wave_requested:
		_wave_timer = 2.4
	GameInput.wave_requested = false
	if Input.is_action_just_pressed("dance") or GameInput.dance_requested:
		_dancing = not _dancing
	GameInput.dance_requested = false

	move_and_slide()

	# поворот модели по направлению движения
	if hv.length() > 0.3:
		var target_yaw := atan2(-hv.x, -hv.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_yaw, minf(1.0, TURN_SPEED * delta))
	_update_anim(delta, hv.length())

func _read_move() -> Vector2:
	var v := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_forward") - Input.get_action_strength("move_back"))
	if GameInput.touch_move.length() > v.length():
		v = GameInput.touch_move
	return v.limit_length(1.0)

func _update_anim(delta: float, speed: float) -> void:
	_land_timer -= delta
	_wave_timer -= delta
	if not is_on_floor() and _air_time > 0.12:
		model.play("jump" if velocity.y > 0.5 else "fall", 0.15)
	elif _land_timer > 0.0:
		model.play("land", 0.08)
	elif speed > 3.6:
		model.play("run", 0.2, clampf(speed / 6.0, 0.7, 1.4))
		_wave_timer = 0.0
		_dancing = false
	elif speed > 0.25:
		model.play("walk", 0.2, clampf(speed / 2.3, 0.5, 1.6))
		_wave_timer = 0.0
		_dancing = false
	elif _wave_timer > 0.0:
		model.play("wave", 0.25)
	elif _dancing:
		model.play("dance", 0.25)
	else:
		model.play("idle", 0.3)
