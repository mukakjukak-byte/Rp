class_name CharIK
extends RefCounted
## Прямая и обратная кинематика ног по настоящему скелету (для генератора анимаций CharAnims).
## Всё в пространстве модели (модель смотрит в +Z, +X — её левая сторона, земля — GROUND).
## Позы — словари углов в градусах (как в CharAnims), ИК подбирает углы бедра/голени/стопы
## численно (метод Гаусса — Ньютона по настоящей FK), поэтому стопы встают точно в цель,
## какой бы ни была поза таза и корпуса.

const GROUND := 0.057          # земля в пространстве модели (модель опущена на 0.057 в CharacterModel)
const ANKLE_H := 0.052         # лодыжка над землёй, когда стопа стоит ровно
const HEEL := Vector2(-0.052, -0.07)   # (dy, dz) пятки от лодыжки при ровной стопе
const BALL := Vector2(-0.052, 0.135)   # (dy, dz) подушечки (место сгиба носка)

var A: CharAnims
var _leg_len := 0.85
var _l1 := 0.43     # бедро
var _l2 := 0.42     # голень
const ROLL_MAX := 16.0   # отвод бедра вбок от исходного, °: без предела решатель находил «колено в сторону»

func _init(anims: CharAnims) -> void:
	A = anims
	var sk := A.skel
	var t := A.model_from_skel
	var th := (t * sk.get_bone_global_rest(A.bone_idx["l_thigh"])).origin
	var ca := (t * sk.get_bone_global_rest(A.bone_idx["l_calf"])).origin
	var fo := (t * sk.get_bone_global_rest(A.bone_idx["l_foot"])).origin
	_l1 = th.distance_to(ca)
	_l2 = ca.distance_to(fo)
	_leg_len = _l1 + _l2

func leg_length() -> float:
	return _leg_len

## Глобальная (в модели) поза кости i при углах pose (словарь bone→Vector3, "_hip" — смещение таза).
func fk(i: int, qs: Dictionary, hip_pos: Vector3) -> Transform3D:
	var chain: Array = A._chains.get(i, [])
	if chain.is_empty():
		var c := []
		var b := i
		while b >= 0:
			c.push_front(b)
			b = A.skel.get_bone_parent(b)
		A._chains[i] = c
		chain = c
	var hip_i: int = A.bone_idx["hip"]
	var g := Transform3D.IDENTITY
	for b: int in chain:
		var r := A.skel.get_bone_rest(b)
		var l := r
		if qs.has(b):
			l = Transform3D(Basis(qs[b] as Quaternion) * Basis.from_scale(r.basis.get_scale()), r.origin)
		if b == hip_i:
			l.origin = hip_pos
		g = g * l
	return A.model_from_skel * g

## Кватернионы контролируемых костей для позы (то же, что запишется в анимацию).
func pose_q(pose: Dictionary) -> Dictionary:
	var qs := {}
	for k in A.B:
		qs[A.bone_idx[k]] = A._local_q(A.bone_idx[k], pose.get(k, Vector3.ZERO))
	return qs

func hip_pos(pose: Dictionary) -> Vector3:
	return A._local_hip_pos(pose.get("_hip", Vector3.ZERO))

## Где окажется лодыжка/носок при позе.
func ankle_at(pose: Dictionary, side: String) -> Vector3:
	return fk(A.bone_idx[side + "_foot"], pose_q(pose), hip_pos(pose)).origin

func thigh_at(pose: Dictionary, side: String) -> Vector3:
	return fk(A.bone_idx[side + "_thigh"], pose_q(pose), hip_pos(pose)).origin

