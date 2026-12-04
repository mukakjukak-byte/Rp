extends Node3D
## Точка входа: строит город, ставит игрока, камеру и интерфейс.

var player: Player
var rig: CameraRig
var _fps_label: Label

func _ready() -> void:
	GameInput.setup_actions()
	_environment()
	var info := CityBuilder.new().build(self)
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.global_position = info.spawn
	rig = CameraRig.new()
	rig.name = "CameraRig"
	rig.target = player
	rig.yaw = 0.0
	add_child(rig)
	player.camera_rig = rig
	rig.snap()
	_ui()

func _environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.30, 0.56, 0.95)
	sm.sky_horizon_color = Color(0.72, 0.86, 1.0)
	sm.ground_horizon_color = Color(0.72, 0.86, 1.0)
	sm.ground_bottom_color = Color(0.45, 0.6, 0.45)
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.84, 1.0)
	env.fog_density = 0.0012
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 0.95
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var title := Label.new()
	title.text = "Мульти Сити РП"
	title.position = Vector2(16, 10)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("outline_size", 6)
	layer.add_child(title)
	_fps_label = Label.new()
	_fps_label.position = Vector2(16, 44)
	_fps_label.add_theme_font_size_override("font_size", 16)
	_fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_fps_label.add_theme_constant_override("outline_size", 4)
	layer.add_child(_fps_label)
	if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		layer.add_child(TouchControls.new())
	else:
		_fps_label.text = ""
		var hint := Label.new()
		hint.text = "WASD — ходьба, Shift — бег, Пробел — прыжок, G — привет, клик — мышь-камера, Esc — отпустить мышь"
		hint.position = Vector2(16, 690)
		hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		hint.add_theme_constant_override("outline_size", 4)
		layer.add_child(hint)

func _process(_d: float) -> void:
	if _fps_label:
		_fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
