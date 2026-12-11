class_name CharacterModel
extends Node3D
## Визуальная модель персонажа: запечённый меш + анимации ручной работы (CharAnims) + живой взгляд.
## man_toon.scn делает tools/bake_character.gd из man.glb: один меш, 2 вызова отрисовки, один атлас, LOD.

const MODEL_PATH := "res://assets/models/characters/man_toon.scn"
const ANIMS_PATH := "res://assets/models/characters/man_anims.res"   # tools/bake_anims.gd

static var _scene: PackedScene
static var _library: AnimationLibrary   # анимации одинаковы для всех копий модели — строим один раз

var anim: AnimationPlayer
var look: LookModifier      # голова и глаза следят за целью поверх анимации
var secondary: SecondaryMotion   # инерция корпуса/рук, пружинка приземления, дыхание после бега
const LOCO := ["walk_slow", "walk", "jog", "run"]
static var loco_speed := {}      # естественная скорость каждого цикла (стопы не скользят при speed_scale = v / она)
var _model: Node3D
var _current := ""

## Упрощённые LOD персонажа выкидывают петли рёбер у коленей и локтей: ноги при ходьбе
## становятся прямыми «палками». Порог LOD вьюпорта на телефонах 3–6.4 px, поэтому bias
## его перекрывает: вблизи всегда полная сетка, LOD включается только у далёких фигурок.
const LOD_BIAS := 8.0

func _ready() -> void:
	if _scene == null and ResourceLoader.exists(MODEL_PATH):
		_scene = load(MODEL_PATH)
	if _scene == null:
		_build_fallback()
		return
	_model = _scene.instantiate()
	_model.rotation.y = PI # модель смотрит в +Z, в Godot «вперёд» = -Z
	_model.position.y = -0.057
	add_child(_model)
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).lod_bias = LOD_BIAS
	var skels := _model.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	if _library == null and ResourceLoader.exists(ANIMS_PATH):
		_library = load(ANIMS_PATH)
	if _library == null:
		var gen := CharAnims.new(_model, skels[0])
		if not gen.is_valid():
			push_warning("Риг не похож на CC_Base — анимации отключены")
			return
		_library = gen.build_library()
	if loco_speed.is_empty():
		loco_speed = {"walk_slow": CharAnims.natural_speed(CharAnims.WALK_SLOW), "walk": CharAnims.natural_speed(CharAnims.WALK),
			"jog": CharAnims.natural_speed(CharAnims.JOG), "run": CharAnims.natural_speed(CharAnims.RUN)}
	anim = AnimationPlayer.new()
	_model.add_child(anim)
	anim.add_animation_library("", _library)
	secondary = SecondaryMotion.new()
	secondary.model_root = _model
	skels[0].add_child(secondary)
	look = LookModifier.new()
	look.model_root = _model
	skels[0].add_child(look)
	play("idle", 0.0)

func play(name: String, blend := 0.18, speed := 1.0) -> void:
	if anim == null:
		return
	if name != _current:
		_current = name
		anim.play(name, blend)
	anim.speed_scale = speed

## Цикл передвижения: при смене (ходьба ↔ трусца ↔ бег) новый цикл начинается с той же фазы шага,
## чтобы ноги не «перескакивали». speed — реальная скорость персонажа, м/с.
func play_loco(name: String, speed: float, blend := 0.25) -> void:
	if anim == null:
		return
	var sc := clampf(speed / float(loco_speed.get(name, 1.0)), 0.55, 1.6)
	if name == _current:
		anim.speed_scale = sc
		return
	var phase := 0.0
	var was_loco := _current in LOCO
	if was_loco and anim.current_animation != "":
		var cur_len := anim.current_animation_length
		# касание левой — 0, правой — 0.5 у всех циклов: продолжаем с той же фазы
		phase = anim.current_animation_position / maxf(cur_len, 0.001)
	_current = name
	anim.play(name, blend)
	anim.speed_scale = sc
	if was_loco:
		anim.seek(phase * anim.current_animation_length, false)

## Ускорение (мир) и усталость — для вторичной динамики.
func set_motion(acc_world: Vector3, exertion: float, w := 1.0) -> void:
	if secondary == null or _model == null:
		return
	secondary.accel = _model.global_transform.basis.orthonormalized().inverse() * acc_world
	secondary.exertion = exertion
	secondary.weight = w

func land(speed: float) -> void:
	if secondary:
		secondary.land(speed)

func current() -> String:
	return _current

## Длительность анимации (для разовых idle-вариаций).
func length_of(name: String) -> float:
	return anim.get_animation(name).length if anim and anim.has_animation(name) else 0.0

func _build_fallback() -> void:
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.3
	cap.height = 1.7
	mi.mesh = cap
	mi.position.y = 0.85
	add_child(mi)
