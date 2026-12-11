class_name Player
extends CharacterBody3D
## Управляемый персонаж: ходьба/бег относительно камеры, прыжок, анимации.

const WALK_SPEED := 2.3
const RUN_SPEED := 6.2
const ACCEL := 26.0          # разгон, м/с²
const DECEL := 34.0          # остановка, м/с²
const TURN_RATE := 11.0      # как быстро направление бега догоняет джойстик (скорость при этом не теряется)
const AIR_ACCEL := 6.0
const STEP_H := 0.42         # ступенька / бордюр, на которые шагаем сами
const COYOTE := 0.12         # ещё можно прыгнуть, только что сойдя с края
const JUMP_BUFFER := 0.15    # прыжок, нажатый чуть раньше приземления, не теряется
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

const IDLE_VARIATIONS := ["idle_look", "idle_watch", "idle_stretch", "idle_scratch", "idle_shift", "idle_hips", "idle_yawn", "idle_tap", "idle_shrug"]
var _exertion := 0.0             # усталость: растёт на бегу, спадает в покое (тяжёлое дыхание)
var _fall_speed := 0.0           # скорость падения перед касанием земли
var _land_anim := "land"
var _acc_s := Vector3.ZERO       # сглаженное ускорение для вторичной динамики
const BODY_MASS := 70.0          # масса игрока для толчков предметов, кг
var _idle_time := 0.0            # сколько стоим без дела
var _next_variation := 5.0
var _variation := ""             # играющая сейчас idle-вариация
var _variation_left := 0.0
var _last_variation := ""
var _prev_hv := Vector3.ZERO
var _prev_hv_acc := Vector3.ZERO
var _prev_yaw := 0.0
var _lean := Vector2.ZERO        # x — наклон вперёд/назад, y — вбок
var _glance := Vector2.ZERO      # случайный взгляд в сторону, пока стоим
var _glance_t := 2.0
var _blob: MeshInstance3D         # контактная тень под ногами
var car: Car = null               # машина, в которой сидим
var _near: Car = null
var _near_t := 0.0
var _layers := Vector2i(1, 1)
var _coyote := 0.0
var _jump_buf := 0.0
var _jumped := false
var _step_vis := 0.0              # сглаживание ступеньки: модель догоняет капсулу плавно
var _exit_pending := false        # просили выйти на ходу — сначала тормозим
const ENTER_DIST := 3.2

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
	_blob = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.95, 0.95)
	q.orientation = PlaneMesh.FACE_Y
	_blob.mesh = q
	var bm := ShaderMaterial.new()
	bm.shader = load("res://assets/shaders/blob_shadow.gdshader")
	_blob.material_override = bm
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blob.top_level = true
	add_child(_blob)

