extends Node3D
## Точка входа: город (scenes/city/city.tscn), освещение, небо, игрок, камера, интерфейс.

const CITY := "res://scenes/city/city_baked.scn"   # склеенный город (tools/bake_city.gd)
const HQ_POS := Vector3(-2600, 120, -2600)        # интерьер базы ОПГ — далеко за пределами карты

var player: Player
var rig: CameraRig
var _cars: Array[Car] = []
var _car_t := 0.0
var _car_age := 0.0
var _fps_label: Label
var _sun: DirectionalLight3D
# автокачество для телефонов: при просадке FPS снижаем нагрузку ступенями
var _q_level := 0
var _q_time := 0.0
var _q_frames := 0
var _q_warmup := 4.0
var _q_good := 0          # подряд замеров с запасом FPS (для шага вверх)
var _q_cap := 99          # выше этой ступени не поднимаемся (после неудачного шага вверх)
var _outline_mat: ShaderMaterial
var _env: Environment
var _vis_ranged: Array[GeometryInstance3D] = []   # мелочь с дальностью видимости (масштабируется по классу)

func _ready() -> void:
	GameInput.setup_actions()
	_environment()
	var city_path := OS.get_environment("MC_CITY")   # для инструментов (галерея зданий); в игре пусто
	var city: Node3D = load(city_path if city_path != "" else CITY).instantiate()
	add_child(city)
	# холмы — та же трава, что и на земле, светлее к вершине
	var hill_mat := CityGround.ground_material(load("res://assets/textures/grass.png"))
	hill_mat.set_shader_parameter("world_uv", true)
	hill_mat.set_shader_parameter("tile_m", 16.0)
	hill_mat.set_shader_parameter("hill", true)
	for gi in city.get_node("Hills").find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).material_override = hill_mat
	# холмы отодвинуты от трассы М-1: крутой край холма у самой дороги смотрится стеной
	for h in city.get_node("Hills").get_children():
		var hn := h as Node3D
		var c := Vector2(hn.position.x, hn.position.z)
		var need := hn.scale.x + 60.0
		var near := Vector2.ZERO
		var bd := 1e9
		for q in Highway.points():
			if q.distance_to(c) < bd:
				bd = q.distance_to(c)
				near = q
		if bd < need:
			c = near + (c - near).normalized() * need
			hn.position = Vector3(c.x, hn.position.y, c.y)
	if city.has_node("HQ"):
		Toon.convert_tree(city.get_node("HQ"))   # госздания (tools/hq) не склеены — свой мультяшный материал
		# тот же «фасадный» вид, что у склеенных домов: тень у земли, светлый верх, блики на стёклах
		for mi in city.get_node("HQ").find_children("*", "MeshInstance3D", true, false):
			for k in (mi as MeshInstance3D).mesh.get_surface_count():
				var m := (mi as MeshInstance3D).get_active_material(k)
				if m is ShaderMaterial:
					(m as ShaderMaterial).set_shader_parameter("facade", true)
	_add_outlines()
	var bridge := Bridge.new()
	bridge.name = "Bridge"
	add_child(bridge)
	bridge.setup(CityGround.BRIDGE_Z)
	var highway := Highway.new()   # трасса М-1 по полю вокруг города и северный мост на остров
	highway.name = "Highway"
	add_child(highway)
	highway.build()
	var village := Village.create(CityGround.BRIDGE_Z)   # остров за мостом: деревня и ферма
	add_child(village)
	var clouds := SkyClouds.new()
	clouds.name = "SkyClouds"
	add_child(clouds)
	# физические предметы: урны, ящики, бочки, конусы, мячи
	var props := PhysicsProps.new()
	props.name = "PhysicsProps"
	add_child(props)
	if city.has_node("Dynamic"):
		props.setup(city.get_node("Dynamic"))
	# птицы над городом, чайки над морем, фонтаны
	var life := CityLife.new()
	life.name = "CityLife"
	add_child(life)
	life.setup(city)
	# леса и рощи вокруг города
	var hills := Hills.setup(city.get_node("Hills"), self)   # плавные холмы с коллизией
	var shore := 336.0
	var g := city.find_children("*", "CityGround", true, false)
	if not g.is_empty():
		shore = (g[0] as CityGround)._shore_x()
	var scenery := Scenery.new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.setup(shore, hills)
	var spawn := Vector3(186, 0.2, 148)
	var marker := city.get_node_or_null("Spawn") as Node3D
	if marker:
		spawn = marker.global_position
	var plaza := SpawnPlaza.new()   # место появления: роза, кольцо, флаги
	plaza.name = "SpawnPlaza"
	add_child(plaza)
	plaza.build(spawn)
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.global_position = spawn
	player.reset_physics_interpolation()
	player.spawn_point = spawn
	props.player = player
	life.follow = player
	rig = CameraRig.new()
	rig.name = "CameraRig"
	rig.target = player
	add_child(rig)
	player.camera_rig = rig
	rig.snap()
	_spawn_cars(city)
	_spawn_cars(village)
	_spawn_cars(highway)
	_gang_hq(village)
	_ui()
	_minimap(village)
	_setup_quality()

