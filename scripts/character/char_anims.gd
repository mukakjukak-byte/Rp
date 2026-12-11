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
	"jaw": "CC_Base_JawRoot_040",
}
const FINGERS := ["Thumb", "Index", "Mid", "Ring", "Pinky"]

var skel: Skeleton3D
var model_root: Node3D
var skel_path: String
var model_from_skel: Transform3D
var bone_idx := {}
var finger_bones: Array = [] # [{idx, side}]
var _toe_idx := {}        # "l"/"r" → индекс ToeBase (для направления стопы)
var _chains := {}         # индекс кости → цепочка индексов от корня (для FK)
var _rest_q := {}         # кэш _global_rest_q
var _ik: CharIK           # ноги по ИК (стопы на земле)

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
	_toe_idx["l"] = skel.find_bone("CC_Base_L_ToeBase_08")
	_toe_idx["r"] = skel.find_bone("CC_Base_R_ToeBase_023")
	for i in skel.get_bone_count():
		var bn := skel.get_bone_name(i)
		for f in FINGERS:
			if bn.begins_with("CC_Base_L_" + f) or bn.begins_with("CC_Base_R_" + f):
				finger_bones.append({"idx": i, "side": "L" if "_L_" in bn else "R", "thumb": f == "Thumb"})
	if is_valid():
		_ik = CharIK.new(self)

func is_valid() -> bool:
	for k in bone_idx:
		if bone_idx[k] < 0:
			return false
	return true

func _global_rest_q(i: int) -> Quaternion:
	if _rest_q.has(i):
		return _rest_q[i]
	var b := (model_from_skel * skel.get_bone_global_rest(i)).basis.orthonormalized()
	_rest_q[i] = b.get_rotation_quaternion()
	return _rest_q[i]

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
## (ARM_DOWN подобран по снимкам: при 47° руки торчали в стороны, при 62° кисти уходили в бёдра).
const ARM_DOWN := 58.0
## Кисть в покое: ладонь к бедру, запястье не выгнуто наружу (без этого кисть «доской» смотрела назад).
const HAND_L := Vector3(0, -15, -15)
const HAND_R := Vector3(0, 15, 15)
## Знак «рот открыт» для челюсти (подобран по снимку лица)
const JAW_OPEN := 1.0

static func base_pose() -> Dictionary:
	return {
		"l_arm": Vector3(0, -5, -ARM_DOWN), "r_arm": Vector3(0, 5, ARM_DOWN),
		"l_fore": elbow_l(16), "r_fore": elbow_r(16),
		"l_hand": HAND_L, "r_hand": HAND_R,
	}

## Стопа стоит на земле в обычной стойке: x — от оси, z — вперёд, roll — перекат (°, > 0 носок вверх,
## < 0 — пятка поднята), yaw — разворот носка наружу.
func _stand_foot(side: String, x := 0.1, z := 0.0, roll := 0.0, yaw := 8.0, lift := 0.0) -> Array:
	var sg := 1.0 if side == "l" else -1.0
	var fr := _ik.foot_roll(Vector3(sg * x, 0, z), roll, side, lift)
	fr[1] = Basis(Vector3.UP, deg_to_rad(sg * (yaw - 4.7))) * (fr[1] as Vector3)
	return fr

## Окончательная поза: база + ИК ног, если в позе есть "_plant" (обе стопы в стойке)
## или "_lf"/"_rf" ([позиция лодыжки, направление носка]). "_lr"/"_rr" — перекат стопы в стойке,
## "_lz"/"_rz" — стопа вперёд/назад, "_lx"/"_rx" — ширина.
func _finalize(p: Dictionary) -> Dictionary:
	var pose := _merge(base_pose(), p)
	if _ik == null:
		return pose
	for side: String in ["l", "r"]:
		var tgt = pose.get("_" + side + "f")
		if tgt == null and pose.get("_plant", false):
			tgt = _stand_foot(side, pose.get("_" + side + "x", 0.1), pose.get("_" + side + "z", 0.0), pose.get("_" + side + "r", 0.0))
		if tgt != null:
			if not pose.has(side + "_thigh"):
				pose[side + "_thigh"] = Vector3(0, 0, 3 if side == "l" else -3)
			if not pose.has(side + "_calf"):
				pose[side + "_calf"] = Vector3(8, 0, 0)
			_ik.solve_leg(pose, side, tgt[0], tgt[1])
	return pose