func _physics_process(delta: float) -> void:
	if car:
		_drive(delta)
		return
	_find_car(delta)
	if Input.is_action_just_pressed("interact") or GameInput.interact_requested:
		GameInput.interact_requested = false
		if _near:
			enter_car(_near)
			return
	if global_position.y < -40.0:
		global_position = spawn_point + Vector3(0, 1.0, 0)
		reset_physics_interpolation()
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
	var on_floor := is_on_floor()
	# в гору — медленнее (на крутом — заметно), с горы — как обычно
	if on_floor and dir != Vector3.ZERO:
		var fn := get_floor_normal()
		var up_k := clampf(-fn.dot(dir) / 0.7, 0.0, 1.0)     # 0 — ровно, 1 — ~45° в гору
		target_speed *= 1.0 - 0.35 * up_k
	hv = _steer_velocity(hv, dir, target_speed, delta, on_floor)
	velocity.x = hv.x
	velocity.z = hv.z

	# прыжок: «койот» (можно сразу после края) и буфер (нажали чуть раньше касания)
	if Input.is_action_just_pressed("jump") or GameInput.jump_requested:
		_jump_buf = JUMP_BUFFER
	GameInput.jump_requested = false
	_jump_buf -= delta
	if on_floor:
		_coyote = COYOTE
		_jumped = false
	else:
		_coyote -= delta
	if on_floor:
		if _air_time > 0.3:
			# мягкое или жёсткое приземление — по скорости падения
			if _fall_speed > 10.5:
				_land_anim = "land_hard"
				_land_timer = 0.55
			elif _fall_speed > 4.0:
				_land_anim = "land"
				_land_timer = 0.22
			model.land(_fall_speed)
		_air_time = 0.0
	else:
		_air_time += delta
		velocity.y -= GRAVITY * delta
	if _jump_buf > 0.0 and _coyote > 0.0 and not _jumped and _land_timer < 0.3:
		velocity.y = JUMP_VELOCITY
		_jump_buf = 0.0
		_coyote = 0.0
		_jumped = true
		_air_time = 0.01
	if Input.is_action_just_pressed("wave") or GameInput.wave_requested:
		_wave_timer = 2.4
	GameInput.wave_requested = false
	if Input.is_action_just_pressed("dance") or GameInput.dance_requested:
		_dancing = not _dancing
	GameInput.dance_requested = false

	var pre_velocity := velocity
	if not is_on_floor():
		_fall_speed = maxf(0.0, -velocity.y)
	var pre_pos := global_position
	move_and_slide()
	_push_bodies(pre_velocity)
	# упёрлись в ступеньку/бордюр — шагаем наверх
	if (on_floor or _coyote > 0.0) and velocity.y <= 0.5:
		_try_step(Vector3(pre_velocity.x, 0, pre_velocity.z), pre_pos, delta)
	_step_vis = move_toward(_step_vis, 0.0, delta * 3.2)
	model.position.y = _step_vis

	# поворот модели по направлению движения
	if hv.length() > 0.3:
		var target_yaw := atan2(-hv.x, -hv.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_yaw, minf(1.0, TURN_SPEED * delta))
	_update_lean(delta, hv)
	# усталость: бег — набирается за ~8 с, в покое уходит за ~12 с
	var spd := hv.length()
	if spd > 4.5:
		_exertion = minf(1.0, _exertion + delta * 0.13)
	elif spd < 0.3:
		_exertion = maxf(0.0, _exertion - delta * 0.08)
	else:
		_exertion = maxf(0.0, _exertion - delta * 0.03)
	var acc := (hv - _prev_hv_acc) / maxf(delta, 0.001)
	_prev_hv_acc = hv
	_acc_s = _acc_s.lerp(acc, minf(1.0, 10.0 * delta))
	var sec_w := 0.0 if model.current() in ["dance", "land_hard"] else (0.5 if not is_on_floor() else 1.0)
	model.set_motion(_acc_s, _exertion, sec_w)
	_update_anim(delta, spd)
	_update_look(delta)
	_update_blob()

## Скорость по земле: разгон/торможение и плавный поворот — бегущий человек вписывается в поворот,
## не теряя скорость, а разворот назад — через короткое торможение (раньше скорость менялась мгновенно).
func _steer_velocity(hv: Vector3, dir: Vector3, target_speed: float, delta: float, on_floor: bool) -> Vector3:
	var cur := hv.length()
	if not on_floor:
		return hv.move_toward(dir * maxf(target_speed, cur * 0.95) if dir != Vector3.ZERO else hv, AIR_ACCEL * delta)
	if dir == Vector3.ZERO or target_speed < 0.01:
		return hv.move_toward(Vector3.ZERO, DECEL * delta)
	if cur < 0.6:
		return hv.move_toward(dir * target_speed, ACCEL * delta)
	var hd := hv / cur
	if hd.dot(dir) < -0.35:
		# разворот почти назад: сначала тормозим
		return hv.move_toward(dir * target_speed, DECEL * 1.3 * delta)
	var nd := hd.slerp(dir, minf(1.0, TURN_RATE * delta))
	var sp := move_toward(cur, target_speed, (ACCEL if target_speed > cur else DECEL) * delta)
	return nd * sp

## Шаг на ступеньку: поднимаем капсулу на высоту ступени, двигаем вперёд и опускаем на верх.
## Только на неподвижное (дома, бордюры, лестницы) и только если наверху можно стоять.
func _try_step(hv: Vector3, pre_pos: Vector3, delta: float) -> void:
	if hv.length() < 0.4 or get_slide_collision_count() == 0:
		return
	var blocked := false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y < 0.75 and c.get_collider() is StaticBody3D and c.get_normal().dot(hv) < 0.0:
			blocked = true
	if not blocked:
		return
	var moved := (global_position - pre_pos)
	moved.y = 0.0
	var want := hv * delta
	if moved.length() > want.length() * 0.7:
		return                                    # почти не мешало — это не ступенька
	var fwd := hv.normalized() * maxf(want.length(), 0.15)
	var xf := global_transform
	var col := KinematicCollision3D.new()
	var up := Vector3(0, STEP_H, 0)
	if test_move(xf, up, col):
		return                                    # над головой потолок
	xf.origin += up
	if test_move(xf, fwd, col):
		return                                    # и на высоте ступени стена — это стена
	xf.origin += fwd
	if not test_move(xf, Vector3(0, -STEP_H - 0.05, 0), col):
		return                                    # наверху пусто (край) — не шагаем
	if col.get_normal().y < cos(floor_max_angle) or not (col.get_collider() is StaticBody3D):
		return
	xf.origin += col.get_travel()
	var dy := xf.origin.y - global_position.y
	if dy < 0.04 or dy > STEP_H + 0.01:
		return
	global_position = xf.origin
	_step_vis -= dy                                # модель поднимется за капсулой плавно
	_step_vis = maxf(_step_vis, -STEP_H)
	velocity.y = 0.0

