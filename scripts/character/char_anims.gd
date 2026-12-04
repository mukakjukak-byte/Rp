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

## Базовая поза: руки опущены из A-позы, пальцы слегка согнуты.
static func base_pose() -> Dictionary:
	return {
		"l_arm": Vector3(0, 0, -62), "r_arm": Vector3(0, 0, 62),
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
		anim.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC if loop else Animation.INTERPOLATION_LINEAR)
		tracks[k] = t
	var hip_pos := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(hip_pos, skel_path + ":" + B["hip"])
	anim.track_set_interpolation_type(hip_pos, Animation.INTERPOLATION_CUBIC if loop else Animation.INTERPOLATION_LINEAR)
	var n := keys if not loop else keys + 1
	for s in n:
		var ph := float(s) / float(keys) if keys > 0 else 0.0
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

static func _walk_pose(ph: float, thigh: float, knee: float, knee_base: float, arm: float, elbow: float, lean: float, bob: float, twist: float) -> Dictionary:
	var p := ph * TAU
	var s := sin(p)
	var l_knee := knee_base + knee * maxf(0.0, cos(p))
	var r_knee := knee_base + knee * maxf(0.0, -cos(p))
	return {
		"_hip": Vector3(0, bob * cos(2.0 * p) - bob, 0),
		"hip": Vector3(0, twist * s, 0),
		"waist": Vector3(lean * 0.4, -twist * 0.5 * s, 0),
		"spine1": Vector3(lean * 0.3, -twist * 0.4 * s, 0),
		"spine2": Vector3(lean * 0.3, -twist * 0.3 * s, 0),
		"head": Vector3(-lean * 0.6, 0, 0),
		"l_thigh": Vector3(-thigh * s - knee_base * 0.5, 0, 0),
		"r_thigh": Vector3(thigh * s - knee_base * 0.5, 0, 0),
		"l_calf": Vector3(l_knee, 0, 0),
		"r_calf": Vector3(r_knee, 0, 0),
		"l_foot": Vector3(-l_knee * 0.25 + thigh * 0.3 * s, 0, 0),
		"r_foot": Vector3(-r_knee * 0.25 - thigh * 0.3 * s, 0, 0),
		"l_arm": Vector3(arm * s, 0, -64),
		"r_arm": Vector3(-arm * s, 0, 64),
		"l_fore": Vector3(0, -elbow - arm * 0.3 * maxf(0.0, -s), 0),
		"r_fore": Vector3(0, elbow + arm * 0.3 * maxf(0.0, s), 0),
	}

func build_library() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	lib.add_animation("idle", _build("idle", 3.2, 8, true, func(ph):
		var p: float = ph * TAU
		return {
			"_hip": Vector3(0, -0.004 + 0.004 * cos(p), 0),
			"spine1": Vector3(1.2 * sin(p), 0, 0),
			"spine2": Vector3(1.0 * sin(p), 0, 0),
			"head": Vector3(-1.0 * sin(p), 4.0 * sin(p * 0.5), 0),
			"l_arm": Vector3(2.0 * sin(p), 0, -63 + 1.5 * sin(p)),
			"r_arm": Vector3(2.0 * sin(p), 0, 63 - 1.5 * sin(p)),
			"l_fore": Vector3(0, -14, 0), "r_fore": Vector3(0, 14, 0),
			"l_thigh": Vector3(0, 0, 3), "r_thigh": Vector3(0, 0, -3),
		}))
	lib.add_animation("walk", _build("walk", 1.05, 12, true, func(ph):
		return _walk_pose(ph, 24.0, 38.0, 4.0, 22.0, 14.0, 3.0, 0.025, 5.0)))
	lib.add_animation("run", _build("run", 0.68, 12, true, func(ph):
		return _walk_pose(ph, 40.0, 85.0, 14.0, 42.0, 75.0, 12.0, 0.06, 9.0)))
	lib.add_animation("jump", _build("jump", 0.25, 1, false, func(ph):
		return {
			"_hip": Vector3(0, -0.02, 0),
			"spine1": Vector3(6, 0, 0),
			"l_thigh": Vector3(-45, 0, 4), "r_thigh": Vector3(-10, 0, -4),
			"l_calf": Vector3(80, 0, 0), "r_calf": Vector3(40, 0, 0),
			"l_foot": Vector3(-10, 0, 0), "r_foot": Vector3(10, 0, 0),
			"l_arm": Vector3(-30, 0, -40), "r_arm": Vector3(20, 0, 40),
			"l_fore": Vector3(0, -50, 0), "r_fore": Vector3(0, 40, 0),
		}))
	lib.add_animation("fall", _build("fall", 0.9, 4, true, func(ph):
		var p: float = ph * TAU
		return {
			"spine1": Vector3(-4, 0, 0),
			"l_thigh": Vector3(-25 + 6 * sin(p), 0, 6), "r_thigh": Vector3(8 - 6 * sin(p), 0, -6),
			"l_calf": Vector3(35, 0, 0), "r_calf": Vector3(45, 0, 0),
			"l_arm": Vector3(-10 + 8 * sin(p), 0, -28), "r_arm": Vector3(-10 - 8 * sin(p), 0, 28),
			"l_fore": Vector3(0, -25, 0), "r_fore": Vector3(0, 25, 0),
		}))
	lib.add_animation("land", _build("land", 0.2, 1, false, func(ph):
		return {
			"_hip": Vector3(0, -0.12, 0),
			"spine1": Vector3(14, 0, 0),
			"l_thigh": Vector3(-40, 0, 3), "r_thigh": Vector3(-40, 0, -3),
			"l_calf": Vector3(70, 0, 0), "r_calf": Vector3(70, 0, 0),
			"l_foot": Vector3(-30, 0, 0), "r_foot": Vector3(-30, 0, 0),
			"l_arm": Vector3(-20, 0, -45), "r_arm": Vector3(-20, 0, 45),
			"l_fore": Vector3(0, -30, 0), "r_fore": Vector3(0, 30, 0),
		}))
	lib.add_animation("drive", _build("drive", 2.0, 4, true, func(ph):
		var p: float = ph * TAU
		return {
			"waist": Vector3(-6, 0, 0),
			"head": Vector3(4, 3 * sin(p), 0),
			"l_thigh": Vector3(-82, 0, 6), "r_thigh": Vector3(-82, 0, -6),
			"l_calf": Vector3(78, 0, 0), "r_calf": Vector3(78, 0, 0),
			"l_foot": Vector3(-10, 0, 0), "r_foot": Vector3(-10, 0, 0),
			"l_arm": Vector3(-48, 0, -58), "r_arm": Vector3(-48, 0, 58),
			"l_fore": Vector3(0, -38 + 2 * sin(p), 0), "r_fore": Vector3(0, 38 - 2 * sin(p), 0),
		}))
	lib.add_animation("wave", _build("wave", 1.2, 8, true, func(ph):
		var p: float = ph * TAU
		return {
			"spine1": Vector3(0, 0, -3),
			"l_arm": Vector3(-10, 0, 75), # рука поднята вверх-вбок
			"l_fore": Vector3(0, -15, 25 * sin(p)),
			"l_fore_": 0,
			"r_arm": Vector3(2, 0, 62), "r_fore": Vector3(0, 14, 0),
			"head": Vector3(0, 8, 0),
		}))
	return lib