static func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var r := a.duplicate()
	for k in b:
		r[k] = b[k]
	return r

## Собирает анимацию из функции позы f(phase 0..1) -> {bone: Vector3, "_hip": Vector3}.
func _build(name: String, length: float, keys: int, loop: bool, f: Callable, finger_curl: float = 35.0) -> Animation:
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
		var pose: Dictionary = _finalize(f.call(ph))
		var time := ph * length if loop else ph * length
		for k in B:
			var e: Vector3 = pose.get(k, Vector3.ZERO)
			anim.rotation_track_insert_key(tracks[k], time, _local_q(bone_idx[k], e))
		anim.position_track_insert_key(hip_pos, time, _local_hip_pos(pose.get("_hip", Vector3.ZERO)))
	# Пальцы — статичный лёгкий сгиб, чтобы кисти не были «досками».
	for fb in finger_bones:
		var t := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t, skel_path + ":" + skel.get_bone_name(fb.idx))
		anim.rotation_track_insert_key(t, 0.0, _finger_q(fb, finger_curl))
	return anim

## Сгиб пальца на c градусов: вокруг оси Y модели (подобрано по снимкам кисти: так пальцы
## сжимаются в кулак у обеих рук), большой палец — вполовину.
func _finger_q(fb: Dictionary, c: float) -> Quaternion:
	var sgn := 1.0 if fb.side == "L" else -1.0
	var e := Vector3(0, c * sgn, 0) if not fb.thumb else Vector3(0, c * 0.4 * sgn, 0)
	return skel.get_bone_rest(fb.idx).basis.get_rotation_quaternion() * _finger_delta(fb.idx, e)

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
		var nk: String = k
		if k.begins_with("l_"):
			nk = "r_" + k.substr(2)
		elif k.begins_with("r_"):
			nk = "l_" + k.substr(2)
		elif k.length() == 3 and k.begins_with("_l"):
			nk = "_r" + k.substr(2)
		elif k.length() == 3 and k.begins_with("_r"):
			nk = "_l" + k.substr(2)
		if not p[k] is Vector3:
			r[nk] = p[k]
			continue
		var v: Vector3 = p[k]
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
	# p — 0..TAU за цикл (6 с): вес медленно перетекает с ноги на ногу, два вдоха за цикл
	var b := sin(2.0 * p)                  # вдох > 0
	var w := sin(p)                        # вес на левой > 0
	var w2 := sin(p + 1.3)
	return _merge({
		"_plant": true, "_lx": 0.11, "_rx": 0.115, "_lz": 0.035, "_rz": -0.03,
		"_hip": Vector3(0.028 * w, -0.014 + 0.003 * b, 0.006 * w2),
		"hip": Vector3(0.5, 2.0 * w2, 3.2 * w),
		"waist": Vector3(1.0 + 0.5 * b, -1.2 * w2, -2.2 * w),
		"spine1": Vector3(-0.6 * b, -0.6 * w2, -0.8 * w),
		"spine2": Vector3(-1.2 * b, 0, 0),
		"neck": Vector3(0.5 * b, 0.8 * w2, 0.6 * w),
		"head": Vector3(-1.0 - 0.8 * b, 2.0 * sin(p * 0.5), 2.0 * w + 1.0 * sin(p * 0.5 + 1.0)),
		"l_clav": Vector3(0, 0, 1.6 * b), "r_clav": Vector3(0, 0, -1.6 * b),
		"jaw": Vector3(0, 0, 0),
	}, _arms(2.0 + 2.0 * sin(p + 0.6), 2.0 + 2.0 * sin(p + 0.9), 16 + 2.0 * b, 16 + 2.0 * b, 1.0 + 1.2 * b))