## Радар и карта: метки мест и подписи районов.
func _minimap(village: Node3D) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var mm := Minimap.new()
	mm.player = player
	mm.rig = rig
	mm.hq_pos = HQ_POS
	var door := village.get_node_or_null("OpgDoor") as Node3D
	if door:
		mm.hq_door = door.global_position
		mm.blips.append([door.global_position, Color(0.62, 0.1, 0.14), "О", "База ОПГ «Северные»"])
	mm.blips.append([player.spawn_point, Color(0.25, 0.55, 0.95), "Ц", "Центр"])
	# подписи: [место, название, радиус района — для подписи под радаром]
	mm.labels = [
		[Vector3(30, 0, 50), "Chibi City", 380.0, Vector3(30, 0, -236)],
		[Vector3(-198, 0, 186), "Автосалон", 40.0],
		[Vector3(-234, 0, -126), "Гаражи", 40.0],
		[Vector3(-126, 0, -126), "Промзона", 45.0],
		[Vector3(-162, 0, -18), "Рынок", 30.0],
		[Vector3(-198, 0, 60), "Частный сектор", 55.0],
		[Vector3(-198, 0, 258), "Частный сектор", 50.0],
		[Vector3(18, 0, 90), "Деловой центр", 50.0],
		[Vector3(160, 0, -126), "Спальный район", 70.0],
		[Vector3(310, 0, 234), "Пляж", 30.0],
		[Vector3(500, 0, 258), "Южный мост", 150.0],
		[Vector3(490, 0, -60), "Северный мост", 150.0],
		[Vector3(-390, 0, -20), "Трасса М-1", 120.0, Vector3(-360, 0, -20)],
		[Vector3(0, 0, -312), "Трасса М-1", 150.0, Vector3(0, 0, -295)],
		[Vector3(720, 0, 262), "Деревня", 75.0],
		[Vector3(792, 0, 182), "Ферма", 45.0],
		[Vector3(800, 0, 380), "Остров", 220.0, Vector3(800, 0, 405)],
		[Vector3(30, 0, 50), "Окрестности", 2000.0],
	]
	layer.add_child(mm)

