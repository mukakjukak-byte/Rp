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
	var plaza := SpawnPlaza.new()   # место появления: роза, кольцо, буквы «МУЛЬТИ СИТИ», флаги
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
		[Vector3(160, 0, 165), "Мульти Сити", 190.0, Vector3(165, 0, -14)],
		[Vector3(278, 0, 300), "Порт", 38.0],
		[Vector3(338, 0, 150), "Пляж", 20.0],
		[Vector3(484, 0, 240), "Южный мост", 125.0],
		[Vector3(470, 0, 72), "Северный мост", 115.0, Vector3(500, 0, 50)],
		[Vector3(-82, 0, 70), "Трасса М-1", 80.0, Vector3(-82, 0, 40)],
		[Vector3(120, 0, -88), "Трасса М-1", 95.0, Vector3(110, 0, -105)],
		[Vector3(720, 0, 262), "Деревня", 75.0],
		[Vector3(792, 0, 182), "Ферма", 45.0],
		[Vector3(800, 0, 380), "Остров", 220.0, Vector3(800, 0, 405)],
		[Vector3(160, 0, 165), "Окрестности", 2000.0],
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
	env.ambient_light_energy = 0.68
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_color = Color(0.70, 0.78, 1.0)   # тени голубоватые, но не чёрно-синие
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED   # отражения неба на телефоне слишком дорогие
	# мягкое «плечо» тонмаппинга: белые стены и тротуары не выгорают в чистый белый
	env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
	env.tonemap_exposure = 1.15
	env.tonemap_white = 2.6
	env.glow_enabled = true
	env.glow_intensity = 0.1
	env.glow_strength = 1.0
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	env.adjustment_contrast = 1.06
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
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# солнце: тёплое, яркое, ~40° над горизонтом
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-46, -140, 0)
	sun.light_energy = 1.05
	sun.light_color = Color(1.0, 0.94, 0.83)   # свежее утреннее солнце, без оранжевого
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
	if OS.has_feature("mobile"):
		# на телефоне тени ближе: проход теней — почти половина треугольников кадра
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_blend_splits = false
		sun.directional_shadow_max_distance = 60.0
		sun.directional_shadow_split_1 = 0.22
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
	title.text = "Мульти Сити РП"
	var inset := TouchControls.safe_insets(get_viewport())   # вырез камеры у телефона
	title.position = Vector2(16 + inset.x, 10)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("outline_size", 6)
	layer.add_child(title)
	_fps_label = Label.new()
	_fps_label.position = Vector2(16 + inset.x, 44)
	_fps_label.add_theme_font_size_override("font_size", 16)
	_fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_fps_label.add_theme_constant_override("outline_size", 4)
	layer.add_child(_fps_label)
	if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		layer.add_child(TouchControls.new())
	_speedo = Speedometer.new()
	layer.add_child(_speedo)
	if not (DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")):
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
	if _fps_label:
		_fps_label.text = "FPS: %d" % Engine.get_frames_per_second() + ("  Q-%d" % _q_level if _q_level > 0 else "")
	_auto_quality(_d)

## Каждые 3 с: если средний FPS < 40 — ступень ниже (дальность теней, сглаживание, тени, и лишь потом разрешение 3D).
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
	if fps >= 40.0 or _q_level >= 4:
		return
	_q_level += 1
	var vp := get_viewport()
	match _q_level:
		# картинку не «мылим»: сначала убираем дорогое (тени, сглаживание), разрешение — в последнюю очередь
		1:
			if _sun:
				_sun.directional_shadow_max_distance = 40.0
		2:
			vp.msaa_3d = Viewport.MSAA_DISABLED
		3:
			if _sun:
				_sun.shadow_enabled = false
		4:
			# контуры — часть стиля, их не выключаем
			vp.scaling_3d_scale = 0.85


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
	add_child(q)
