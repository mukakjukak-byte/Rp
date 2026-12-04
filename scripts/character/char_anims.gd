class_name CharAnims
extends RefCounted
## Процедурные анимации для рига Character Creator (кости CC_Base_*).
## Позы задаются в пространстве модели: модель смотрит в +Z, +X — её левая сторона.
## Угол (pitch, yaw, roll) в градусах = поворот вокруг осей X, Y, Z модели.
## Ноги/руки: отрицательный pitch = вперёд. Икра: положительный pitch = сгиб колена.
## Позвоночник: положительный pitch = наклон вперёд.

const B := {
	"hip": "CC_Base_Hip_02",
	"waist": "CC_Base_Waist_033",
	"spine1": "CC_Base_Spine01_034",
	"spine2": "CC_Base_Spine02_035",
	"neck": "CC_Base_NeckTwist01_036",
	"head": "CC_Base_Head_038",
	"l_thigh": "CC_Base_L_Thigh_04",
	"l_calf": "CC_Base_L_Calf_05",
	"l_foot": "CC_Base_L_Foot_06",
	"r_thigh": "CC_Base_R_Thigh_019",
	"r_calf": "CC_Base_R_Calf_020",
	"r_foot": "CC_Base_R_Foot_022",
	"l_clav": "CC_Base_L_Clavicle_049",
	"l_arm": "CC_Base_L_Upperarm_050",
	"l_fore": "CC_Base_L_Forearm_051",
	"l_hand": "CC_Base_L_Hand_055",
	"r_clav": "CC_Base_R_Clavicle_077",
	"r_arm": "CC_Base_R_Upperarm_078",
	"r_fore": "CC_Base_R_Forearm_079",
	"r_hand": "CC_Base_R_Hand_083",
}
const FINGERS := ["Thumb", "Index", "Mid", "Ring", "Pinky"]

var skel: Skeleton3D
var model_root: Node3D
var skel_path: String
var model_from_skel: Transform3D
var bone_idx := {}
var finger_bones: Array = [] # [{idx, side}]

func _init(p_model_root: Node3D, p_skel: Skeleton3D) -> void:
	model_root = p_model_root
	skel = p_skel
	skel_path = str(model_root.get_path_to(skel))
	var t := Transform3D.IDENTITY
	var n: Node = skel
	while n != model_root:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	model_from_skel = t
	for k in B:
		bone_idx[k] = skel.find_bone(B[k])
	for i in skel.get_bone_count():
		var bn := skel.get_bone_name(i)
		for f in FINGERS:
			if bn.begins_with("CC_Base_L_" + f) or bn.begins_with("CC_Base_R_" + f):
				finger_bones.append({"idx": i, "side": "L" if "_L_" in bn else "R", "thumb": f == "Thumb"})

func is_valid() -> bool:
	for k in bone_idx:
		if bone_idx[k] < 0:
			return false
	return true

func _global_rest_q(i: int) -> Quaternion:
	var b := (model_from_skel * skel.get_bone_global_rest(i)).basis.orthonormalized()
	return b.get_rotation_quaternion()

func _local_q(i: int, euler_deg: Vector3) -> Quaternion:
	var r := Basis(Vector3.RIGHT, deg_to_rad(euler_deg.x)) * Basis(Vector3.UP, deg_to_rad(euler_deg.y)) * Basis(Vector3.BACK, deg_to_rad(euler_deg.z))
	var g := _global_rest_q(i)
	var delta := g.inverse() * r.get_rotation_quaternion() * g
	return skel.get_bone_rest(i).basis.get_rotation_quaternion() * delta

func _local_hip_pos(offset_model: Vector3) -> Vector3:
	var i: int = bone_idx["hip"]
	var parent := skel.get_bone_parent(i)
	var pb := model_from_skel.basis
	if parent >= 0:
		pb = (model_from_skel * skel.get_bone_global_rest(parent)).basis
	return skel.get_bone_rest(i).origin + pb.inverse() * offset_model

## Базовая поза: руки опущены из A-позы вдоль тела, но не внутрь торса
## (ARM_DOWN подобран tools/pose_test.gd: при 62° кисти уходили в бёдра).
const ARM_DOWN := 47.0

