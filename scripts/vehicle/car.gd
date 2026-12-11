class_name Car
extends VehicleBody3D
## Машина, в которую можно сесть (сцены assets/vehicles/*.tscn собирает tools/cars/build_vehicles.gd).
## Аркадное управление для телефона: джойстик вверх — газ, вниз — тормоз/назад, вбок — руль.
## Автоматическая коробка (6 передач) даёт обороты для спидометра и звука двигателя.

const MAX_REVERSE := 8.0
const MAX_STEER := 0.55
const GEAR_SPLIT := [0.0, 0.13, 0.27, 0.43, 0.6, 0.79, 99.0]   # доля макс. скорости — верх каждой передачи
const IDLE_RPM := 850.0
const RED_RPM := 7000.0
const G := 9.8
## Классы машин (подобраны замерами на полигоне): макс. скорость (м/с), тяга с места (м/с²),
## мощность на кг (Вт/кг: тянет на скорости), сцепление в повороте (м/с²), замедление тормозом (м/с²),
## скорость, с которой руль «собирается» (меньше — валкий внедорожник).
const CLASSES := {
	"sport": {"vmax": 55.5, "a0": 6.2, "p_kg": 300.0, "a_lat": 10.5, "brake": 10.5, "roll": 0.7},
	"sedan": {"vmax": 46.0, "a0": 4.4, "p_kg": 135.0, "a_lat": 8.8, "brake": 9.3, "roll": 1.0},
	"suv": {"vmax": 42.0, "a0": 4.2, "p_kg": 125.0, "a_lat": 7.6, "brake": 8.6, "roll": 1.4},
}
const K_DRAG := 0.42        # аэродинамика: F = K * v² (Н)
const ROLLING := 0.013      # сопротивление качению (доля веса)
const ENGINE_BRAKE := 0.9   # торможение двигателем без газа, м/с²

var car_class := "sedan"
var vmax := 46.0
var _cls: Dictionary

var driver: Node3D = null
var throttle := 0.0
var steer_in := 0.0
var handbrake := false
var gear := 1
var rpm := IDLE_RPM
var speed_kmh := 0.0
var engine_on := false

var _steer := 0.0
var _flip_time := 0.0
var _snd_idle: AudioStreamPlayer3D
var _snd_high: AudioStreamPlayer3D
var _snd_skid: AudioStreamPlayer3D
var _snd_one: AudioStreamPlayer3D
var _pitch_base := 1.0
var _skid_k := 0.0
var _wheels: Array[VehicleWheel3D] = []
var _rear: Array[VehicleWheel3D] = []
var _last_hit := 0.0
var _prev_v := Vector3.ZERO
var _rev_t := 0.0
var _shift_t := 0.0
var _safe_pos := Vector3.ZERO
var _safe_yaw := 0.0
var _safe_t := 1.0
var _wb := 2.6            # колёсная база
var shake := 0.0          # встряска камеры после удара (0..1)
var braking := false      # нажат тормоз (стоп-сигналы)
var _body: Node3D
var _prev_fspeed := 0.0
var _sway := Vector2.ZERO  # наклон кузова: x — тангаж, y — крен
var _sway_v := Vector2.ZERO
const ENGINE_SCALE := 1.0

static var _sounds := {}

const BELT := 0.52   # доля высоты кузова, где начинаются стёкла

## Класс по модели: спорткары, седаны, внедорожники.
static func class_of(scene_path: String) -> String:
	var n := scene_path.get_file().to_lower()
	for k in ["ferrari", "zenvo", "artura"]:
		if k in n: return "sport"
	for k in ["land_rover", "sterrato"]:
		if k in n: return "suv"
	return "sedan"

