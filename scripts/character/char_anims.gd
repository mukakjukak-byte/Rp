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
		"l_fore": Vector3(0, -12, 0), "r_fore": Vector3(0, 12, 0),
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
	var n := keys if not loop else keys + 1
	for s in n:
		# в цикле последний ключ совпадает с первым; в разовой анимации фаза идёт ровно 0..1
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
	return {
		"l_arm": Vector3(l_pitch, 0, -ARM_DOWN + out), "r_arm": Vector3(r_pitch, 0, ARM_DOWN - out),
		"l_fore": Vector3(0, -l_elbow, 0), "r_fore": Vector3(0, r_elbow, 0),
	}

static func _walk_pose(ph: float, thigh: float, knee: float, knee_base: float, arm: float, elbow: float,
		lean: float, bob: float, twist: float, sway: float, out: float, elbow_swing: float) -> Dictionary:
	var p := ph * TAU
	var s := sin(p)
	var c := cos(p)
	var l_knee := knee_base + knee * maxf(0.0, c)
	var r_knee := knee_base + knee * maxf(0.0, -c)
	# таз: ниже всего, когда нога принимает вес (дважды за цикл), «пружинка»
	var bounce := -bob * (0.5 + 0.5 * cos(2.0 * p))
	var d := _merge({
		"_hip": Vector3(0, bounce, 0),
		"hip": Vector3(0, twist * s, sway * s),
		"waist": Vector3(lean * 0.4, -twist * 0.5 * s, -sway * 0.6 * s),
		"spine1": Vector3(lean * 0.3, -twist * 0.4 * s, -sway * 0.3 * s),
		"spine2": Vector3(lean * 0.3 + bob * 40.0 * cos(2.0 * p), -twist * 0.4 * s, 0),
		"head": Vector3(-lean * 0.7 - bob * 50.0 * cos(2.0 * p), twist * 0.3 * s, sway * 0.5 * s),
		"l_thigh": Vector3(-thigh * s - knee_base * 0.5, 0, 2),
		"r_thigh": Vector3(thigh * s - knee_base * 0.5, 0, -2),
		"l_calf": Vector3(l_knee, 0, 0),
		"r_calf": Vector3(r_knee, 0, 0),
		"l_foot": Vector3(-l_knee * 0.3 + thigh * 0.35 * s, 0, 0),
		"r_foot": Vector3(-r_knee * 0.3 - thigh * 0.35 * s, 0, 0),
	}, _arms(arm * s, -arm * s,
		elbow + elbow_swing * maxf(0.0, -s), elbow + elbow_swing * maxf(0.0, s),
		out + out * 0.5 * absf(s)))
	return d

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
	lib.add_animation("walk", _build("walk", 1.0, 16, true, func(ph):
		return _walk_pose(ph, 28.0, 45.0, 5.0, 32.0, 18.0, 4.0, 0.045, 7.0, 4.0, 4.0, 12.0)))
	lib.add_animation("run", _build("run", 0.64, 16, true, func(ph):
		return _walk_pose(ph, 46.0, 95.0, 16.0, 55.0, 70.0, 14.0, 0.09, 12.0, 3.0, 10.0, 15.0)))
	lib.add_animation("jump", _build("jump", 0.25, 1, false, func(ph):
		# прыжок «звёздочкой»: колени поджаты, руки вверх в стороны
		return _merge({
			"_hip": Vector3(0, -0.02, 0),
			"spine1": Vector3(-6, 0, 0), "spine2": Vector3(-4, 0, 0), "head": Vector3(-8, 0, 0),
			"l_thigh": Vector3(-60, 0, 8), "r_thigh": Vector3(-20, 0, -8),
			"l_calf": Vector3(95, 0, 0), "r_calf": Vector3(70, 0, 0),
			"l_foot": Vector3(-15, 0, 0), "r_foot": Vector3(15, 0, 0),
		}, _arms(-25, -25, 30, 30, 120))))
	lib.add_animation("fall", _build("fall", 0.6, 6, true, func(ph):
		var p: float = ph * TAU
		# падение: руки «мельницей», ноги болтаются
		return _merge({
			"spine1": Vector3(-6, 0, 0), "head": Vector3(-6, 4 * sin(p), 0),
			"l_thigh": Vector3(-30 + 14 * sin(p), 0, 8), "r_thigh": Vector3(-5 - 14 * sin(p), 0, -8),
			"l_calf": Vector3(40 + 10 * sin(p), 0, 0), "r_calf": Vector3(50 - 10 * sin(p), 0, 0),
		}, _arms(-20 + 30 * sin(p), -20 - 30 * sin(p), 25, 25, 85 + 10 * cos(p)))))
	lib.add_animation("land", _build("land", 0.2, 1, false, func(ph):
		# приземление: сильное приседание (squash)
		return _merge({
			"_hip": Vector3(0, -0.2, 0),
			"spine1": Vector3(18, 0, 0), "spine2": Vector3(8, 0, 0), "head": Vector3(-14, 0, 0),
			"l_thigh": Vector3(-55, 0, 6), "r_thigh": Vector3(-55, 0, -6),
			"l_calf": Vector3(95, 0, 0), "r_calf": Vector3(95, 0, 0),
			"l_foot": Vector3(-38, 0, 0), "r_foot": Vector3(-38, 0, 0),
		}, _arms(-35, -35, 35, 35, 25))))
	lib.add_animation("drive", _build("drive", 2.0, 4, true, func(ph):
		var p: float = ph * TAU
		return _merge({
			"waist": Vector3(-6, 0, 0),
			"head": Vector3(4, 3 * sin(p), 0),
			"l_thigh": Vector3(-82, 0, 6), "r_thigh": Vector3(-82, 0, -6),
			"l_calf": Vector3(78, 0, 0), "r_calf": Vector3(78, 0, 0),
			"l_foot": Vector3(-10, 0, 0), "r_foot": Vector3(-10, 0, 0),
		}, _arms(-48, -48, 38 - 2 * sin(p), 38 - 2 * sin(p), 6))))
	lib.add_animation("wave", _build("wave", 0.9, 12, true, func(ph):
		var p: float = ph * TAU
		# машет поднятой рукой, корпус пружинит и наклоняется
		return {
			"_hip": Vector3(0, -0.015 + 0.015 * cos(2.0 * p), 0),
			"hip": Vector3(0, 0, -3),
			"spine1": Vector3(0, 6, -4 + 2 * sin(p)),
			"spine2": Vector3(0, 4, -3),
			"head": Vector3(-4, 10, 8 + 3 * sin(p)),
			"l_arm": Vector3(-15, 0, 80 - 12 * sin(p)), # рука высоко вверх и машет
			"l_fore": Vector3(0, -20, 30 * sin(p)),
			"r_arm": Vector3(0, 0, ARM_DOWN - 4), "r_fore": Vector3(0, 14, 0),
			"l_thigh": Vector3(0, 0, 4), "r_thigh": Vector3(0, 0, -2),
		}))
	lib.add_animation("dance", _build("dance", 1.0, 16, true, func(ph):
		var p: float = ph * TAU
		var s := sin(p)
		# весёлый танец: пружинка в такт, корпус качается, руки «насосом» вверх-вниз
		return _merge({
			"_hip": Vector3(0.05 * s, -0.06 + 0.06 * cos(2.0 * p), 0),
			"hip": Vector3(0, 15 * s, 8 * s),
			"waist": Vector3(5, -8 * s, -6 * s),
			"spine1": Vector3(4, -6 * s, -5 * s),
			"spine2": Vector3(3, -4 * s, -3 * s),
			"head": Vector3(-6 + 8 * cos(2.0 * p), 10 * s, 6 * s),
			"l_thigh": Vector3(-18 - 18 * maxf(0.0, s), 0, 6), "r_thigh": Vector3(-18 - 18 * maxf(0.0, -s), 0, -6),
			"l_calf": Vector3(30 + 40 * maxf(0.0, s), 0, 0), "r_calf": Vector3(30 + 40 * maxf(0.0, -s), 0, 0),
			"l_foot": Vector3(-10, 0, 0), "r_foot": Vector3(-10, 0, 0),
		}, _arms(-40 - 30 * s, -40 + 30 * s, 70 + 30 * cos(2.0 * p), 70 - 30 * cos(2.0 * p), 35 + 25 * maxf(0.0, cos(2.0 * p))))))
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