## Пятно тени ложится на землю под игроком; чем выше прыжок — тем оно меньше и бледнее.
func _update_blob() -> void:
	var from := global_position + Vector3(0, 0.3, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -6.0, 0))
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		_blob.visible = false
		return
	var h: float = from.y - 0.3 - hit.position.y
	var k := clampf(1.0 - h / 3.5, 0.0, 1.0)
	_blob.visible = k > 0.02
	var n: Vector3 = hit.normal
	var b := Basis(Quaternion(Vector3.UP, n)).scaled(Vector3.ONE * lerpf(0.55, 1.0, k))
	_blob.global_transform = Transform3D(b, hit.position + n * 0.07)
	(_blob.material_override as ShaderMaterial).set_shader_parameter("strength", 0.62 * k)

## Толкаем физические предметы, в которые упёрлись (урны, ящики, мячи...).
## По сохранению импульса: лёгкое отлетает почти со скоростью игрока, тяжёлый бак едет медленно,
## и игрок, упираясь в него, сам замедляется до его скорости. Мяч от бега — пинок вперёд и вверх.
func _push_bodies(v: Vector3) -> void:
	var hv := Vector3(v.x, 0, v.z)
	var speed := hv.length()
	if speed < 0.2:
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var rb := c.get_collider() as RigidBody3D
		if rb == null:
			continue
		var n := -c.get_normal()
		n.y = 0.0
		if n.length() < 0.1:
			continue          # стоим сверху — не толкаем
		n = n.normalized()
		var along := hv.dot(n)
		if along < 0.1:
			continue
		var share := BODY_MASS / (BODY_MASS + rb.mass)          # доля скорости, которую получит предмет
		var target := along * minf(1.0, share * 1.7)
		if rb.mass < 1.0:
			# мяч: пинок по направлению бега, чуть вверх
			var kick := hv.normalized() * (speed * 1.35 + 1.0) + Vector3.UP * (1.2 + speed * 0.35)
			var dv := kick - rb.linear_velocity
			if dv.dot(kick) > 0.0:
				rb.apply_central_impulse(dv * rb.mass)
			continue
		var cur := rb.linear_velocity.dot(n)
		if cur >= target:
			continue
		# толчок чуть выше центра — высокие лёгкие предметы (урны, конусы) опрокидываются
		var at := c.get_position() - rb.global_position
		at.y = maxf(at.y, 0.15)
		rb.apply_impulse(n * (target - cur) * rb.mass, at)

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
	if cur in ["dance", "jump", "fall", "land", "land_hard", "idle_look", "idle_stretch", "idle_shift", "idle_scratch", "idle_yawn"]:
		w = 0.0
	elif cur in ["run", "jog"]:
		w = 0.45
	elif cur in ["wave", "idle_watch", "idle_hips", "idle_shrug", "idle_tap"]:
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
	if not is_on_floor() and (_air_time > 0.12 or velocity.y > 1.5):
		model.play("jump" if velocity.y > 0.5 else "fall", 0.15)
	elif _land_timer > 0.0 and (speed < 2.5 or _land_anim == "land_hard"):
		model.play(_land_anim, 0.06)
	elif speed > 0.22:
		model.play_loco(_pick_loco(speed), speed, 0.28)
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

## Какой цикл подходит скорости: ближайший по естественной скорости (в логарифме), с гистерезисом,
## чтобы на границе не дёргался туда-сюда.
func _pick_loco(speed: float) -> String:
	var best := ""
	var best_d := 1e9
	for n: String in CharacterModel.LOCO:
		var v: float = CharacterModel.loco_speed.get(n, 1.0)
		var d := absf(log(speed / v))
		if n == model.current():
			d -= 0.12
		if d < best_d:
			best_d = d
			best = n
	return best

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