func _ready() -> void:
	add_to_group("cars")
	car_class = class_of(scene_file_path if scene_file_path != "" else name)
	_cls = CLASSES[car_class]
	vmax = _cls.vmax
	# своё сопротивление (аэродинамика + качение) вместо общего «вязкого» затухания движка физики:
	# оно съедало тягу, и любая машина упиралась в ~85 км/ч
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.4
	# удар о стену — лёгкий отскок, а не «прилипание»
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.12
	physics_material_override.friction = 0.6
	for c in get_children():
		if c is VehicleWheel3D:
			_wheels.append(c)
			if not (c as VehicleWheel3D).use_as_steering:
				_rear.append(c)
	can_sleep = true
	var zf := -99.0
	var zr := 99.0
	for w in _wheels:
		if w.use_as_steering: zf = maxf(zf, w.position.z)
		else: zr = minf(zr, w.position.z)
	if zf - zr > 1.5:
		_wb = zf - zr
	# Устойчивость. Инерцию считаем сами: движок берёт её из низкой коробки-коллайдера,
	# и у спорткаров она выходила маленькой — на газу машина вставала на дыбы,
	# задом цепляла асфальт и не ехала; в поворотах легко опрокидывалась.
	var L: float = get_meta("length", 4.5)
	var W: float = get_meta("width", 1.9)
	var H := 1.4
	inertia = Vector3(W * W + H * H, W * W + L * L, L * L + H * H) * mass / 12.0 * 1.5
	var wy := 0.5
	for w in _wheels:
		wy = minf(wy, w.position.y)
		w.wheel_roll_influence = 0.08   # боковая сила почти не кренит кузов
	center_of_mass = Vector3(center_of_mass.x, wy - 0.12, center_of_mass.z)   # центр масс ниже осей
	# стёкла: чёрное выше пояса кузова (шейдер toon_car)
	var body := get_node_or_null("Body") as MeshInstance3D
	_body = body
	if body:
		var bb := body.mesh.get_aabb()
		body.set_instance_shader_parameter("belt_y", bb.position.y + bb.size.y * BELT)
		body.set_instance_shader_parameter("roof_y", bb.end.y)
		body.set_instance_shader_parameter("rear_z", bb.position.z)
	# у каждой машины свой голос: вариант записи и высота тона
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name) ^ int(global_position.x * 13.0 + global_position.z * 7.0)
	_pitch_base = rng.randf_range(0.88, 1.12)
	_snd_idle = _player(_pick("engine_idle", rng), -4.0)
	_snd_high = _player(_pick("engine_high", rng), -80.0)
	_snd_skid = _player(_pick("skid", rng), -80.0)
	_snd_one = _player(null, 0.0)
	brake = 40.0   # стоит на ручнике