static func base_pose() -> Dictionary:
	return {
		"l_arm": Vector3(0, 0, -ARM_DOWN), "r_arm": Vector3(0, 0, ARM_DOWN),
		"l_fore": elbow_l(12), "r_fore": elbow_r(12),
	}

static func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var r := a.duplicate()
	for k in b:
		r[k] = b[k]
	return r

## Собирает анимацию из функции позы f(phase 0..1) -> {bone: Vector3, "_hip": Vector3}.
func _build(name: String, length: float, keys: int, loop: bool, f: Callable, finger_curl: float = 25.0) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tracks := {}
	for k in B:
		var t := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t, skel_path + ":" + B[k])
		anim.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC if loop or keys > 2 else Animation.INTERPOLATION_LINEAR)
		tracks[k] = t
	var hip_pos := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(hip_pos, skel_path + ":" + B["hip"])
	anim.track_set_interpolation_type(hip_pos, Animation.INTERPOLATION_CUBIC if loop or keys > 2 else Animation.INTERPOLATION_LINEAR)
	# В цикле НЕ ставим ключ в самом конце (он равен первому): кубическая интерполяция со
	# «склейкой» цикла получала отрезок нулевой длины, делила на ноль, и таз улетал на сотни
	# метров — персонаж на миг пропадал, когда стоял. Замыкание цикла делает loop_wrap.
	for t in anim.get_track_count():
		anim.track_set_interpolation_loop_wrap(t, loop)
	var n := keys
	for s in n:
		# в разовой анимации фаза идёт ровно 0..1
		var ph := float(s) / float(keys) if loop else (float(s) / float(keys - 1) if keys > 1 else 0.0)
		var pose: Dictionary = _merge(base_pose(), f.call(ph))
		var time := ph * length if loop else ph * length
		for k in B:
			var e: Vector3 = pose.get(k, Vector3.ZERO)
			anim.rotation_track_insert_key(tracks[k], time, _local_q(bone_idx[k], e))
		anim.position_track_insert_key(hip_pos, time, _local_hip_pos(pose.get("_hip", Vector3.ZERO)))
	# Пальцы — статичный лёгкий сгиб, чтобы кисти не были «досками».
	for fb in finger_bones:
		var t := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t, skel_path + ":" + skel.get_bone_name(fb.idx))
		var sgn := 1.0 if fb.side == "L" else -1.0
		var e := Vector3(0, 0, -finger_curl * sgn) if not fb.thumb else Vector3(0, -10 * sgn, 0)
		anim.rotation_track_insert_key(t, 0.0, skel.get_bone_rest(fb.idx).basis.get_rotation_quaternion() * _finger_delta(fb.idx, e))
	return anim

func _finger_delta(i: int, e: Vector3) -> Quaternion:
	# Сгиб пальца вокруг его локальной оси, перпендикулярной ладони (приблизительно).
	var r := Basis(Vector3.RIGHT, deg_to_rad(e.x)) * Basis(Vector3.UP, deg_to_rad(e.y)) * Basis(Vector3.BACK, deg_to_rad(e.z))
	var g := _global_rest_q(i)
	return g.inverse() * r.get_rotation_quaternion() * g

# ------------------------------------------------------------------ позы
# Мультяшный стиль: пружинистый шаг (таз проседает на каждом шаге), раскачка
# корпуса, широкие махи руками, высоко поднятые колени на бегу.

## Руки: pitch < 0 — вперёд; out — насколько рука отведена от тела (меньше ARM_DOWN — дальше от тела).
static func _arms(l_pitch: float, r_pitch: float, l_elbow: float, r_elbow: float, out := 0.0) -> Dictionary:
	# при согнутом локте плечо доворачивается внутрь, иначе предплечье уходит в сторону, а не вперёд
	# (у поднятой вверх руки поворот не нужен)
	var k := 0.4 * (1.0 - smoothstep(50.0, 90.0, out))
	return {
		"l_arm": Vector3(l_pitch, -l_elbow * k, -ARM_DOWN + out), "r_arm": Vector3(r_pitch, r_elbow * k, ARM_DOWN - out),
		"l_fore": elbow_l(l_elbow), "r_fore": elbow_r(r_elbow),
	}

