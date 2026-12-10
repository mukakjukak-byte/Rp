extends SceneTree
## Снимки интерьера базы ОПГ (scripts/world/gang_hq.gd) с теми же небом/тонмаппингом/контурами, что в игре.
## xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --resolution 1280x720 -s tools/hq_shots.gd -- <папка>
## В папке: hq_NN.png по каждой точке и hq_sheet.png (лист).

const F2 := 3.9

# [имя, камера, куда смотрит]
var views := [
	["Проходная", Vector3(-8.7, 1.75, 7.3), Vector3(-6.4, 1.0, 2.0)],
	["Лестница", Vector3(-6.3, 1.7, 6.2), Vector3(-10.0, 2.1, -2.5)],
	["Качалка", Vector3(-5.5, 2.1, 0.7), Vector3(-8.0, 0.7, -5.4)],
	["Зал", Vector3(2.7, 1.9, 7.5), Vector3(-1.8, 1.4, -2.8)],
	["Зал: второй свет", Vector3(-0.5, 1.5, -2.4), Vector3(-0.5, 4.9, 7.8)],
	["Зал с галереи", Vector3(2.8, F2 + 1.6, -3.5), Vector3(-1.0, 0.4, 3.2)],
	["Бильярд", Vector3(-2.8, 1.7, -0.8), Vector3(2.0, 0.8, -6.2)],
	["Бар", Vector3(4.5, 1.8, 7.5), Vector3(8.6, 1.2, 2.6)],
	["Касса", Vector3(4.6, 2.3, -0.2), Vector3(8.4, 0.7, -5.6)],
	["Галерея", Vector3(3.5, F2 + 1.75, -4.6), Vector3(-6.0, F2 + 0.6, -6.8)],
	["Комната отдыха", Vector3(-6.4, F2 + 1.9, 7.6), Vector3(-7.6, F2 + 0.6, -1.4)],
	["Кабинет", Vector3(4.6, F2 + 1.8, -7.1), Vector3(9.6, F2 + 1.0, -1.8)],
	["Кабинет: от стола", Vector3(9.9, F2 + 1.8, 0.3), Vector3(5.0, F2 + 0.9, -5.6)],
	["Переговорная", Vector3(4.6, F2 + 1.8, 7.4), Vector3(9.2, F2 + 0.6, 2.4)],
	["Дверь в спортзал", Vector3(-6.2, 1.7, 6.6), Vector3(-7.4, 1.0, 0.0)],
	["Музыкальный автомат", Vector3(7.6, 1.6, 4.6), Vector3(5.4, 0.9, 7.6)],
	["Касса: сумки", Vector3(6.0, 1.9, -2.0), Vector3(8.4, 0.3, -6.9)],
	["Дверь в кассу", Vector3(1.6, 1.7, -2.4), Vector3(4.6, 1.0, -4.6)],
	["Дверь в кабинет", Vector3(0.4, F2 + 1.7, -4.4), Vector3(4.4, F2 + 1.0, -5.6)],
	["Кабинет → переговорная", Vector3(6.0, F2 + 1.7, -1.2), Vector3(9.2, F2 + 1.0, 1.6)],
]

func _init() -> void:
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _go() -> void:
	var out_dir: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	_env()
	var hq := GangHQ.new()
	root.add_child(hq)
	# люди для масштаба
	for p: Array in [[Vector3(-6.2, 0, 2.15), PI], [Vector3(-2.4, 0, 4.7), 2.4], [Vector3(5.0, 0, 3.9), PI * 0.5],
			[Vector3(6.6, F2, -4.6), 2.2], [Vector3(-7.0, F2, 5.5), 0.6], [Vector3(-7.6, 0, -3.6), 0.3], [Vector3(7.4, 0, -2.6), PI]]:
		var m := CharacterModel.new()
		root.add_child(m)
		m.position = p[0]
		m.rotation.y = p[1]
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.05
	root.add_child(cam)
	cam.current = true
	for k in 8:
		await process_frame
	var cell := Vector2i(480, 270)
	var cols := 3
	var rows := ceili(views.size() / float(cols))
	var sheet := Image.create(cell.x * cols, cell.y * rows, false, Image.FORMAT_RGB8)
	for i in views.size():
		var v: Array = views[i]
		cam.look_at_from_position(v[1], v[2])
		for k in 4:
			await process_frame
		var im := root.get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.save_png("%s/hq_%02d.png" % [out_dir, i])
		var sm := im.duplicate() as Image
		sm.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(sm, Rect2i(Vector2i.ZERO, cell), Vector2i((i % cols) * cell.x, (i / cols) * cell.y))
		print(i, " ", v[0])
	sheet.save_png("%s/hq_sheet.png" % out_dir)
	quit()

func _env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.6, 0.8, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.8
	env.ambient_light_color = Color(0.70, 0.78, 1.0)
	env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
	env.tonemap_exposure = 1.15
	env.tonemap_white = 2.6
	env.glow_enabled = true
	env.glow_intensity = 0.1
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -140, 0)
	sun.light_energy = 1.05
	sun.light_color = Color(1.0, 0.94, 0.83)
	sun.shadow_enabled = true
	root.add_child(sun)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	q.mesh = qm
	q.extra_cull_margin = 16384.0
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/outline_post.gdshader")
	q.material_override = m
	root.add_child(q)
