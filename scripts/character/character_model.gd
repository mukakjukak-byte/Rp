class_name CharacterModel
extends Node3D
## Визуальная модель персонажа: запечённый меш + анимации ручной работы (CharAnims) + живой взгляд.
## man_toon.scn делает tools/bake_character.gd из man.glb: один меш, 2 вызова отрисовки, один атлас, LOD.

const MODEL_PATH := "res://assets/models/characters/man_toon.scn"

static var _scene: PackedScene
static var _library: AnimationLibrary   # анимации одинаковы для всех копий модели — строим один раз

var anim: AnimationPlayer
var look: LookModifier      # голова и глаза следят за целью поверх анимации
var _model: Node3D
var _current := ""

const MOBILE_LOD_BIAS := 0.3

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
	if OS.has_feature("mobile"):
		# на телефоне персонаж (~100 тыс. треугольников, плюс два прохода теней) берёт упрощённые LOD раньше
		for mi in _model.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).lod_bias = MOBILE_LOD_BIAS
	var skels := _model.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	if _library == null:
		var gen := CharAnims.new(_model, skels[0])
		if not gen.is_valid():
			push_warning("Риг не похож на CC_Base — анимации отключены")
			return
		_library = gen.build_library()
	anim = AnimationPlayer.new()
	_model.add_child(anim)
	anim.add_animation_library("", _library)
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