## Сгиб локтя. Ось локтя у рига CC в A-позе наклонена на 45°, поэтому сгиб — равные pitch и yaw
## (подобрано по снимкам tools/pose_try.gd). Сгиб только по yaw выворачивал кисть наружу.
static func elbow_l(bend: float) -> Vector3:
	return Vector3(-bend * 0.7, -bend * 0.7, 0)

static func elbow_r(bend: float) -> Vector3:
	return Vector3(-bend * 0.7, bend * 0.7, 0)

## Зеркальная поза: левое ↔ правое, yaw и roll меняют знак.
static func mirror(p: Dictionary) -> Dictionary:
	var r := {}
	for k in p:
		var v: Vector3 = p[k]
		var nk: String = k
		if k.begins_with("l_"):
			nk = "r_" + k.substr(2)
		elif k.begins_with("r_"):
			nk = "l_" + k.substr(2)
		if k == "_hip":
			r[nk] = Vector3(-v.x, v.y, v.z)
		else:
			r[nk] = Vector3(v.x, -v.y, -v.z)
	return r

## Огибающая разовой анимации: 0 в начале и в конце, 1 в середине (плавный вход/выход из idle).
static func _env(ph: float, edge := 0.22) -> float:
	return smoothstep(0.0, edge, ph) * smoothstep(1.0, 1.0 - edge, ph)

## Плавный переход 0→1 на отрезке фазы [a, b].
static func _seg(ph: float, a: float, b: float) -> float:
	return smoothstep(a, b, ph)

## Поза idle в фазе p (радианы) — основа, поверх которой играются idle-вариации.
static func _idle_pose(p: float) -> Dictionary:
	return _merge({
		"_hip": Vector3(0.018 * sin(p * 0.5 + 0.3), -0.008 + 0.008 * cos(p), 0),
		"hip": Vector3(0, 0, 2.5 * sin(p * 0.5)),
		"waist": Vector3(0, 0, -1.5 * sin(p * 0.5)),
		"spine1": Vector3(2.0 * sin(p), 0, -1.0 * sin(p * 0.5)),
		"spine2": Vector3(2.0 * sin(p), 0, 0),
		"head": Vector3(-2.0 * sin(p), 6.0 * sin(p * 0.5), 3.0 * sin(p * 0.5 + 1.0)),
		"l_thigh": Vector3(0, 0, 3 - 2.5 * sin(p * 0.5)), "r_thigh": Vector3(0, 0, -3 - 2.5 * sin(p * 0.5)),
		"l_calf": Vector3(3 + 3 * maxf(0.0, sin(p * 0.5)), 0, 0), "r_calf": Vector3(3 + 3 * maxf(0.0, -sin(p * 0.5)), 0, 0),
	}, _arms(3.0 * sin(p), 3.0 * sin(p + 0.5), 16 + 3 * sin(p), 16 + 3 * sin(p), 1.5 + 1.5 * sin(p)))

## Смешать позу b поверх a с весом w (углы и смещение таза).
static func _mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var r := a.duplicate()
	for k in b:
		var base: Vector3 = a.get(k, base_pose().get(k, Vector3.ZERO))
		r[k] = base.lerp(b[k], w)
	return r

func build_library() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	# дыхание + перенос веса с ноги на ногу, голова чуть покачивается
	lib.add_animation("idle", _build("idle", 2.4, 12, true, func(ph): return _idle_pose(ph * TAU)))
	_add_idle_variations(lib)
	# Ходьба, бег, прыжки, танец — ручные ключевые позы (как у аниматора), между ними — кубическая
	# интерполяция. Вторая половина цикла — зеркало первой.
	lib.add_animation("walk", _build_keys("walk", 1.05, true, _cycle(_walk_keys()), 30.0))
	lib.add_animation("run", _build_keys("run", 0.66, true, _cycle(_run_keys()), 70.0))
	lib.add_animation("jump", _build_keys("jump", 0.35, false, _jump_keys(), 40.0))
	lib.add_animation("fall", _build_keys("fall", 0.9, true, _fall_keys(), 35.0))
	lib.add_animation("land", _build_keys("land", 0.22, false, _land_keys(), 40.0))
	lib.add_animation("wave", _build_keys("wave", 1.0, true, _wave_keys(), 20.0))
	lib.add_animation("dance", _build_keys("dance", 2.0, true, _dance_keys(), 30.0))
	lib.add_animation("drive", _build_keys("drive", 2.0, true, [[0.0, _merge({
			"waist": Vector3(-6, 0, 0), "head": Vector3(4, 0, 0),
			"l_thigh": Vector3(-82, 0, 6), "r_thigh": Vector3(-82, 0, -6),
			"l_calf": Vector3(78, 0, 0), "r_calf": Vector3(78, 0, 0),
			"l_foot": Vector3(-10, 0, 0), "r_foot": Vector3(-10, 0, 0),
		}, _arms(-48, -48, 40, 40, 6))]], 40.0))
	return lib