## Ближайшая машина в паре шагов — для кнопки «Сесть».
func _find_car(delta: float) -> void:
	_near_t -= delta
	if _near_t > 0.0:
		return
	_near_t = 0.15
	_near = null
	# расстояние до кузова (а не до центра машины): сесть можно, подойдя с любой стороны
	var best := 1.7
	for c in get_tree().get_nodes_in_group("cars"):
		var n := c as Node3D
		if n.global_position.distance_squared_to(global_position) > 64.0:
			continue
		var lp := n.to_local(global_position)
		var dx := maxf(absf(lp.x) - float(n.get_meta("width", 1.9)) * 0.5, 0.0)
		var dz := maxf(absf(lp.z) - float(n.get_meta("length", 4.5)) * 0.5, 0.0)
		var d := sqrt(dx * dx + dz * dz)
		if d < best and absf(lp.y) < 3.0:
			best = d
			_near = c
	GameInput.near_car = _near != null

func enter_car(c: Car) -> void:
	car = c
	_exit_pending = false
	_near = null
	GameInput.near_car = false
	GameInput.in_car = true
	GameInput.run_toggle = false
	_dancing = false
	velocity = Vector3.ZERO
	_layers = Vector2i(collision_layer, collision_mask)
	collision_layer = 0
	collision_mask = 0
	model.visible = false
	_blob.visible = false
	c.enter(self)
	if camera_rig:
		camera_rig.set_target(c, 7.0, 1.05)

func exit_car() -> void:
	var c := car
	c.leave()
	car = null
	GameInput.in_car = false
	GameInput.handbrake = false
	GameInput.gas = false
	GameInput.brake_pedal = false
	# выходим со стороны водителя (слева); если там стена — справа, иначе на крышу
	var half: float = float(c.get_meta("width", 1.9)) * 0.5 + 0.75
	var spot := c.global_position + Vector3.UP * 0.4
	var space := get_world_3d().direct_space_state
	for side in [-1.0, 1.0]:
		var p: Vector3 = c.global_transform * Vector3(side * half, 0.6, 0.0)
		var q := PhysicsRayQueryParameters3D.create(c.global_position + Vector3.UP * 0.6, p)
		q.exclude = [c.get_rid()]
		if space.intersect_ray(q).is_empty():
			spot = p
			break
		spot = c.global_position + Vector3.UP * 2.0
	global_position = spot
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	# пока выходим, машина и игрок не толкают друг друга (иначе физика «выстреливает» машину)
	c.add_collision_exception_with(self)
	add_collision_exception_with(c)
	get_tree().create_timer(1.2).timeout.connect(func():
		if is_instance_valid(c):
			c.remove_collision_exception_with(self)
			remove_collision_exception_with(c))
	collision_layer = _layers.x
	collision_mask = _layers.y
	model.visible = true
	model.rotation.y = c.global_rotation.y + PI
	if camera_rig:
		camera_rig.set_target(self, 4.2, 1.55)

## За рулём: джойстик вверх/вниз — газ/тормоз, влево/вправо — руль; Пробел/«Ручник», Q/«Сигнал», F/«Выйти».
func _drive(_delta: float) -> void:
	var input := _read_move()
	var thr := input.y
	if GameInput.gas:
		thr = 1.0
	if GameInput.brake_pedal:
		thr = -1.0
	if _exit_pending:
		# попросили выйти на ходу: машина сама тормозит, выходим, когда почти встала
		thr = -1.0 if car.linear_velocity.dot(car.global_transform.basis.z) > 0.0 else 1.0
		if car.speed_kmh < 7.0:
			_exit_pending = false
			exit_car()
			return
	car.throttle = thr
	car.steer_in = -input.x
	car.handbrake = Input.is_action_pressed("jump") or GameInput.handbrake
	if Input.is_action_just_pressed("horn") or GameInput.horn_requested:
		car.horn()
	GameInput.horn_requested = false
	GameInput.jump_requested = false
	global_position = car.global_position          # игрок «едет» в машине (для мира и сети)
	if Input.is_action_just_pressed("interact") or GameInput.interact_requested:
		GameInput.interact_requested = false
		if car.speed_kmh > 12.0:
			_exit_pending = not _exit_pending     # повторное нажатие — передумали
		else:
			exit_car()
