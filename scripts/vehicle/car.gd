class_name Car
extends VehicleBody3D
## Машина, в которую можно сесть (сцены assets/vehicles/*.tscn собирает tools/cars/build_vehicles.gd).
## Аркадное управление для телефона: джойстик вверх — газ, вниз — тормоз/назад, вбок — руль.
## Автоматическая коробка (6 передач) даёт обороты для спидометра и звука двигателя.

const MAX_SPEED := 36.0          # м/с (~130 км/ч)
const MAX_REVERSE := 8.0
const ENGINE := 4400.0
const BRAKE := 38.0
const MAX_STEER := 0.55
const GEAR_TOP := [0.0, 4.5, 10.0, 16.5, 23.5, 30.0, 999.0]   # м/с — верх каждой передачи
const IDLE_RPM := 850.0
const RED_RPM := 7000.0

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

static var _sounds := {}

func _ready() -> void:
	add_to_group("cars")
	for c in get_children():
		if c is VehicleWheel3D:
			_wheels.append(c)
			if not (c as VehicleWheel3D).use_as_steering:
				_rear.append(c)
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_hit)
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

func enter(d: Node3D) -> void:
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
	var fwd := global_transform.basis.z   # у VehicleBody3D перед = +Z
	var fspeed := v.dot(fwd)                   # вперёд > 0
	var speed := v.length()
	speed_kmh = speed * 3.6
	if driver == null:
		engine_force = 0.0
		brake = 40.0       # без водителя — на ручнике, не катится
		steering = move_toward(steering, 0.0, delta)
		_audio(delta, 0.0, speed)
		return
	# руль: плавно, на скорости меньше угол
	var steer_max := MAX_STEER * lerpf(1.0, 0.32, clampf(speed / 30.0, 0.0, 1.0))
	_steer = move_toward(_steer, steer_in * steer_max, delta * (2.6 if absf(steer_in) > 0.05 else 3.6))
	steering = _steer
	var ef := 0.0
	var br := 0.0
	if throttle > 0.05:
		if fspeed < -1.0:
			br = BRAKE * throttle           # едем назад — сначала тормозим
		elif fspeed < MAX_SPEED:
			ef = ENGINE * throttle * lerpf(1.0, 0.45, clampf(fspeed / MAX_SPEED, 0.0, 1.0))
	elif throttle < -0.05:
		if fspeed > 1.0:
			br = BRAKE * -throttle
		elif fspeed > -MAX_REVERSE:
			ef = ENGINE * 0.55 * throttle
	else:
		br = 1.2                             # накат: машина плавно замедляется
	engine_force = ef
	brake = br
	for w in _rear:
		w.brake = 60.0 if handbrake else 0.0
		w.wheel_friction_slip = 1.5 if handbrake else 2.9
	# прижим и стабилизация: аркадно, чтобы на телефоне не переворачивалась
	apply_central_force(-global_transform.basis.y * speed * 22.0)
	angular_velocity.x *= 0.985
	angular_velocity.z *= 0.985
	# перевернулась — через 2 с ставим на колёса
	if global_transform.basis.y.y < 0.3 and speed < 2.0:
		_flip_time += delta
		if _flip_time > 2.0:
			_flip_time = 0.0
			var yaw := atan2(fwd.x, fwd.z)
			global_transform = Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3(0, 1.2, 0))
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
	else:
		_flip_time = 0.0
	# коробка: передача по скорости, обороты внутри передачи
	var a := absf(fspeed)
	gear = 1
	while gear < 6 and a > GEAR_TOP[gear]:
		gear += 1
	var lo: float = GEAR_TOP[gear - 1]
	var hi: float = GEAR_TOP[gear] if gear < 6 else MAX_SPEED + 4.0
	var t := clampf((a - lo) / maxf(hi - lo, 0.1), 0.0, 1.0)
	var target := lerpf(IDLE_RPM + (1800.0 if gear > 1 else 0.0), RED_RPM * 0.92, t)
	if absf(throttle) < 0.05:
		target = lerpf(IDLE_RPM, target, 0.7)
	if fspeed < -0.5:
		gear = -1
	rpm = lerpf(rpm, target + absf(throttle) * 300.0, minf(1.0, 7.0 * delta))
	_audio(delta, throttle, speed)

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

func _on_hit(_b: Node) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if linear_velocity.length() > 5.0 and now - _last_hit > 0.6:
		_last_hit = now
		play_once("hit", -3.0)