# ------------------------------------------------------------------ «живое» стояние
# Разовые анимации, которые персонаж играет сам, если долго стоит без дела.
# Все начинаются и заканчиваются позой idle (фаза 0), поэтому переходы мягкие.

func _add_idle_variations(lib: AnimationLibrary) -> void:
	# осматривается: голова влево, пауза, вправо, пауза, обратно; корпус чуть следом
	lib.add_animation("idle_look", _build("idle_look", 4.2, 28, false, func(ph):
		var yaw := 55.0 * (_seg(ph, 0.08, 0.28) - _seg(ph, 0.42, 0.62)) - 45.0 * (_seg(ph, 0.42, 0.62) - _seg(ph, 0.78, 0.95))
		var tilt := 6.0 * sin(ph * TAU)
		var pose := _idle_pose(ph * TAU * 1.75)
		return _merge(pose, {
			"head": Vector3(-3.0 + 3.0 * sin(ph * TAU * 2.0), yaw * 0.75, tilt),
			"neck": Vector3(0, yaw * 0.25, 0),
			"spine2": Vector3(2.0, yaw * 0.15, 0),
			"spine1": Vector3(1.0, yaw * 0.08, 0),
		})))
	# смотрит на часы на левой руке
	lib.add_animation("idle_watch", _build("idle_watch", 3.4, 24, false, func(ph):
		var w := _env(ph, 0.25)
		var pose := _idle_pose(ph * TAU * 1.4)
		return _mix(pose, {
			# ось локтя у рига наклонная: сгиб = равные pitch и yaw (подобрано tools/pose_try.gd)
			"l_arm": Vector3(-30, -55, -40), "l_fore": Vector3(-70, -70, 0),
			"l_clav": Vector3(0, 0, 6),
			"head": Vector3(26, 22, 6), "neck": Vector3(6, 6, 0),
			"spine2": Vector3(4, 6, 0),
			"r_arm": Vector3(4, 0, ARM_DOWN - 2), "r_fore": Vector3(0, 18, 0),
		}, w)))
	# потягивается: руки вверх, прогиб назад, на носочки
	lib.add_animation("idle_stretch", _build("idle_stretch", 3.6, 26, false, func(ph):
		var w := _env(ph, 0.3)
		var shake := 2.5 * sin(ph * TAU * 6.0) * w
		var pose := _idle_pose(ph * TAU)
		return _mix(pose, {
			"_hip": Vector3(0, 0.035, 0),
			"l_arm": Vector3(-10, 0, 118 + shake), "r_arm": Vector3(-10, 0, -118 - shake),
			"l_fore": Vector3(0, -25, 0), "r_fore": Vector3(0, 25, 0),
			"l_clav": Vector3(0, 0, 14), "r_clav": Vector3(0, 0, -14),
			"spine1": Vector3(-7, 0, 0), "spine2": Vector3(-9, 0, 0), "head": Vector3(-16, 0, 0),
			"l_foot": Vector3(-22, 0, 0), "r_foot": Vector3(-22, 0, 0),
		}, w)))
	# чешет затылок правой рукой, голова наклонена
	lib.add_animation("idle_scratch", _build("idle_scratch", 2.8, 28, false, func(ph):
		var w := _env(ph, 0.28)
		var sc := 10.0 * sin(ph * TAU * 7.0) * _seg(ph, 0.3, 0.4) * (1.0 - _seg(ph, 0.65, 0.75))
		var pose := _idle_pose(ph * TAU)
		return _mix(pose, {
			"r_arm": Vector3(-40, 0, -90), "r_fore": Vector3(-100 + sc, 100 - sc, 0),
			"r_clav": Vector3(0, 0, -10),
			"head": Vector3(12, -10, -16), "neck": Vector3(4, 0, -4),
			"spine2": Vector3(2, 0, -3),
			"l_arm": Vector3(4, 0, -ARM_DOWN + 2), "l_fore": Vector3(0, -18, 0),
		}, w)))
	# разминает шею (круг головой) и переносит вес
	lib.add_animation("idle_shift", _build("idle_shift", 3.0, 26, false, func(ph):
		var w := _env(ph, 0.2)
		var a: float = ph * TAU
		var pose := _idle_pose(a)
		return _mix(pose, {
			"_hip": Vector3(0.05, -0.01, 0),
			"hip": Vector3(0, 0, 6), "waist": Vector3(0, 0, -4),
			"head": Vector3(14 * sin(a), 10 * cos(a), 14 * cos(a)),
			"neck": Vector3(4 * sin(a), 0, 4 * cos(a)),
			"l_thigh": Vector3(0, 0, 8), "r_thigh": Vector3(-6, 0, -1), "r_calf": Vector3(14, 0, 0),
			"l_clav": Vector3(0, 0, 4 * sin(a * 2.0)), "r_clav": Vector3(0, 0, -4 * sin(a * 2.0)),
		}, w)))
	# руки в боки, оглядывается по сторонам с лёгким покачиванием
	lib.add_animation("idle_hips", _build("idle_hips", 3.8, 28, false, func(ph):
		var w := _env(ph, 0.2)
		var a: float = ph * TAU
		var pose := _idle_pose(a)
		return _mix(pose, {
			"l_arm": Vector3(15, 0, -10), "l_fore": Vector3(0, -115, 0),
			"r_arm": Vector3(15, 0, 10), "r_fore": Vector3(0, 115, 0),
			"spine2": Vector3(-3, 6 * sin(a), 0), "head": Vector3(-4, 18 * sin(a), 3 * sin(a * 2.0)),
			"hip": Vector3(0, 0, 3 * sin(a)), "_hip": Vector3(0.02 * sin(a), 0, 0),
		}, w)))