## Смешать позу b поверх a с весом w (углы и смещение таза).
static func _mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var r := a.duplicate()
	for k in b:
		var v = b[k]
		if v is bool:
			r[k] = v
		elif v is float or v is int:
			r[k] = lerpf(float(a.get(k, 0.0 if not k in ["_lx", "_rx"] else 0.1)), float(v), w)
		else:
			var base: Vector3 = a.get(k, base_pose().get(k, Vector3.ZERO))
			r[k] = base.lerp(v, w)
	return r

func build_library() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	# дыхание + перенос веса с ноги на ногу, голова чуть покачивается
	lib.add_animation("idle", _build("idle", 6.0, 36, true, func(ph): return _idle_pose(ph * TAU)))
	_add_idle_variations(lib)
	# Ходьба, бег, прыжки, танец — ручные ключевые позы (как у аниматора), между ними — кубическая
	# интерполяция. Вторая половина цикла — зеркало первой.
	lib.add_animation("walk_slow", _build_keys("walk_slow", gait_params(WALK_SLOW).length, true, _gait(WALK_SLOW), 18.0))
	lib.add_animation("walk", _build_keys("walk", gait_params(WALK).length, true, _gait(WALK), 32.0))
	lib.add_animation("jog", _build_keys("jog", gait_params(JOG).length, true, _gait(JOG), 55.0))
	lib.add_animation("run", _build_keys("run", gait_params(RUN).length, true, _gait(RUN), 75.0))
	lib.add_animation("jump", _build_keys("jump", 0.35, false, _jump_keys(), 40.0))
	lib.add_animation("fall", _build_keys("fall", 0.9, true, _fall_keys(), 35.0))
	lib.add_animation("land", _build_keys("land", 0.26, false, _land_keys(), 40.0))
	lib.add_animation("land_hard", _build_keys("land_hard", 0.62, false, _land_hard_keys(), 60.0))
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
			"_lr": -24.0, "_rr": -24.0,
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
			"_rr": -16.0, "_rz": 0.02,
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
	# зевает: голова назад, рот открыт, плечи вверх, руки чуть в стороны со сжатыми кулаками
	lib.add_animation("idle_yawn", _build("idle_yawn", 4.2, 34, false, func(ph):
		var w := _env(ph, 0.25)
		var open := smoothstep(0.18, 0.4, ph) * (1.0 - smoothstep(0.62, 0.82, ph))
		var pose := _idle_pose(ph * TAU)
		var q := _mix(pose, {
			"_hip": Vector3(0, 0.012, 0),
			"spine1": Vector3(-4, 0, 0), "spine2": Vector3(-7, 0, 0), "neck": Vector3(-6, 0, 0),
			"head": Vector3(-22, 4, 5),
			"l_clav": Vector3(0, 0, 9), "r_clav": Vector3(0, 0, -9),
			"l_arm": Vector3(-28, -12, -ARM_DOWN + 12), "r_arm": Vector3(-28, 12, ARM_DOWN - 12),
			"l_fore": elbow_l(105), "r_fore": elbow_r(105),
			"_curl": 80.0,
		}, w)
		q["jaw"] = Vector3(JAW_OPEN * 26.0 * open, 0, 0)
		return q, 15.0))
	# ждёт: постукивает носком правой ноги, кивает в такт
	lib.add_animation("idle_tap", _build("idle_tap", 3.6, 44, false, func(ph):
		var w := _env(ph, 0.15)
		var tap := maxf(0.0, sin(ph * TAU * 7.0)) * smoothstep(0.12, 0.2, ph) * (1.0 - smoothstep(0.82, 0.9, ph))
		var pose := _idle_pose(ph * TAU * 0.6)
		return _mix(pose, {
			"_hip": Vector3(0.035, -0.012, 0), "hip": Vector3(0, 2, 4),
			"_rr": 22.0 * tap, "_rz": 0.06, "_rx": 0.14,
			"head": Vector3(3.0 * tap, 6, -3), "spine2": Vector3(1, 3, 0),
			"l_arm": Vector3(8, 0, -ARM_DOWN + 4), "r_arm": Vector3(8, 0, ARM_DOWN - 4),
		}, w), 20.0))
	# пожимает плечами: плечи вверх, руки разведены, голова набок
	lib.add_animation("idle_shrug", _build("idle_shrug", 2.4, 26, false, func(ph):
		var w := _env(ph, 0.3)
		var pose := _idle_pose(ph * TAU * 0.4)
		return _mix(pose, {
			"l_clav": Vector3(0, 0, 13), "r_clav": Vector3(0, 0, -13),
			"l_arm": Vector3(-6, 0, -ARM_DOWN + 9), "r_arm": Vector3(-6, 0, ARM_DOWN - 9),
			"l_fore": elbow_l(55), "r_fore": elbow_r(55),
			"head": Vector3(-4, 0, 12), "neck": Vector3(0, 0, 4), "spine2": Vector3(-2, 0, 0),
			"_curl": 8.0,
		}, w), 20.0))