## Подогнать ногу side ("l"/"r"): лодыжка в точку target, носок — в направлении toe_dir.
## Меняет pose[side_thigh] (pitch, roll; yaw оставляет), pose[side_calf].x, pose[side_foot].
func solve_leg(pose: Dictionary, side: String, target: Vector3, toe_dir: Vector3) -> void:
	var kt := side + "_thigh"
	var kc := side + "_calf"
	var kf := side + "_foot"
	var foot_i: int = A.bone_idx[kf]
	var thigh_i: int = A.bone_idx[kt]
	var calf_i: int = A.bone_idx[kc]
	var qs := pose_q(pose)
	var hp := hip_pos(pose)
	var th: Vector3 = pose.get(kt, Vector3.ZERO)
	var cf: Vector3 = pose.get(kc, Vector3.ZERO)
	# недостижимую цель подтягиваем к бедру (нога почти прямая)
	var root := fk(thigh_i, qs, hp).origin
	var d := target - root
	if d.length() > _leg_len * 0.995:
		target = root + d.normalized() * _leg_len * 0.995
	# начальный сгиб колена — из длины ноги до цели (закон косинусов): решатель стартует рядом
	# с правильным решением и не уходит в «колено вбок»
	var dd := clampf(root.distance_to(target), absf(_l1 - _l2) + 0.01, _l1 + _l2)
	var knee0 := 180.0 - rad_to_deg(acos(clampf((_l1 * _l1 + _l2 * _l2 - dd * dd) / (2.0 * _l1 * _l2), -1.0, 1.0)))
	var x := [th.x, th.z, maxf(knee0, 2.0)]
	var roll0: float = th.z
	var eval := func(v: Array) -> Vector3:
		qs[thigh_i] = A._local_q(thigh_i, Vector3(v[0], th.y, v[1]))
		qs[calf_i] = A._local_q(calf_i, Vector3(v[2], cf.y, cf.z))
		return fk(foot_i, qs, hp).origin
	for it in 20:
		var f0: Vector3 = eval.call(x)
		var err := f0 - target
		if err.length() < 0.0005:
			break
		var J := []
		for j in 3:
			var x2 := x.duplicate()
			x2[j] += 0.5
			J.append((eval.call(x2) - f0) / 0.5)
		# (JᵀJ + λI) dx = −Jᵀ err
		var m := []
		var rhs := []
		for a in 3:
			var row := []
			for b in 3:
				row.append((J[a] as Vector3).dot(J[b]) + (2e-7 if a == b else 0.0))
			m.append(row)
			rhs.append(-(J[a] as Vector3).dot(err))
		var dx := _solve3(m, rhs)
		for j in 3:
			x[j] += clampf(dx[j], -25.0, 25.0)
		x[2] = clampf(x[2], 0.5, 150.0)    # колено не гнётся назад
		x[1] = clampf(x[1], roll0 - ROLL_MAX, roll0 + ROLL_MAX)
	pose[kt] = Vector3(x[0], th.y, x[1])
	pose[kc] = Vector3(x[2], cf.y, cf.z)
	qs[thigh_i] = A._local_q(thigh_i, pose[kt])
	qs[calf_i] = A._local_q(calf_i, pose[kc])
	# стопа: pitch/yaw, чтобы носок смотрел в toe_dir
	var toe_i: int = A._toe_idx[side]
	var fo: Vector3 = pose.get(kf, Vector3.ZERO)
	var y := [fo.x, fo.y]
	var want := toe_dir.normalized()
	var feval := func(v: Array) -> Vector3:
		qs[foot_i] = A._local_q(foot_i, Vector3(v[0], v[1], fo.z))
		var fa := fk(foot_i, qs, hp).origin
		return (fk(toe_i, qs, hp).origin - fa).normalized()
	for it in 10:
		var f0: Vector3 = feval.call(y)
		var err := f0 - want
		if err.length() < 0.001:
			break
		var J0: Vector3 = (feval.call([y[0] + 0.5, y[1]]) - f0) / 0.5
		var J1: Vector3 = (feval.call([y[0], y[1] + 0.5]) - f0) / 0.5
		var a00 := J0.dot(J0) + 1e-8; var a01 := J0.dot(J1); var a11 := J1.dot(J1) + 1e-8
		var b0 := -J0.dot(err); var b1 := -J1.dot(err)
		var det := a00 * a11 - a01 * a01
		if absf(det) < 1e-12:
			break
		y[0] += clampf((b0 * a11 - b1 * a01) / det, -30.0, 30.0)
		y[1] += clampf((a00 * b1 - a01 * b0) / det, -30.0, 30.0)
	pose[kf] = Vector3(y[0], y[1], fo.z)

## Направление носка при ровной стопе (из позы покоя): вперёд и чуть вниз к носку, чуть наружу.
func rest_toe_dir(side: String) -> Vector3:
	var sk := A.skel
	var t := A.model_from_skel
	var fa := (t * sk.get_bone_global_rest(A.bone_idx[side + "_foot"])).origin
	var to := (t * sk.get_bone_global_rest(A._toe_idx[side])).origin
	return (to - fa).normalized()

## Положение лодыжки и направление носка, если стопа повернута на угол a (°, > 0 — носок вверх)
## вокруг точки опоры на земле: при a > 0 — вокруг пятки, при a < 0 — вокруг подушечки.
## ref — где была бы лодыжка при ровной стопе (x, z), высота — от земли.
func foot_roll(ref: Vector3, a: float, side: String, lift := 0.0) -> Array:
	var r := deg_to_rad(a)
	var ankle := Vector2(GROUND + ANKLE_H + lift, ref.z)      # (y, z)
	var piv: Vector2 = HEEL if a > 0.0 else BALL
	var pivot := Vector2(ankle.x + piv.x, ankle.y + piv.y)
	var off := Vector2(-piv.x, -piv.y)
	# поворот в плоскости (z вперёд, y вверх): носок вверх при a > 0
	var oz := off.y * cos(r) - off.x * sin(r)
	var oy := off.y * sin(r) + off.x * cos(r)
	var pos := Vector3(ref.x, pivot.x + oy, pivot.y + oz)
	var dir := Basis(Vector3.RIGHT, -r) * rest_toe_dir(side)
	return [pos, dir]

static func _det3(m: Array) -> float:
	return m[0][0] * (m[1][1] * m[2][2] - m[1][2] * m[2][1]) - m[0][1] * (m[1][0] * m[2][2] - m[1][2] * m[2][0]) + m[0][2] * (m[1][0] * m[2][1] - m[1][1] * m[2][0])

## Система 3×3 по Крамеру
static func _solve3(m: Array, r: Array) -> Vector3:
	var d := _det3(m)
	if absf(d) < 1e-14:
		return Vector3.ZERO
	var out := Vector3()
	for c in 3:
		var mc := []
		for i in 3:
			var row: Array = (m[i] as Array).duplicate()
			row[c] = r[i]
			mc.append(row)
		out[c] = _det3(mc) / d
	return out