## База ОПГ: интерьер стоит далеко от карты (его не видно), вход и выход — «пикапы» у дверей.
func _gang_hq(village: Node3D) -> void:
	var door := village.get_node_or_null("OpgDoor") as Node3D
	if door == null:
		return
	var hq := GangHQ.new()
	hq.name = "GangHQ"
	hq.position = HQ_POS
	add_child(hq)
	var out_spot := Marker3D.new()      # куда выходим: на крыльце, лицом от двери
	out_spot.position = door.global_position + Vector3(0, 0.5, -2.2)
	add_child(out_spot)
	var in_spot := Marker3D.new()       # куда входим: холл у двери, лицом внутрь
	in_spot.position = HQ_POS + Vector3(-8.0, 0.0, 5.2)
	add_child(in_spot)
	var enter := DoorPickup.make("ОПГ «Северные»", "Вход")
	enter.position = door.global_position + Vector3(0, 0.5, -1.0)
	enter.target = in_spot
	enter.target_yaw = 0.0
	enter.player = player
	add_child(enter)
	var leave := DoorPickup.make("Выход", "на улицу")
	leave.position = HQ_POS + Vector3(-8.0, 0.0, 6.9)
	leave.target = out_spot
	leave.target_yaw = 0.0
	leave.player = player
	add_child(leave)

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
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# рассеянный свет от неба + яркое солнце, кривая ACES, лёгкое свечение
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.6
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_color = Color(0.7, 0.78, 0.98)   # тени прохладно-голубые: на контрасте с тёплым солнцем
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED   # отражения неба на телефоне слишком дорогие
	# мягкое «плечо» тонмаппинга: белые стены и тротуары не выгорают в чистый белый.
	# Экспозиция и насыщенность ниже, чем было (1.15 / 1.2): на планшете картинка «слепила».
	env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
	env.tonemap_exposure = 0.97
	env.tonemap_white = 3.2
	env.glow_enabled = true
	env.glow_intensity = 0.1
	env.glow_strength = 1.0
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.13
	env.adjustment_contrast = 1.04
	env.adjustment_brightness = 1.0
	# воздушная перспектива — дальние дома голубеют
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.76, 0.9, 1.0)
	env.fog_density = 1.0
	env.fog_depth_begin = 190.0
	env.fog_depth_end = 1150.0
	env.fog_depth_curve = 1.3
	env.fog_sky_affect = 0.0
	_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# солнце: тёплое, яркое, ~40° над горизонтом
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-46, -140, 0)
	sun.light_energy = 1.04
	sun.light_color = Color(1.0, 0.91, 0.77)   # тёплое солнце, но не оранжевое
	sun.light_angular_distance = 0.6
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.0
	sun.shadow_opacity = 0.82
	# ПК: 4 каскада — у персонажа и рядом тени чёткие, вдали — дешёвые
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.45
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_fade_start = 0.85
	add_child(sun)
	_sun = sun

var _speedo: Speedometer

## Машины, в которые можно сесть: точки из склеенного города (узел Drive), сцены — assets/vehicles.
func _spawn_cars(city: Node) -> void:
	var drive := city.get_node_or_null("Drive")
	if drive == null:
		return
	var holder := Node3D.new()
	holder.name = "Cars"
	add_child(holder)
	for m in drive.get_children():
		var path := "res://assets/vehicles/%s.tscn" % String(m.get_meta("car", ""))
		if not ResourceLoader.exists(path):
			push_error("нет машины %s (не попала в сборку?)" % path)
			continue
		var c: Node3D = (load(path) as PackedScene).instantiate()
		holder.add_child(c)
		# модель машины развёрнута на 180° (перед VehicleBody3D = +Z), точка — от стоящей машины города
		c.global_transform = (m as Node3D).global_transform.translated(Vector3(0, 0.15, 0)) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		c.reset_physics_interpolation()
		Toon.convert_tree(c)
		# стоящая машина рисуется как склеенный город: кузов до 110 м, колёса до 45 м
		var body := c.get_node_or_null("Body") as GeometryInstance3D
		if body:
			body.visibility_range_end = 110.0
		for w in c.get_children():
			if w is VehicleWheel3D and w.get_child_count() > 0:
				(w.get_child(0) as GeometryInstance3D).visibility_range_end = 45.0
		_cars.append(c)   # сперва машина встаёт на колёса, потом _stream_cars её «усыпит»

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var title := Label.new()
	title.text = "Chibi RP"
	var inset := TouchControls.safe_insets(get_viewport())   # вырез камеры у телефона
	title.position = Vector2(16 + inset.x, 10)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("outline_size", 6)
	layer.add_child(title)
	_fps_label = Label.new()   # счётчик сверху по центру (слева его закрывал радар): FPS и замеры для отладки
	_fps_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fps_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_fps_label.position.y = 4.0
	_fps_label.add_theme_font_size_override("font_size", 14)
	_fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_fps_label.add_theme_constant_override("outline_size", 4)
	layer.add_child(_fps_label)
	if DisplayServer.is_touchscreen_available() or Perf.mobile():
		layer.add_child(TouchControls.new())
	_speedo = Speedometer.new()
	layer.add_child(_speedo)
	if not (DisplayServer.is_touchscreen_available() or Perf.mobile()):
		var hint := Label.new()
		hint.text = "WASD — ходьба, Shift — бег, Пробел — прыжок, G — привет, H — танец, F — сесть/выйти, Q — сигнал, Пробел в машине — ручник, клик — мышь-камера"
		hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		hint.position = Vector2(16, get_viewport().get_visible_rect().size.y - 30)
		hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		hint.add_theme_constant_override("outline_size", 4)
		layer.add_child(hint)

