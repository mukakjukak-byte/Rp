class_name CharacterModel
extends Node3D
## Визуальная модель персонажа: GLB + процедурные анимации + цвет одежды.

const MODEL_PATH := "res://assets/models/characters/man.glb"
const SHIRT_MATS := ["lambert3SG"]
const PANTS_MATS := ["lambert4"]
const HAIR_MATS := ["Classic_Taper", "Classic_Taper_Scalp"]
## Части внутри головы, которых никогда не видно (язык, зубы) — не рисуем: −5,5 тыс. треугольников и 3 вызова.
const HIDDEN_MATS := ["Std_Tongue", "Std_Upper_Teeth", "Std_Lower_Teeth"]

static var _scene: PackedScene
static var _library: AnimationLibrary   # анимации одинаковы для всех копий модели — строим один раз

var anim: AnimationPlayer
var look: LookModifier      # голова и глаза следят за целью поверх анимации
var _model: Node3D
var _current := ""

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
	Toon.convert_tree(_model)   # мультяшное освещение
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var mat := mi.mesh.surface_get_material(0)
		var mname := mat.resource_name if mat else ""
		if mname in HIDDEN_MATS:
			mi.visible = false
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

func set_shirt_color(c: Color) -> void:
	_recolor(SHIRT_MATS, c)

func set_pants_color(c: Color) -> void:
	_recolor(PANTS_MATS, c)

func set_hair_color(c: Color) -> void:
	_recolor(HAIR_MATS, c)

func _recolor(names: Array, c: Color) -> void:
	if _model == null:
		return
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var mat := mi.mesh.surface_get_material(0)
		if mat and mat.resource_name in names and mat is BaseMaterial3D:
			var dup: BaseMaterial3D = mat.duplicate()
			dup.albedo_color = c
			mi.set_surface_override_material(0, Toon.material(dup))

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
