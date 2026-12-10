class_name SecondaryMotion
extends SkeletonModifier3D
## «Живая» вторичная динамика поверх анимации (как у аниматора — overlap и follow-through):
## - корпус и голова по инерции отстают при разгоне, клюют вперёд при торможении, кренятся в повороте;
## - руки по инерции махнут вперёд, если резко остановиться;
## - после приземления позвоночник пружинит;
## - после бега персонаж тяжело дышит: грудь и плечи ходят чаще и сильнее, потом успокаивается.
## Всё — пружины (масса-демпфер), входы задаёт CharacterModel.set_motion().

const SPINE := ["CC_Base_Waist_033", "CC_Base_Spine01_034", "CC_Base_Spine02_035"]
const NECK := "CC_Base_NeckTwist01_036"
const HEAD := "CC_Base_Head_038"
const CLAV := ["CC_Base_L_Clavicle_049", "CC_Base_R_Clavicle_077"]
const ARMS := ["CC_Base_L_Upperarm_050", "CC_Base_R_Upperarm_078"]

var model_root: Node3D
var accel := Vector3.ZERO      # ускорение в пространстве модели (+Z — вперёд), м/с²
var exertion := 0.0            # 0..1 — насколько запыхался
var weight := 1.0              # 0 — не вмешиваться (машина, танец)

var _lean := Vector2.ZERO       # x — вперёд, y — вбок (градусы)
var _lean_v := Vector2.ZERO
var _arm := 0.0
var _arm_v := 0.0
var _bounce := 0.0
var _bounce_v := 0.0
var _breath := 0.0
var _model_basis := Basis.IDENTITY
var _spine: Array[int] = []
var _neck := -1
var _head := -1
var _clav: Array[int] = []
var _arms: Array[int] = []

func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for n in SPINE: _spine.append(sk.find_bone(n))
	for n in CLAV: _clav.append(sk.find_bone(n))
	for n in ARMS: _arms.append(sk.find_bone(n))
	_neck = sk.find_bone(NECK)
	_head = sk.find_bone(HEAD)
	var b := Basis.IDENTITY
	var n: Node = sk
	while n and n != model_root:
		if n is Node3D:
			b = (n as Node3D).transform.basis * b
		n = n.get_parent()
	_model_basis = b.orthonormalized()

## Толчок при приземлении (скорость падения, м/с).
func land(speed: float) -> void:
	_bounce_v += clampf(speed, 0.0, 16.0) * 9.0

static func _spring(x: float, v: float, target: float, k: float, d: float, dt: float) -> Vector2:
	var a := (target - x) * k - v * d
	v += a * dt
	x += v * dt
	return Vector2(x, v)

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _spine.size() < 3 or _spine[0] < 0:
		return
	var dt := clampf(get_process_delta_time() if is_inside_tree() else 0.016, 0.0, 0.05)
	# цели: при ускорении вперёд корпус отстаёт назад (отрицательный наклон), при торможении — вперёд
	var tgt := Vector2(clampf(-accel.z * 0.9, -9.0, 9.0), clampf(accel.x * 0.9, -8.0, 8.0))
	for c in 2:
		var r := _spring(_lean[c], _lean_v[c], tgt[c], 60.0, 9.0, dt)
		_lean[c] = r.x
		_lean_v[c] = r.y
	var ra := _spring(_arm, _arm_v, clampf(-accel.z * 2.2, -22.0, 22.0), 45.0, 6.0, dt)
	_arm = ra.x
	_arm_v = ra.y
	var rb := _spring(_bounce, _bounce_v, 0.0, 120.0, 11.0, dt)
	_bounce = rb.x
	_bounce_v = rb.y
	# дыхание: чаще и глубже, когда запыхался
	_breath += dt * TAU * lerpf(0.25, 0.95, exertion)
	var br := sin(_breath) * exertion * 4.0
	var w := weight
	if w < 0.01:
		return
	var X := Vector3.RIGHT
	var Z := Vector3.BACK
	# корпус: наклон по инерции + пружинка приземления + вдох (грудь назад-вверх)
	var share: Array[float] = [0.3, 0.35, 0.35]
	for i in 3:
		var pitch := (_lean.x + _bounce) * share[i] - br * (0.5 if i == 2 else 0.2)
		var roll := -_lean.y * share[i]
		_rot(sk, _spine[i], X, deg_to_rad(pitch * w))
		_rot(sk, _spine[i], Z, deg_to_rad(roll * w))
	# голова частично гасит наклон корпуса (взгляд держится)
	_rot(sk, _head, X, deg_to_rad(-(_lean.x + _bounce) * 0.55 * w + br * 0.4 * w))
	# плечи поднимаются на вдохе
	if _clav[0] >= 0:
		_rot(sk, _clav[0], Z, deg_to_rad(br * 0.9 * w))
		_rot(sk, _clav[1], Z, deg_to_rad(-br * 0.9 * w))
	# руки по инерции (pitch < 0 — вперёд)
	if _arms[0] >= 0 and absf(_arm) > 0.05:
		_rot(sk, _arms[0], X, deg_to_rad(-_arm * w))
		_rot(sk, _arms[1], X, deg_to_rad(-_arm * w))

## Повернуть кость вокруг оси модели (в мировой ориентации кости), сохраняя детей.
func _rot(sk: Skeleton3D, i: int, axis_model: Vector3, angle: float) -> void:
	if i < 0 or absf(angle) < 1e-5:
		return
	var axis := (_model_basis.inverse() * axis_model).normalized()
	var g := sk.get_bone_global_pose(i)
	var parent := sk.get_bone_parent(i)
	var pg := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var local := pg.inverse() * (Basis(axis, angle) * g.basis)
	sk.set_bone_pose_rotation(i, local.get_rotation_quaternion())