## Машины рядом с игроком — живые (физика, звук), дальние — «заморожены» (как статичный город).
func _stream_cars(d: float) -> void:
	_car_t -= d
	if _car_t > 0.0 or player == null:
		return
	_car_t = 0.25
	_car_age += 0.25
	var pp := player.global_position
	for c in _cars:
		var dist := pp.distance_to(c.global_position)
		if c.parked and dist < 40.0:
			c.park(false)
		elif not c.parked and dist > 55.0 and c.driver == null and c.linear_velocity.length() < 0.3 and _car_age > 2.0:
			c.park(true)

func _process(_d: float) -> void:
	_stream_cars(_d)
	if _speedo and player:
		_speedo.car = player.car
	_stats_t -= _d
	if _fps_label and _stats_t <= 0.0:
		_stats_t = 0.5
		_fps_label.text = _stats_text()
	_auto_quality(_d)

var _stats_t := 0.0
## Строка замеров: по скриншоту с телефона видно, что тормозит — процессор (скрипты, физика, подготовка кадра)
## или видеочип (вызовы отрисовки, треугольники, время GPU).
func _stats_text() -> String:
	var vp_rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)
	var t := Perf.tier()
	var head := "FPS %d" % Engine.get_frames_per_second()
	if t < 2:
		head += "  ·  %s Q-%d" % [["слабый", "средний"][t], _q_level]
	var cpu := "скрипты %.1f · физика %.1f · кадр CPU %.1f · GPU %.1f мс" % [
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		RenderingServer.viewport_get_measured_render_time_cpu(vp_rid), RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)]
	var gpu := "%d выз. · %d тыс. треуг. · %s" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_video_adapter_name()]
	return "%s\n%s\n%s" % [head, cpu, gpu]

## Пороги FPS по классу устройства: ниже down — ступень проще, выше up (дважды подряд) — ступень лучше.
## Слабый телефон держим 20-60 (цель ~30), средний 25-120 (цель ~40).
const Q_DOWN := [27.0, 36.0, 40.0]
const Q_UP := [50.0, 57.0, 200.0]
const Q_MAX := 4

## Каждые 3 с: средний FPS -> ступень качества (_apply_quality).
func _auto_quality(d: float) -> void:
	if _q_warmup > 0.0:
		_q_warmup -= d
		return
	_q_time += d
	_q_frames += 1
	if _q_time < 3.0:
		return
	var fps := _q_frames / _q_time
	_q_time = 0.0
	_q_frames = 0
	var t := Perf.tier()
	if fps < Q_DOWN[t] and _q_level < Q_MAX:
		if _q_good < 0:
			_q_cap = _q_level   # только что поднялись — и не вытянули: выше не идём
		_q_level += 1
		_q_good = 0
		_apply_quality()
	elif fps > Q_UP[t] and _q_level > 0 and _q_level - 1 < _q_cap:
		_q_good += 1
		if _q_good >= 2:
			_q_level -= 1
			_q_good = -1   # метка «только что поднялись»
			_apply_quality()
	elif _q_good < 0:
		_q_good = 0