# ------------------------------------------------------------------ ключевые позы
# Соглашения: бедро pitch < 0 — нога вперёд; голень > 0 — сгиб колена; стопа < 0 — носок вверх,
# > 0 — носок вниз (толчок). Корпус pitch > 0 — наклон вперёд; голова > 0 — взгляд вниз.
# yaw > 0 — поворот влево (правое плечо вперёд); roll > 0 — левый бок вверх.

## Анимация из ключевых поз: keys = [[доля 0..1, поза], ...]; в цикле первая поза повторяется в конце.
func _build_keys(name: String, length: float, loop: bool, keys: Array, finger_curl := 25.0) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var all := keys.duplicate()   # в цикле конец замыкает loop_wrap (см. _build)
	var tracks := {}
	for k in B:
		var t := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t, skel_path + ":" + B[k])
		anim.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
		anim.track_set_interpolation_loop_wrap(t, loop)
		tracks[k] = t
	var hip_pos := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(hip_pos, skel_path + ":" + B["hip"])
	anim.track_set_interpolation_type(hip_pos, Animation.INTERPOLATION_CUBIC)
	anim.track_set_interpolation_loop_wrap(hip_pos, loop)
	for kp in all:
		var time: float = kp[0] * length
		var pose: Dictionary = _merge(base_pose(), kp[1])
		for k in B:
			anim.rotation_track_insert_key(tracks[k], time, _local_q(bone_idx[k], pose.get(k, Vector3.ZERO)))
		anim.position_track_insert_key(hip_pos, time, _local_hip_pos(pose.get("_hip", Vector3.ZERO)))
	for fb in finger_bones:
		var t := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t, skel_path + ":" + skel.get_bone_name(fb.idx))
		var sgn := 1.0 if fb.side == "L" else -1.0
		var e := Vector3(0, 0, -finger_curl * sgn) if not fb.thumb else Vector3(0, -10 * sgn, 0)
		anim.rotation_track_insert_key(t, 0.0, skel.get_bone_rest(fb.idx).basis.get_rotation_quaternion() * _finger_delta(fb.idx, e))
	return anim