func _player(stream: AudioStream, db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = db
	p.unit_size = 6.0
	p.max_distance = 70.0
	p.bus = "Master"
	add_child(p)
	return p

## Все варианты звука из assets/audio/car/<prefix>_N.ogg; машина берёт свой.
static func _variants(prefix: String) -> Array:
	if not _sounds.has(prefix):
		var lst := []
		for i in range(1, 9):
			var path := "res://assets/audio/car/%s_%d.ogg" % [prefix, i]
			if ResourceLoader.exists(path):
				var s: AudioStream = load(path)
				if s is AudioStreamOggVorbis:
					(s as AudioStreamOggVorbis).loop = prefix.begins_with("engine") or prefix == "skid"
				lst.append(s)
		_sounds[prefix] = lst
	return _sounds[prefix]

func _pick(prefix: String, rng: RandomNumberGenerator) -> AudioStream:
	var lst := _variants(prefix)
	return lst[rng.randi() % lst.size()] if not lst.is_empty() else null

func play_once(prefix: String, db := 0.0) -> void:
	var lst := _variants(prefix)
	if lst.is_empty():
		return
	var p := _player(lst[randi() % lst.size()], db)
	p.pitch_scale = randf_range(0.94, 1.06)   # чтобы повторы не звучали одинаково
	p.finished.connect(p.queue_free)
	p.play()

var parked := false

## Стоянка вдали от игрока: тело спит (физика его не считает), скрипт не крутится — почти бесплатно.
## (freeze у VehicleBody3D ломает подвеску — координаты становятся NaN, поэтому только сон.)
func park(on: bool) -> void:
	parked = on
	set_physics_process(not on)
	if on:
		sleeping = true
	else:
		_prev_v = linear_velocity
		_safe_t = 1.0

func enter(d: Node3D) -> void:
	if parked:
		park(false)
	driver = d
	sleeping = false
	play_once("door", -2.0)
	if not engine_on:
		engine_on = true
		play_once("start", -1.0)
		get_tree().create_timer(0.9).timeout.connect(func():
			if engine_on and _snd_idle.stream: _snd_idle.play(randf() * 3.0)
			if engine_on and _snd_high.stream: _snd_high.play(randf() * 3.0))

func leave() -> void:
	driver = null
	throttle = 0.0
	steer_in = 0.0
	play_once("door", -2.0)
	engine_on = false
	_snd_idle.stop(); _snd_high.stop(); _snd_skid.stop()

func horn() -> void:
	play_once("horn", 2.0)

func _physics_process(delta: float) -> void:
	var v := linear_velocity
	var b := global_transform.basis
	var fwd := b.z                       # у VehicleBody3D перед = +Z
	var right := -b.x
	var fspeed := v.dot(fwd)             # вперёд > 0
	var speed := v.length()
	speed_kmh = speed * 3.6
	var grounded := 0
	for w in _wheels:
		if w.is_in_contact():
			grounded += 1
	_detect_hit(v, delta)
	_check_upright(delta, speed, fwd)
	if driver == null:
		_lights(false, false)
		engine_force = 0.0
		brake = 40.0       # без водителя — на ручнике, не катится
		steering = move_toward(steering, 0.0, delta)
		_audio(delta, 0.0, speed)
		return
	# руль: плавно, на скорости угол меньше (на телефоне легко не перекрутить)
	var steer_max := MAX_STEER * lerpf(1.0, 0.22, clampf(speed / (vmax * 0.7), 0.0, 1.0))
	var steer_rate := 2.4 if absf(steer_in) > 0.05 else 4.0
	if signf(steer_in) != signf(_steer) and absf(steer_in) > 0.05:
		steer_rate = 4.5                 # перекладка руля в другую сторону — быстрее
	_steer = move_toward(_steer, steer_in * steer_max, delta * steer_rate)
	steering = _steer
	var on_ground := grounded >= 2
	var vdir := signf(fspeed) if absf(fspeed) > 0.3 else 0.0
	# газ / тормоз / задний ход (назад — только если подержать тормоз на месте)
	var drive := 0.0                     # тяга мотора, Н (+ вперёд)
	var brake_k := 0.0                   # 0..1 — нажатие тормоза
	braking = false
	if throttle > 0.05:
		_rev_t = 0.0
		if fspeed < -1.0:
			brake_k = throttle
		else:
			drive = _traction(absf(fspeed)) * throttle
	elif throttle < -0.05:
		if fspeed > 0.8:
			brake_k = -throttle
			_rev_t = 0.0
		else:
			_rev_t += delta
			if _rev_t > 0.25 and fspeed > -MAX_REVERSE:
				drive = -mass * _cls.a0 * 0.55 * -throttle
			elif _rev_t <= 0.25:
				brake_k = 1.0
	else:
		_rev_t = 0.0
	if _shift_t > 0.0:                   # переключение передачи — короткий провал тяги
		_shift_t -= delta
		drive *= 0.45
	# антипробуксовка на старте
	if drive > 0.0 and not handbrake:
		var slip := 0.0
		for w in _rear:
			slip = maxf(slip, 1.0 - w.get_skidinfo())
		drive *= lerpf(1.0, 0.6, clampf((slip - 0.4) * 2.0, 0.0, 1.0))
	if fspeed > vmax and drive > 0.0:
		drive = 0.0                      # ограничитель скорости
	# тягу отдаём колёсам (engine_force — сила на каждое ведущее колесо), остаток — по кузову не нужен
	var n_drive := 0
	for w in _wheels:
		if w.use_as_traction: n_drive += 1
	engine_force = drive / maxf(1.0, float(n_drive)) * ENGINE_SCALE
	brake = 0.0
	if on_ground:
		# сопротивление: воздух + качение; без газа — торможение двигателем
		var resist := K_DRAG * fspeed * absf(fspeed) + ROLLING * mass * G * vdir
		if absf(throttle) <= 0.05 and absf(fspeed) > 0.5:
			resist += mass * ENGINE_BRAKE * vdir
		apply_central_force(-fwd * resist)
		# тормоз с ABS: заданное замедление, колёса не блокируются — машина рулится и при торможении
		if brake_k > 0.0 and absf(fspeed) > 0.3:
			braking = true
			apply_central_force(-fwd * vdir * mass * _cls.brake * brake_k)
		if absf(throttle) <= 0.05 and absf(fspeed) < 0.6:
			brake = 6.0                  # почти стоим без газа — не катимся
	else:
		apply_central_force(-v * v.length() * K_DRAG)
	for w in _rear:
		w.brake = 14.0 if handbrake else w.brake
		w.wheel_friction_slip = 1.35 if handbrake else 2.9
	if on_ground:
		# прижим
		apply_central_force(-b.y * speed * 20.0)
		# сцепление: гасим боковое скольжение, но не больше, чем держат шины (иначе машина «на рельсах»);
		# с ручником задняя ось срывается — дрифт
		var lat := v.dot(right)
		var a_lat: float = _cls.a_lat * (0.25 if handbrake else 1.0)
		var grip_f := clampf(-lat * mass * 3.2, -mass * a_lat * 1.15, mass * a_lat * 1.15)
		apply_central_force(right * grip_f * clampf(speed / 4.0, 0.0, 1.0))
		# руль: угловая скорость тянется к той, что даёт угол колёс, но не выше предела сцепления
		# (на скорости радиус поворота растёт — машину чуть сносит наружу, как настоящую)
		var want := fspeed * tan(steering) / _wb
		var cap: float = a_lat * 1.05 / maxf(absf(fspeed), 1.0)
		if not handbrake:
			want = clampf(want, -cap, cap)
		var k := (3.0 if handbrake else 5.0 / float(_cls.roll)) * delta
		angular_velocity.y = lerpf(angular_velocity.y, want, clampf(k, 0.0, 1.0) * clampf(speed / 3.0, 0.0, 1.0))
		# кузов не кренится и не клюёт сильно: гасим качку и тянем к ровному положению
		var avl := b.inverse() * angular_velocity          # угловая скорость в осях машины
		avl.x *= 0.9
		avl.z *= 0.9
		angular_velocity = b * avl
		var tilt := b.y.cross(Vector3.UP)
		apply_torque(tilt * mass * 25.0)
	else:
		# в воздухе: не кувыркаемся, мягко выравниваемся
		angular_velocity.x *= 0.95
		angular_velocity.z *= 0.95
		var up_err := b.y.cross(Vector3.UP)
		apply_torque(up_err * mass * 6.0)
	_body_sway(delta, fspeed, on_ground)
	_lights(braking or (handbrake and speed > 1.0), fspeed < -0.3 and throttle < -0.05)
	# коробка: передача по скорости, обороты внутри передачи
	var a := absf(fspeed)
	var g := 1
	while g < 6 and a > GEAR_SPLIT[g] * vmax:
		g += 1
	if g > gear and gear > 0 and throttle > 0.3:
		_shift_t = 0.16
		rpm -= 1400.0                    # стрелка оборотов падает при переключении
	var lo: float = GEAR_SPLIT[g - 1] * vmax
	var hi: float = GEAR_SPLIT[g] * vmax if g < 6 else vmax + 2.0
	var t := clampf((a - lo) / maxf(hi - lo, 0.1), 0.0, 1.0)
	var target := lerpf(IDLE_RPM + (1800.0 if g > 1 else 0.0), RED_RPM * 0.92, t)
	if absf(throttle) < 0.05:
		target = lerpf(IDLE_RPM, target, 0.7)
	elif a < 1.0:
		target = IDLE_RPM + 1500.0 * absf(throttle)   # газуем на месте
	gear = -1 if fspeed < -0.5 else g
	if a >= vmax - 0.5 and throttle > 0.5:
		target = RED_RPM * (0.93 + 0.04 * sin(Time.get_ticks_msec() * 0.06))   # отсечка
	rpm = lerpf(rpm, target + absf(throttle) * 300.0, minf(1.0, 7.0 * delta))
	_audio(delta, throttle, speed)

## Тяга мотора на скорости v: с места — сколько держат шины (a0), дальше — сколько даёт мощность (P / v).
func _traction(v: float) -> float:
	return minf(mass * float(_cls.a0), mass * float(_cls.p_kg) / maxf(v, 1.0))

var _brake_shown := -1.0
var _rev_shown := -1.0
## Стоп-сигналы / задний ход — параметры шейдера кузова (меняем только при переключении).
func _lights(brk: bool, rev: bool) -> void:
	if _body == null:
		return
	var bv := 1.0 if brk else 0.0
	var rv := 1.0 if rev else 0.0
	if bv != _brake_shown:
		_brake_shown = bv
		(_body as GeometryInstance3D).set_instance_shader_parameter("brake_on", bv)
	if rv != _rev_shown:
		_rev_shown = rv
		(_body as GeometryInstance3D).set_instance_shader_parameter("reverse_on", rv)

## Кузов (только картинка) приседает при разгоне, клюёт при торможении, кренится в повороте.
func _body_sway(delta: float, fspeed: float, on_ground: bool) -> void:
	if _body == null:
		return
	var a_long := (fspeed - _prev_fspeed) / maxf(delta, 0.001)
	_prev_fspeed = fspeed
	var a_lat := fspeed * angular_velocity.y
	if not on_ground:
		a_long = 0.0
		a_lat = 0.0
	var k: float = _cls.roll
	var target := Vector2(clampf(-a_long * 0.0045 * k, -0.045, 0.045), clampf(a_lat * 0.0055 * k, -0.06, 0.06))
	_sway_v += (target - _sway) * 90.0 * delta     # пружина с затуханием: кузов качнётся и успокоится
	_sway_v *= exp(-11.0 * delta)
	_sway += _sway_v * delta
	_body.rotation = Vector3(_sway.x, 0.0, _sway.y)

## Удар: резкое изменение скорости — звук и встряска камеры (сильнее удар — громче).
func _detect_hit(v: Vector3, delta: float) -> void:
	var dv := (v - _prev_v).length() - 9.8 * delta * 1.5
	_prev_v = v
	if dv > 3.0:
		var now := Time.get_ticks_msec() / 1000.0
		if now - _last_hit > 0.4:
			_last_hit = now
			shake = clampf(dv / 10.0, 0.25, 1.0)
			play_once("hit", lerpf(-10.0, 0.0, clampf(dv / 12.0, 0.0, 1.0)))
	shake = move_toward(shake, 0.0, delta * 2.5)

## Перевернулась или упала за карту — ставим на колёса / на последнее безопасное место.
func _check_upright(delta: float, speed: float, fwd: Vector3) -> void:
	var up := global_transform.basis.y.y
	if global_position.y < -6.0:
		_reset_to(_safe_pos, _safe_yaw)
		return
	if up > 0.85 and speed < 25.0:
		_safe_t += delta
		if _safe_t > 1.0:
			_safe_t = 0.0
			_safe_pos = global_position
			_safe_yaw = atan2(fwd.x, fwd.z)
	if up < 0.3 and speed < 2.0:
		_flip_time += delta
		if _flip_time > 2.0:
			_reset_to(global_position, atan2(fwd.x, fwd.z))
	else:
		_flip_time = 0.0

func _reset_to(pos: Vector3, yaw: float) -> void:
	_flip_time = 0.0
	global_transform = Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, 1.0, 0))
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_prev_v = Vector3.ZERO
	reset_physics_interpolation()