## Настройки графики = класс устройства (Perf.tier) + ступень автокачества _q_level.
## Ступени: 1 — тени ближе; 2 — сглаживание 2x, упрощённые модели раньше, мелочь ближе;
## 3 — тени только рядом (24 м); 4 — простая обводка и облегчённые шейдеры.
func _apply_quality() -> void:
	var t := Perf.tier()
	var L := _q_level
	var vp := get_viewport()
	# Разрешение 3D НЕ снижаем никогда (на планшете это давало «пиксели»), сглаживание не ниже 2x,
	# тени не выключаем совсем (без них плоский свет) — снижаем только то, что не портит картинку.
	var msaa: int = [Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][t]
	var sh_dist: float = [40.0, 58.0, 110.0][t]
	var lod_th: float = [4.0, 3.0, 1.0][t]
	var vis_k: float = [0.75, 0.85, 1.0][t]
	var cheap := t == 0
	if L >= 1:
		sh_dist *= 0.7
	if L >= 2:
		msaa = mini(msaa, Viewport.MSAA_2X)
		lod_th *= 1.6
		vis_k *= 0.8
	if L >= 3:
		sh_dist = minf(sh_dist, 24.0)
	if L >= 4:
		cheap = true
	vp.msaa_3d = msaa as Viewport.MSAA
	vp.mesh_lod_threshold = lod_th
	vp.scaling_3d_scale = 1.0
	if _sun:
		_sun.shadow_enabled = true
		_sun.directional_shadow_max_distance = sh_dist
		match t:
			0:   # одна карта теней вместо каскадов: тени рисуются один раз
				_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			1:   # на телефоне 2 каскада: проход теней — почти половина треугольников кадра
				_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				_sun.directional_shadow_blend_splits = false
				_sun.directional_shadow_split_1 = 0.22
	if _outline_mat:
		_outline_mat.set_shader_parameter("cheap", cheap)
	# слабый телефон: без свечения (лишние полноэкранные проходы) и без декоративных мелочей в шейдерах
	var lite := t == 0 or L >= 4
	RenderingServer.global_shader_parameter_set("gfx_lite", lite)
	if _env:
		_env.glow_enabled = not (lite or L >= 3)
	for g in _vis_ranged:
		if is_instance_valid(g):
			g.visibility_range_end = float(g.get_meta("vis0")) * vis_k
	if rig and rig.camera:
		rig.camera.far = [430.0, 700.0, 900.0][t]
	# большой город: на телефоне дальние кварталы не рисуются, граница прячется в дымке
	if _env:
		_env.fog_depth_begin = [130.0, 200.0, 190.0][t]
		_env.fog_depth_end = [440.0, 780.0, 1150.0][t]

## Один раз после сборки мира: класс устройства, частота кадров, список мелочи с дальностью видимости.
func _setup_quality() -> void:
	var t := Perf.tier()
	Engine.max_fps = [60, 120, 0][t]   # слабый телефон не греем выше 60 кадров
	if t == 0:
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
		# процессор слабого телефона: физика 30 раз в секунду (движение сглаживает интерполяция),
		# и при просадке не больше 3 шагов физики за кадр — иначе FPS проваливается «лавиной»
		Engine.physics_ticks_per_second = 30
		Engine.max_physics_steps_per_frame = 3
	elif t == 1:
		Engine.max_physics_steps_per_frame = 4
	var car_parts := {}
	for c in _cars:
		for n in c.find_children("*", "GeometryInstance3D", true, false):
			car_parts[n] = true
	for n in find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if car_parts.has(g):
			continue   # машины видно как раньше (до 110 м), в них садятся
		if g.visibility_range_end > 0.0 and g.visibility_range_end < 200.0:
			g.set_meta("vis0", g.visibility_range_end)
			_vis_ranged.append(g)
	_apply_quality()


## Мультяшные контуры поверх всего (полноэкранный проход, работает с любой камерой).
func _add_outlines() -> void:
	var q := MeshInstance3D.new()
	q.name = "Outlines"
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	q.mesh = qm
	q.extra_cull_margin = 16384.0
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/outline_post.gdshader")
	q.material_override = m
	_outline_mat = m
	add_child(q)