## Полцикла → полный цикл: вторая половина — зеркало первой (другая нога).
static func _cycle(half: Array) -> Array:
	var out := half.duplicate()
	for kp in half:
		out.append([kp[0] + 0.5, mirror(kp[1])])
	return out

## Присед на d градусов в коленях (бедро, голень, стопа согласованы — стопы остаются на земле).
static func _knees(d: float) -> Dictionary:
	return {
		"l_thigh": Vector3(-d * 0.6, 0, 3), "r_thigh": Vector3(-d * 0.6, 0, -3),
		"l_calf": Vector3(d, 0, 0), "r_calf": Vector3(d, 0, 0),
		"l_foot": Vector3(-d * 0.42, 0, 0), "r_foot": Vector3(-d * 0.42, 0, 0),
		"_hip": Vector3(0, -d * 0.0022, 0),
	}

## Кисть на поясе (руки в боки) — подобрано по снимкам.
static func _hand_on_hip_l() -> Dictionary:
	return {"l_arm": Vector3(15, 0, -10), "l_fore": Vector3(0, -115, 0)}

func _walk_keys() -> Array:
	# левая нога впереди: контакт → просадка → перенос → толчок
	var contact := _merge({
		"_hip": Vector3(0, -0.012, 0), "hip": Vector3(0, -6, 0),
		"waist": Vector3(3, 2, 0), "spine1": Vector3(2, 2, 0), "spine2": Vector3(2, 5, 0), "head": Vector3(-3, -4, 0),
		"l_thigh": Vector3(-26, 0, 2), "l_calf": Vector3(4, 0, 0), "l_foot": Vector3(-12, 0, 0),
		"r_thigh": Vector3(16, 0, -2), "r_calf": Vector3(22, 0, 0), "r_foot": Vector3(18, 0, 0),
	}, _arms(20, -24, 14, 28, 3))
	var down := _merge({
		"_hip": Vector3(0.012, -0.045, 0), "hip": Vector3(0, -3, 3),
		"waist": Vector3(4, 1, -1), "spine1": Vector3(3, 1, -1), "spine2": Vector3(3, 3, 0), "head": Vector3(-1, -2, 1),
		"l_thigh": Vector3(-18, 0, 2), "l_calf": Vector3(20, 0, 0), "l_foot": Vector3(-4, 0, 0),
		"r_thigh": Vector3(12, 0, -2), "r_calf": Vector3(45, 0, 0), "r_foot": Vector3(25, 0, 0),
	}, _arms(14, -18, 16, 30, 3))
	var passing := _merge({
		"_hip": Vector3(0.02, 0.0, 0), "hip": Vector3(0, 0, 4),
		"waist": Vector3(3, 0, -2), "spine1": Vector3(2, 0, -1), "spine2": Vector3(2, 0, 0), "head": Vector3(-3, 0, 1),
		"l_thigh": Vector3(-2, 0, 2), "l_calf": Vector3(6, 0, 0), "l_foot": Vector3(-2, 0, 0),
		"r_thigh": Vector3(-14, 0, -2), "r_calf": Vector3(62, 0, 0), "r_foot": Vector3(-5, 0, 0),
	}, _arms(2, -2, 18, 20, 3))
	var up := _merge({
		"_hip": Vector3(0.01, 0.018, 0), "hip": Vector3(0, 3, 2),
		"waist": Vector3(3, -1, -1), "spine1": Vector3(2, -1, 0), "spine2": Vector3(2, -3, 0), "head": Vector3(-4, 2, 0),
		"l_thigh": Vector3(12, 0, 2), "l_calf": Vector3(6, 0, 0), "l_foot": Vector3(14, 0, 0),
		"r_thigh": Vector3(-28, 0, -2), "r_calf": Vector3(24, 0, 0), "r_foot": Vector3(-14, 0, 0),
	}, _arms(-16, 14, 26, 14, 3))
	return [[0.0, contact], [0.12, down], [0.25, passing], [0.375, up]]

