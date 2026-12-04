extends Node3D
## Точка входа: город (scenes/city/city.tscn), освещение, небо, игрок, камера, интерфейс.

const CITY := "res://scenes/city/city.tscn"

var player: Player
var rig: CameraRig
var _fps_label: Label

func _ready() -> void:
	GameInput.setup_actions()
	_environment()
	var city: Node3D = load(CITY).instantiate()
	add_child(city)
	var spawn := Vector3(186, 0.2, 148)
	var marker := city.get_node_or_null("Spawn") as Node3D
	if marker:
		spawn = marker.global_position
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.global_position = spawn
	rig = CameraRig.new()
	rig.name = "CameraRig"
	rig.target = player
	add_child(rig)
	player.camera_rig = rig
	rig.snap()
	_ui()

func _environment() -> void:
	var env := Environment.new()
	# небо
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/sky.gdshader")
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.width = 512
	nt.height = 512
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.008
	fn.fractal_octaves = 4
	nt.noise = fn
	sm.set_shader_parameter("cloud_noise", nt)
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# мягкий рассеянный свет: тени не чёрные, но без пересвета
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.70, 0.84)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.tonemap_white = 2.2
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.04
	# лёгкая дымка у горизонта
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.78, 0.87, 0.97)
	env.fog_depth_begin = 220.0
	env.fog_depth_end = 1100.0
	env.fog_depth_curve = 1.6
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# солнце — тёплое, не в зените
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-42, -128, 0)
	sun.light_energy = 1.05
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.shadow_opacity = 0.75
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)
	# голубая подсветка с противоположной стороны (без теней) — объём для теней
	var fill := DirectionalLight3D.new()
	fill.name = "SkyFill"
	fill.rotation_degrees = Vector3(-35, 52, 0)
	fill.light_energy = 0.28
	fill.light_color = Color(0.62, 0.75, 1.0)
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)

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
		var hint := Label.new()
		hint.text = "WASD — ходьба, Shift — бег, Пробел — прыжок, G — привет, клик — мышь-камера, Esc — отпустить мышь"
		hint.position = Vector2(16, 690)
		hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		hint.add_theme_constant_override("outline_size", 4)
		layer.add_child(hint)

func _process(_d: float) -> void:
	if _fps_label:
		_fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
