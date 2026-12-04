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

const IDLE_VARIATIONS := ["idle_look", "idle_watch", "idle_stretch", "idle_scratch", "idle_shift", "idle_hips"]
const PUSH := 0.55               # сила толчка предметов (импульс на 1 м/с скорости)
var _idle_time := 0.0            # сколько стоим без дела
var _next_variation := 5.0
var _variation := ""             # играющая сейчас idle-вариация
var _variation_left := 0.0
var _last_variation := ""
var _prev_hv := Vector3.ZERO
var _prev_yaw := 0.0
var _lean := Vector2.ZERO        # x — наклон вперёд/назад, y — вбок
var _glance := Vector2.ZERO      # случайный взгляд в сторону, пока стоим
var _glance_t := 2.0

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

	var pre_velocity := velocity
	move_and_slide()
	_push_bodies(pre_velocity)

	# поворот модели по направлению движения
	if hv.length() > 0.3:
		var target_yaw := atan2(-hv.x, -hv.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_yaw, minf(1.0, TURN_SPEED * delta))
	_update_lean(delta, hv)
	_update_anim(delta, hv.length())
	_update_look(delta)

## Толкаем физические предметы, в которые упёрлись (урны, ящики, мячи...).
func _push_bodies(v: Vector3) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var rb := c.get_collider() as RigidBody3D
		if rb == null:
			continue
		var n := -c.get_normal()
		n.y = maxf(n.y, 0.0)
		var speed := maxf(Vector3(v.x, 0, v.z).length(), 1.0)
		var imp := n.normalized() * speed * PUSH * clampf(rb.mass, 1.0, 20.0)
		if rb.mass < 1.0:
			imp += Vector3.UP * speed * 0.18   # мячи подлетают от пинка
		rb.apply_impulse(imp * get_physics_process_delta_time() * 10.0, c.get_position() - rb.global_position)

## Мультяшная инерция: наклон вперёд при разгоне, назад при торможении, вбок на поворотах.
func _update_lean(delta: float, hv: Vector3) -> void:
	var acc := (hv - _prev_hv) / maxf(delta, 0.001)
	_prev_hv = hv
	var fwd := Vector3(-sin(model.rotation.y), 0, -cos(model.rotation.y))
	var a_fwd := acc.dot(fwd)
	var turn := wrapf(model.rotation.y - _prev_yaw, -PI, PI) / maxf(delta, 0.001)
	_prev_yaw = model.rotation.y
	var target := Vector2(clampf(-a_fwd * 0.006, -0.12, 0.12), clampf(turn * hv.length() * 0.012, -0.16, 0.16))
	if not is_on_floor():
		target = Vector2.ZERO
	_lean = _lean.lerp(target, minf(1.0, 8.0 * delta))
	model.rotation.x = _lean.x
	model.rotation.z = _lean.y

## Куда смотрит голова: туда же, куда камера; если камера смотрит в лицо — на игрока за экраном.
func _update_look(delta: float) -> void:
	if model.look == null:
		return
	var cam_yaw: float = camera_rig.yaw if camera_rig else model.rotation.y
	var cam_pitch: float = camera_rig.pitch if camera_rig else 0.0
	var rel := wrapf(cam_yaw - model.rotation.y, -PI, PI)
	var ty := rel
	var tp := -cam_pitch * 0.5
	if absf(rel) > 2.0:          # камера спереди — смотрим в камеру
		ty = wrapf(rel + PI, -PI, PI)
		tp = cam_pitch * 0.6
	# стоя персонаж иногда сам поглядывает по сторонам
	_glance_t -= delta
	if _glance_t <= 0.0:
		_glance_t = randf_range(1.5, 4.0)
		_glance = Vector2(randf_range(-0.6, 0.6), randf_range(-0.15, 0.2)) if randf() < 0.55 else Vector2.ZERO
	if model.current() == "idle":
		ty += _glance.x
		tp += _glance.y
	model.look.target_yaw = ty
	model.look.target_pitch = tp
	var cur := model.current()
	var w := 1.0
	if cur in ["dance", "jump", "fall", "land", "idle_look", "idle_stretch", "idle_shift", "idle_scratch"]:
		w = 0.0
	elif cur == "run":
		w = 0.45
	elif cur in ["wave", "idle_watch", "idle_hips"]:
		w = 0.5
	model.look.weight = w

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
		_idle_living(delta)
		return
	_idle_time = 0.0
	_variation = ""

## Стоит без дела — время от времени сам что-то делает: осматривается, смотрит на часы, потягивается...
func _idle_living(delta: float) -> void:
	_idle_time += delta
	if _variation != "":
		_variation_left -= delta
		if _variation_left > 0.0:
			return
		_variation = ""
		_idle_time = 0.0
		_next_variation = randf_range(5.0, 10.0)
	if _idle_time > _next_variation:
		var pick: String = IDLE_VARIATIONS[randi() % IDLE_VARIATIONS.size()]
		if pick == _last_variation:
			pick = IDLE_VARIATIONS[(IDLE_VARIATIONS.find(pick) + 1) % IDLE_VARIATIONS.size()]
		_last_variation = pick
		_variation = pick
		_variation_left = model.length_of(pick) - 0.15
		model.play(pick, 0.35)
		return
	model.play("idle", 0.3)