func _run_keys() -> Array:
	# корпус наклонён, локти согнуты под 90°, руки у тела; фаза полёта
	var torso := {"waist": Vector3(10, 0, 0), "spine1": Vector3(6, 0, 0)}
	var contact := _merge(torso, _merge({
		"_hip": Vector3(0, -0.02, 0), "hip": Vector3(0, -10, 0), "spine2": Vector3(4, 9, 0), "head": Vector3(-12, -7, 0),
		"l_thigh": Vector3(-40, 0, 3), "l_calf": Vector3(20, 0, 0), "l_foot": Vector3(-12, 0, 0),
		"r_thigh": Vector3(22, 0, -3), "r_calf": Vector3(40, 0, 0), "r_foot": Vector3(25, 0, 0),
	}, _arms(35, -45, 70, 85, 10)))
	var down := _merge(torso, _merge({
		"_hip": Vector3(0.015, -0.08, 0), "hip": Vector3(0, -6, 4), "spine2": Vector3(5, 6, 0), "head": Vector3(-10, -4, 1),
		"l_thigh": Vector3(-30, 0, 3), "l_calf": Vector3(45, 0, 0), "l_foot": Vector3(-6, 0, 0),
		"r_thigh": Vector3(5, 0, -3), "r_calf": Vector3(80, 0, 0), "r_foot": Vector3(20, 0, 0),
	}, _arms(25, -35, 75, 90, 10)))
	var push := _merge(torso, _merge({
		"_hip": Vector3(0.01, 0.0, 0), "hip": Vector3(0, 4, 2), "spine2": Vector3(4, -4, 0), "head": Vector3(-12, 3, 0),
		"l_thigh": Vector3(18, 0, 3), "l_calf": Vector3(12, 0, 0), "l_foot": Vector3(30, 0, 0),
		"r_thigh": Vector3(-50, 0, -3), "r_calf": Vector3(80, 0, 0), "r_foot": Vector3(-10, 0, 0),
	}, _arms(-30, 30, 85, 70, 10)))
	var flight := _merge(torso, _merge({
		"_hip": Vector3(0, 0.06, 0), "hip": Vector3(0, 9, 0), "spine2": Vector3(4, -8, 0), "head": Vector3(-12, 6, 0),
		"l_thigh": Vector3(25, 0, 3), "l_calf": Vector3(95, 0, 0), "l_foot": Vector3(20, 0, 0),
		"r_thigh": Vector3(-55, 0, -3), "r_calf": Vector3(55, 0, 0), "r_foot": Vector3(-15, 0, 0),
	}, _arms(-45, 35, 85, 70, 10)))
	return [[0.0, contact], [0.1, down], [0.22, push], [0.36, flight]]

func _jump_keys() -> Array:
	# толчок: тело вытянуто, руки летят вверх → группировка «звёздочкой» на пике
	var stretch := _merge({
		"spine1": Vector3(-4, 0, 0), "spine2": Vector3(-4, 0, 0), "head": Vector3(-10, 0, 0),
		"l_thigh": Vector3(-8, 0, 3), "r_thigh": Vector3(6, 0, -3),
		"l_calf": Vector3(10, 0, 0), "r_calf": Vector3(15, 0, 0),
		"l_foot": Vector3(30, 0, 0), "r_foot": Vector3(35, 0, 0),
	}, _arms(-25, -25, 18, 18, 140))
	var tuck := _merge({
		"_hip": Vector3(0, -0.03, 0),
		"spine1": Vector3(-6, 0, 0), "spine2": Vector3(-5, 0, 0), "head": Vector3(-10, 0, 0),
		"l_thigh": Vector3(-65, 0, 8), "r_thigh": Vector3(-22, 0, -8),
		"l_calf": Vector3(95, 0, 0), "r_calf": Vector3(70, 0, 0),
		"l_foot": Vector3(-10, 0, 0), "r_foot": Vector3(20, 0, 0),
	}, _arms(-25, -25, 35, 35, 118))
	return [[0.0, stretch], [1.0, tuck]]