func _audio(delta: float, thr: float, speed: float) -> void:
	if not engine_on:
		return
	var k := clampf((rpm - IDLE_RPM) / (RED_RPM - IDLE_RPM), 0.0, 1.0)
	_snd_idle.pitch_scale = _pitch_base * lerpf(0.9, 1.7, k)
	_snd_high.pitch_scale = _pitch_base * lerpf(0.62, 1.25, k)
	_snd_idle.volume_db = lerpf(-3.0, -16.0, k)
	_snd_high.volume_db = lerpf(-30.0, -2.0, sqrt(k)) + absf(thr) * 2.0
	# визг шин: боковое скольжение или ручник на скорости
	var slip := 0.0
	for w in _wheels:
		if w.is_in_contact():
			slip = maxf(slip, 1.0 - w.get_skidinfo())
	var want := clampf((slip - 0.35) * 2.5, 0.0, 1.0) * clampf(speed / 6.0, 0.0, 1.0)
	_skid_k = move_toward(_skid_k, want, delta * 4.0)
	if _snd_skid.stream:
		if _skid_k > 0.02 and not _snd_skid.playing:
			_snd_skid.play(randf() * 2.0)
		elif _skid_k <= 0.02 and _snd_skid.playing:
			_snd_skid.stop()
		_snd_skid.volume_db = linear_to_db(maxf(_skid_k, 0.001)) - 4.0