# ------------------------------------------------------------------ ключевые позы
# Соглашения: бедро pitch < 0 — нога вперёд; голень > 0 — сгиб колена; стопа < 0 — носок вверх,
# > 0 — носок вниз (толчок). Корпус pitch > 0 — наклон вперёд; голова > 0 — взгляд вниз.
# yaw > 0 — поворот влево (правое плечо вперёд); roll > 0 — левый бок вверх.

## Анимация из ключевых поз: keys = [[доля 0..1, поза], ...]; в цикле первая поза повторяется в конце.
func _build_keys(name: String, length: float, loop: bool, keys: Array, finger_curl := 35.0) -> Animation:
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
		var pose: Dictionary = _finalize(kp[1])
		for k in B:
			anim.rotation_track_insert_key(tracks[k], time, _local_q(bone_idx[k], pose.get(k, Vector3.ZERO)))
		anim.position_track_insert_key(hip_pos, time, _local_hip_pos(pose.get("_hip", Vector3.ZERO)))
	for fb in finger_bones:
		var t := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t, skel_path + ":" + skel.get_bone_name(fb.idx))
		var animated := false
		for kp in all:
			var kd: Dictionary = kp[1]
			if kd.has("_curl") or kd.has("_curl_l") or kd.has("_curl_r"):
				animated = true
		if not animated:
			anim.rotation_track_insert_key(t, 0.0, _finger_q(fb, finger_curl))
			continue
		anim.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
		anim.track_set_interpolation_loop_wrap(t, loop)
		for kp in all:
			var kd: Dictionary = kp[1]
			var c: float = kd.get("_curl_" + fb.side.to_lower(), kd.get("_curl", finger_curl))
			anim.rotation_track_insert_key(t, kp[0] * length, _finger_q(fb, c))
	return anim

## Полцикла → полный цикл: вторая половина — зеркало первой (другая нога).
static func _cycle(half: Array) -> Array:
	var out := half.duplicate()
	for kp in half:
		out.append([kp[0] + 0.5, mirror(kp[1])])
	return out

## Присед на d градусов в коленях (бедро, голень, стопа согласованы — стопы остаются на земле).
static func _knees(d: float) -> Dictionary:
	# стопы стоят (ИК), таз опускается — колени сгибаются сами
	return {"_plant": true, "_lx": 0.12, "_rx": 0.12, "_hip": Vector3(0, -d * 0.0022, 0)}

## Кисть на поясе (руки в боки) — подобрано по снимкам.
static func _hand_on_hip_l() -> Dictionary:
	return {"l_arm": Vector3(15, 0, -10), "l_fore": Vector3(0, -115, 0)}

func _jump_keys() -> Array:
	# толчок: тело вытянуто, носки оттянуты, руки махом вперёд-вверх → в воздухе колени подтянуты,
	# руки чуть разведены для равновесия
	var push := _merge({
		"_hip": Vector3(0, 0.02, 0), "hip": Vector3(-3, 0, 0),
		"waist": Vector3(2, 0, 0), "spine1": Vector3(-3, 0, 0), "spine2": Vector3(-5, 0, 0), "head": Vector3(-8, 0, 0),
		"l_thigh": Vector3(-4, 0, 3), "r_thigh": Vector3(8, 0, -3),
		"l_calf": Vector3(6, 0, 0), "r_calf": Vector3(18, 0, 0),
		"l_foot": Vector3(34, 0, 0), "r_foot": Vector3(40, 0, 0),
		"_curl": 30.0,
	}, _arms(-75, -70, 30, 34, 22))
	var tuck := _merge({
		"_hip": Vector3(0, -0.02, 0), "hip": Vector3(4, 0, 0),
		"waist": Vector3(6, 0, 0), "spine1": Vector3(4, 0, 0), "spine2": Vector3(0, 0, 0), "head": Vector3(-6, 0, 0),
		"l_thigh": Vector3(-62, 0, 7), "r_thigh": Vector3(-30, 0, -7),
		"l_calf": Vector3(92, 0, 0), "r_calf": Vector3(78, 0, 0),
		"l_foot": Vector3(8, 0, 0), "r_foot": Vector3(18, 0, 0),
		"_curl": 35.0,
	}, _arms(-40, -34, 45, 50, 24))
	return [[0.0, push], [1.0, tuck]]