func _fall_keys() -> Array:
	# падение: руки «мельницей» над головой, ноги семенят в воздухе
	var a := _merge({
		"spine1": Vector3(-5, 3, 0), "spine2": Vector3(-4, 4, 0), "head": Vector3(6, -4, 0),
		"l_thigh": Vector3(-42, 0, 8), "l_calf": Vector3(70, 0, 0), "l_foot": Vector3(-5, 0, 0),
		"r_thigh": Vector3(-8, 0, -8), "r_calf": Vector3(35, 0, 0), "r_foot": Vector3(15, 0, 0),
	}, _arms(-35, 35, 35, 55, 0))
	a["l_arm"] = Vector3(-35, 0, -ARM_DOWN + 125)
	a["r_arm"] = Vector3(35, 0, ARM_DOWN - 95)
	var b := _merge({
		"spine1": Vector3(-5, 0, 0), "spine2": Vector3(-4, 0, 0), "head": Vector3(6, 0, 0),
		"l_thigh": Vector3(-25, 0, 8), "l_calf": Vector3(55, 0, 0), "l_foot": Vector3(5, 0, 0),
		"r_thigh": Vector3(-25, 0, -8), "r_calf": Vector3(50, 0, 0), "r_foot": Vector3(5, 0, 0),
	}, _arms(0, 0, 40, 45, 108))
	return _cycle([[0.0, a], [0.25, b]])

func _land_keys() -> Array:
	var squash := _merge(_knees(100), _merge({
		"_hip": Vector3(0, -0.22, 0),
		"waist": Vector3(10, 0, 0), "spine1": Vector3(14, 0, 0), "spine2": Vector3(6, 0, 0), "head": Vector3(-16, 0, 0),
	}, _arms(-35, -35, 35, 35, 25)))
	var recover := _merge(_knees(45), _merge({
		"_hip": Vector3(0, -0.09, 0),
		"waist": Vector3(4, 0, 0), "spine1": Vector3(6, 0, 0), "head": Vector3(-6, 0, 0),
	}, _arms(-15, -15, 25, 25, 12)))
	return [[0.0, squash], [1.0, recover]]

func _wave_keys() -> Array:
	var keys := []
	for i in 4:
		var sw: float = [0.0, 1.0, 0.0, -1.0][i]
		keys.append([i * 0.25, {
			"_hip": Vector3(0, -0.015 + 0.015 * absf(sw), 0),
			"hip": Vector3(0, 0, -3),
			"spine1": Vector3(0, 6, -4 + 2 * sw), "spine2": Vector3(0, 4, -3),
			"head": Vector3(-4, 10, 8 + 3 * sw),
			"l_arm": Vector3(-15, 0, 80 - 10 * sw), "l_fore": Vector3(0, -20, 32 * sw),
			"r_arm": Vector3(0, 0, ARM_DOWN - 4), "r_fore": elbow_r(16),
			"l_thigh": Vector3(0, 0, 4), "r_thigh": Vector3(0, 0, -2),
		}])
	return keys

func _dance_keys() -> Array:
	# 8 счётов: качаемся с рукой вверх ↔ хлопок перед собой; затем «руки вверх» с качкой бёдрами
	var point := _merge(_knees(25), _merge(_hand_on_hip_l(), {
		"_hip": Vector3(-0.06, -0.05, 0), "hip": Vector3(0, 10, -6),
		"waist": Vector3(2, -4, 3), "spine1": Vector3(0, -4, 3), "spine2": Vector3(0, -4, 2), "head": Vector3(-6, 10, 8),
		"r_arm": Vector3(-15, 0, ARM_DOWN - 130), "r_fore": elbow_r(12),
	}))
	var clap := _merge(_knees(42), _merge({
		"_hip": Vector3(0, -0.1, 0), "spine1": Vector3(6, 0, 0), "head": Vector3(10, 0, 0),
	}, _arms(-55, -55, 85, 85, 12)))
	var clap2 := clap.duplicate()
	clap2["head"] = Vector3(-6, 0, 0)
	var up := _merge(_knees(18), _merge({
		"_hip": Vector3(0.05, -0.03, 0), "hip": Vector3(0, -14, 4),
		"spine2": Vector3(-4, 12, -3), "head": Vector3(-12, -6, -4),
	}, _arms(-10, -10, 22, 22, 128)))
	var pump := _merge(_knees(38), _merge({
		"_hip": Vector3(0, -0.085, 0), "spine1": Vector3(4, 0, 0), "head": Vector3(6, 0, 0),
	}, _arms(10, 10, 55, 55, 108)))
	return [[0.0, point], [0.125, clap], [0.25, mirror(point)], [0.375, clap2],
		[0.5, up], [0.625, pump], [0.75, mirror(up)], [0.875, pump]]

