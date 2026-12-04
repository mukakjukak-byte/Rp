class_name LookModifier
extends SkeletonModifier3D
## «Живой» взгляд поверх анимации: шея и голова поворачиваются к цели, глаза бегают (саккады).
## Цель задаётся углами в пространстве модели: target_yaw > 0 — влево, target_pitch > 0 — вниз.

const NECK := "CC_Base_NeckTwist01_036"
const HEAD := "CC_Base_Head_038"
const EYES := ["CC_Base_R_Eye_045", "CC_Base_L_Eye_046"]
const MAX_YAW := 1.15     # ~66°
const MAX_PITCH := 0.45

var target_yaw := 0.0
var target_pitch := 0.0
var weight := 1.0          # 0 — анимация как есть (танец, осматривается сама)

var _yaw := 0.0
var _pitch := 0.0
var _w := 0.0
var _eye := Vector2.ZERO
var _eye_goal := Vector2.ZERO
var _saccade_t := 0.0
var _model_basis := Basis.IDENTITY   # из пространства скелета в пространство модели
var _neck := -1
var _head := -1
var _eyes: Array[int] = []
## Корень модели (узел, в пространстве которого модель смотрит в +Z) — задаёт CharacterModel.
var model_root: Node3D

func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_neck = sk.find_bone(NECK)
	_head = sk.find_bone(HEAD)
	for e in EYES:
		var i := sk.find_bone(e)
		if i >= 0:
			_eyes.append(i)
	# модель смотрит в +Z; скелет внутри неё может быть повёрнут (CC: -90° по X)
	var b := Basis.IDENTITY
	var n: Node = sk
	while n and n != model_root:
		if n is Node3D:
			b = (n as Node3D).transform.basis * b
		n = n.get_parent()
	_model_basis = b.orthonormalized()

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _head < 0:
		return
	var dt := get_process_delta_time() if is_inside_tree() else 0.016
	dt = clampf(dt, 0.0, 0.1)
	var ty := clampf(target_yaw, -MAX_YAW, MAX_YAW)
	var tp := clampf(target_pitch, -MAX_PITCH, MAX_PITCH)
	var k := 1.0 - exp(-5.0 * dt)
	_yaw = lerpf(_yaw, ty, k)
	_pitch = lerpf(_pitch, tp, k)
	_w = lerpf(_w, weight, 1.0 - exp(-4.0 * dt))
	# саккады: глаза перескакивают в новую точку раз в 0.6–2.5 с
	_saccade_t -= dt
	if _saccade_t <= 0.0:
		_saccade_t = randf_range(0.6, 2.5)
		_eye_goal = Vector2(randf_range(-0.25, 0.25), randf_range(-0.12, 0.12))
	_eye = _eye.lerp(_eye_goal, 1.0 - exp(-25.0 * dt))
	if _w < 0.01:
		return
	var yaw := _yaw * _w
	var pitch := _pitch * _w
	if _neck >= 0:
		_rotate_bone(sk, _neck, yaw * 0.35, pitch * 0.3)
	_rotate_bone(sk, _head, yaw * 0.55, pitch * 0.6)
	# глаза доворачивают остаток + саккады
	for e in _eyes:
		_rotate_bone(sk, e, yaw * 0.25 + _eye.x, pitch * 0.2 + _eye.y)

## Повернуть кость на yaw (вокруг вертикали модели) и pitch (вокруг поперечной оси модели).
func _rotate_bone(sk: Skeleton3D, i: int, yaw: float, pitch: float) -> void:
	var up := _model_basis.inverse() * Vector3.UP
	var side := _model_basis.inverse() * Vector3.RIGHT
	var r := Basis(up.normalized(), yaw) * Basis(side.normalized(), pitch)
	var g := sk.get_bone_global_pose(i)
	var parent := sk.get_bone_parent(i)
	var pg := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	# новая глобальная ориентация = r * старая; в локальные координаты родителя
	var new_global := r * g.basis
	var local := pg.inverse() * new_global
	sk.set_bone_pose_rotation(i, local.get_rotation_quaternion())