func _fall_keys() -> Array:
	# падение: руки в стороны, кисти раскрыты и балансируют, ноги тянутся вниз к земле, чуть «семенят»
	var a := _merge({
		"spine1": Vector3(-3, 2, 2), "spine2": Vector3(-3, 3, 0), "head": Vector3(10, -3, 2),
		"l_thigh": Vector3(-30, 0, 8), "l_calf": Vector3(55, 0, 0), "l_foot": Vector3(-6, 0, 0),
		"r_thigh": Vector3(-6, 0, -8), "r_calf": Vector3(28, 0, 0), "r_foot": Vector3(10, 0, 0),
		"_curl": 8.0,
	}, _arms(-20, -8, 30, 24, 40))
	var b := _merge({
		"spine1": Vector3(-3, 0, -1), "spine2": Vector3(-3, 0, 0), "head": Vector3(12, 0, 0),
		"l_thigh": Vector3(-16, 0, 8), "l_calf": Vector3(40, 0, 0), "l_foot": Vector3(2, 0, 0),
		"r_thigh": Vector3(-18, 0, -8), "r_calf": Vector3(42, 0, 0), "r_foot": Vector3(2, 0, 0),
		"_curl": 12.0,
	}, _arms(-12, -14, 26, 28, 50))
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

func _land_hard_keys() -> Array:
	# с большой высоты: глубокий присед, руки вперёд для равновесия, потом выпрямляется
	var squash := _merge(_knees(150), _merge({
		"_hip": Vector3(0, -0.34, 0.0), "hip": Vector3(8, 0, 0),
		"waist": Vector3(16, 0, 0), "spine1": Vector3(14, 0, 0), "spine2": Vector3(6, 0, 0), "head": Vector3(-24, 0, 0),
	}, _arms(-50, -45, 40, 45, 30)))
	var hold := squash.duplicate()
	hold["_hip"] = Vector3(0, -0.3, 0)
	hold["head"] = Vector3(-14, 0, 0)
	var rise := _merge(_knees(50), _merge({
		"_hip": Vector3(0, -0.07, 0),
		"waist": Vector3(5, 0, 0), "spine1": Vector3(3, 0, 0), "head": Vector3(-3, 0, 0),
	}, _arms(-8, -6, 20, 22, 6)))
	return [[0.0, squash], [0.35, hold], [1.0, rise]]

func _wave_keys() -> Array:
	var keys := []
	for i in 4:
		var sw: float = [0.0, 1.0, 0.0, -1.0][i]
		keys.append([i * 0.25, {
			"_plant": true, "_lz": 0.03, "_rz": -0.04, "_curl": 10.0,
			"_hip": Vector3(-0.025, -0.015 + 0.012 * absf(sw), 0),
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


# ------------------------------------------------------------------ походка на ИК
# Стопы привязаны к земле: пока нога опорная, её лодыжка в пространстве модели едет назад ровно
# со скоростью движения (stride за цикл), поэтому при speed_scale = скорость / natural_speed стопа
# стоит на месте без проскальзывания. Перекат пятка → вся стопа → носок, таз опускается так, чтобы
# опорная нога не перерастягивалась, корпус и руки работают в противофазе ногам.
# Фаза 0 — левая пятка касается земли (у всех циклов одинаково: переходы ходьба↔бег по фазе).

## Естественная скорость цикла (м/с) — для speed_scale в игре.
static func natural_speed(g: Dictionary) -> float:
	return g.speed

## Производные параметры: где стопа касается (front) и отрывается (back) → шаг, длина цикла, сдвиг.
static func gait_params(base: Dictionary) -> Dictionary:
	var g := base.duplicate()
	var contact: float = g.front - g.back
	g["stride"] = contact / g.duty
	g["z_off"] = (g.front + g.back) * 0.5
	g["length"] = g.stride / g.speed
	return g

static func _min_jerk(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * u * (10.0 - 15.0 * u + 6.0 * u * u)

## Положение/направление стопы ноги на локальной фазе t (0 — касание пяткой).
func _foot_path(g: Dictionary, t: float, side: String) -> Array:
	var duty: float = g.duty
	var stride: float = g.stride
	var x: float = g.width * (1.0 if side == "l" else -1.0)
	var heel_t: float = g.heel_t * duty       # до этой фазы стопа перекатывается с пятки
	var rise_t: float = g.rise_t * duty       # с этой фазы пятка отрывается
	if t < duty:
		var a := 0.0
		if t < heel_t:
			a = g.a0 * (1.0 - smoothstep(0.0, heel_t, t))
		elif t > rise_t:
			a = g.a1 * pow((t - rise_t) / (duty - rise_t), 1.4)
		var ref := Vector3(x, 0, stride * (duty * 0.5 - t) + g.z_off)
		return _ik.foot_roll(ref, a, side)
	# перенос: от отрыва носка до следующего касания пяткой
	var u: float = (t - duty) / (1.0 - duty)
	var p0: Array = _ik.foot_roll(Vector3(x, 0, stride * (-duty * 0.5) + g.z_off), g.a1, side)
	var p1: Array = _ik.foot_roll(Vector3(x, 0, stride * (duty * 0.5) + g.z_off), g.a0, side)
	var s0: Vector3 = p0[0]
	var s1: Vector3 = p1[0]
	# Эрмит: на концах стопа движется вместе с землёй (назад со скоростью шага) — касание без проскальзывания
	var m := -stride * (1.0 - duty)
	var u2 := u * u
	var u3 := u2 * u
	var zz: float = (2.0 * u3 - 3.0 * u2 + 1.0) * s0.z + (u3 - 2.0 * u2 + u) * m * g.swing_v0 + (-2.0 * u3 + 3.0 * u2) * s1.z + (u3 - u2) * m
	var pk: float = g.lift_peak
	var bump: float = sin(PI * pow(u, log(0.5) / log(pk)))
	var pos := Vector3(x + g.swing_in * bump * (-1.0 if side == "l" else 1.0),
		lerpf(s0.y, s1.y, u) + g.lift * bump,
		zz)
	# носок: после отрыва тянется вниз, к середине переноса поднимается (чтобы не цеплять), к касанию — пятка вперёд
	var a: float
	if u < 0.5:
		a = lerpf(g.a1, g.a_mid, smoothstep(0.0, 0.5, u))
	else:
		a = lerpf(g.a_mid, g.a0, smoothstep(0.5, 1.0, u))
	var dir := Basis(Vector3.RIGHT, -deg_to_rad(a)) * _ik.rest_toe_dir(side)
	return [pos, dir]

## Цикл походки: N ключей с позой всего тела.
func _gait(base: Dictionary) -> Array:
	var g := gait_params(base)
	var N: int = g.n
	var duty: float = g.duty
	var keys := []
	var poses := []
	var allowed := []
	var wanted := []
	for i in N:
		var t := float(i) / N
		var c := cos(TAU * t)                 # +1: левая нога впереди (t=0)
		var s := sin(TAU * t)
		var ms: float = cos(2.0 * TAU * (t - duty * 0.5))  # +1 в середине опоры каждой ноги
		var lag: float = cos(TAU * (t - g.arm_lag))
		# --- таз: поворот (левое бедро вперёд при левом шаге), крен (свободная сторона опускается), сдвиг на опорную
		var p_yaw: float = -g.pel_yaw * c
		var p_roll: float = g.pel_roll * cos(TAU * (t - duty * 0.5))
		var sway: float = g.sway * cos(TAU * (t - duty * 0.5))
		var pose := {}
		pose["hip"] = Vector3(g.pel_tilt, p_yaw, p_roll)
		# --- корпус: плечи против таза, наклон вперёд, лёгкий «кивок» корпусом на каждом шаге
		var shoulder: float = g.shoulder * c        # плечи: правое вперёд, когда левая нога впереди
		var tot_yaw: float = shoulder - p_yaw
		var flex: float = g.flex * maxf(0.0, cos(2.0 * TAU * (t - g.flex_t)))
		pose["waist"] = Vector3(g.lean * 0.45 + flex * 0.5, tot_yaw * 0.4, -p_roll * 0.6)
		pose["spine1"] = Vector3(g.lean * 0.3 + flex * 0.3, tot_yaw * 0.3, -p_roll * 0.25)
		pose["spine2"] = Vector3(g.lean * 0.25 + flex * 0.2, tot_yaw * 0.3, -p_roll * 0.1)
		# --- голова держит взгляд: гасит поворот плеч и наклон, чуть кивает в такт
		var nod: float = g.nod * ms
		pose["neck"] = Vector3(-g.lean * 0.3, -shoulder * 0.5, -p_roll * 0.1)
		pose["head"] = Vector3(-g.lean * 0.45 + nod, -shoulder * 0.45, 0.0)
		# --- руки: левая вперёд, когда вперёд правая нога (с запаздыванием), локоть сгибается на махе вперёд
		var la: float = g.arm_amp * lag + g.arm_bias
		var ra: float = -g.arm_amp * lag + g.arm_bias
		var le: float = g.elbow + g.elbow_amp * maxf(0.0, -lag)
		var re: float = g.elbow + g.elbow_amp * maxf(0.0, lag)
		pose = _merge(pose, _arms(la, ra, le, re, g.arm_out))
		pose["l_clav"] = Vector3(0, -g.clav * lag, 0)
		pose["r_clav"] = Vector3(0, g.clav * lag, 0)
		# бёдра вперёд-наружу на старте ИК: колени смотрят по ходу
		pose["l_thigh"] = Vector3(0, -p_yaw, 2)
		pose["r_thigh"] = Vector3(0, -p_yaw, -2)
		pose["l_calf"] = Vector3(10, 0, 0)
		pose["r_calf"] = Vector3(10, 0, 0)
		pose["_hip"] = Vector3(sway, 0, 0)
		# стопы
		var tl: float = fposmod(t, 1.0)
		var tr: float = fposmod(t - 0.5, 1.0)
		var fl: Array = _foot_path(g, tl, "l")
		var fr: Array = _foot_path(g, tr, "r")
		pose["_lf"] = fl
		pose["_rf"] = fr
		# высота таза: желаемая (пружинка) и максимальная, при которой опорные ноги не перерастянуты
		var want: float = g.hip_y + (g.bob * ms if not g.run else -g.bob * ms)
		var lim := 1.0
		for side: String in ["l", "r"]:
			var tt: float = tl if side == "l" else tr
			if tt >= duty and tt < 0.97:
				continue      # в переносе нога согнётся сама
			var th: Vector3 = _ik.thigh_at(pose, side)
			var ft: Vector3 = (fl if side == "l" else fr)[0]
			var L: float = _ik.leg_length() * g.reach
			var dxz: float = Vector2(th.x - ft.x, th.z - ft.z).length()
			if dxz < L:
				lim = minf(lim, sqrt(L * L - dxz * dxz) - (th.y - ft.y))
		poses.append(pose)
		wanted.append(want)
		allowed.append(lim)
	# сгладить высоту таза по кругу, не нарушая предел
	var hy := []
	for i in N:
		hy.append(minf(wanted[i], allowed[i]))
	for it in 3:
		var nh := []
		for i in N:
			var v: float = (hy[(i - 1 + N) % N] + 2.0 * hy[i] + hy[(i + 1) % N]) * 0.25
			nh.append(minf(v, allowed[i]))
		hy = nh
	for i in N:
		var pose: Dictionary = poses[i]
		var hp: Vector3 = pose["_hip"]
		pose["_hip"] = Vector3(hp.x, hy[i], hp.z)
		for side: String in ["l", "r"]:
			var f: Array = pose["_" + side + "f"]
			_ik.solve_leg(pose, side, f[0], f[1])
		pose.erase("_lf")
		pose.erase("_rf")
		keys.append([float(i) / N, pose])
	return keys

const WALK := {
	"n": 32, "speed": 1.65, "duty": 0.6, "front": 0.30, "back": -0.56, "width": 0.085,
	"heel_t": 0.22, "rise_t": 0.5, "a0": 20.0, "a1": -38.0, "a_mid": 8.0,
	"lift": 0.10, "lift_peak": 0.32, "swing_v0": 1.0, "swing_in": 0.012,
	"hip_y": -0.012, "bob": 0.016, "reach": 0.995, "run": false,
	"pel_yaw": 7.0, "pel_roll": 4.0, "pel_tilt": 1.5, "sway": 0.022,
	"shoulder": 6.0, "lean": 3.0, "flex": 2.0, "flex_t": 0.06, "nod": 1.5,
	"arm_amp": 26.0, "arm_bias": 1.0, "arm_lag": 0.04, "elbow": 14.0, "elbow_amp": 22.0, "arm_out": 3.5, "clav": 3.5,
}
const WALK_SLOW := {
	"n": 32, "speed": 0.95, "duty": 0.64, "front": 0.24, "back": -0.42, "width": 0.085,
	"heel_t": 0.2, "rise_t": 0.55, "a0": 14.0, "a1": -28.0, "a_mid": 6.0,
	"lift": 0.075, "lift_peak": 0.35, "swing_v0": 1.0, "swing_in": 0.01,
	"hip_y": -0.006, "bob": 0.01, "reach": 0.995, "run": false,
	"pel_yaw": 5.0, "pel_roll": 3.0, "pel_tilt": 0.5, "sway": 0.02,
	"shoulder": 4.0, "lean": 1.5, "flex": 1.2, "flex_t": 0.06, "nod": 1.0,
	"arm_amp": 12.0, "arm_bias": 3.0, "arm_lag": 0.05, "elbow": 13.0, "elbow_amp": 10.0, "arm_out": 3.0, "clav": 2.0,
}
const JOG := {
	"n": 28, "speed": 3.6, "duty": 0.3, "front": 0.28, "back": -0.52, "width": 0.07,
	"heel_t": 0.18, "rise_t": 0.35, "a0": 8.0, "a1": -42.0, "a_mid": 10.0,
	"lift": 0.24, "lift_peak": 0.36, "swing_v0": 1.0, "swing_in": 0.015,
	"hip_y": -0.035, "bob": 0.035, "reach": 0.99, "run": true,
	"pel_yaw": 9.0, "pel_roll": 3.5, "pel_tilt": 4.0, "sway": 0.015,
	"shoulder": 9.0, "lean": 10.0, "flex": 3.0, "flex_t": 0.1, "nod": 2.5,
	"arm_amp": 32.0, "arm_bias": -4.0, "arm_lag": 0.03, "elbow": 72.0, "elbow_amp": 18.0, "arm_out": 8.0, "clav": 5.0,
}
const RUN := {
	"n": 28, "speed": 6.2, "duty": 0.24, "front": 0.30, "back": -0.56, "width": 0.055,
	"heel_t": 0.12, "rise_t": 0.25, "a0": 4.0, "a1": -48.0, "a_mid": 14.0,
	"lift": 0.40, "lift_peak": 0.34, "swing_v0": 1.0, "swing_in": 0.02,
	"hip_y": -0.05, "bob": 0.05, "reach": 0.99, "run": true,
	"pel_yaw": 11.0, "pel_roll": 3.0, "pel_tilt": 7.0, "sway": 0.01,
	"shoulder": 12.0, "lean": 16.0, "flex": 4.0, "flex_t": 0.1, "nod": 3.0,
	"arm_amp": 42.0, "arm_bias": -2.0, "arm_lag": 0.02, "elbow": 82.0, "elbow_amp": 16.0, "arm_out": 10.0, "clav": 7.0,
}
