extends SceneTree
## Карта для радара и полноэкранной карты: мир сверху ортокамерой → assets/map/map.png.
## Запуск: xvfb-run godot --rendering-driver opengl3 --resolution 2048x1024 -s tools/bake_map.gd [-- x0 z0 x1 z1 out.png]
var X0 := -460.0
var Z0 := -325.0
var X1 := 1040.0
var Z1 := 425.0
var OUT := "res://assets/map/map.png"

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 4:
		X0 = float(a[0]); Z0 = float(a[1]); X1 = float(a[2]); Z1 = float(a[3])
	if a.size() >= 5:
		OUT = a[4]
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _go() -> void:
	var w = load("res://scenes/world.tscn").instantiate()
	w.set("_q_warmup", 1e9)
	root.add_child(w)
	for i in 10: await physics_frame
	# без тумана, облаков, их теней и игрока; тени солнца мягче — карта читается
	for we in w.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = (we as WorldEnvironment).environment
		env.fog_enabled = false
		env.glow_enabled = false
	RenderingServer.global_shader_parameter_set("cloud_shadows", 0.0)
	for n in ["SkyClouds", "Player", "CameraRig"]:
		var nd := w.get_node_or_null(n) as Node3D
		if nd: nd.visible = false
	for c in w.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var sun := w.get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.rotation_degrees = Vector3(-62, -150, 0)
		sun.directional_shadow_max_distance = 1400.0
		sun.shadow_opacity = 0.45
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = X1 - X0
	cam.near = 1.0
	cam.far = 1200.0
	root.add_child(cam)
	cam.global_position = Vector3((X0 + X1) * 0.5, 600.0, (Z0 + Z1) * 0.5)
	cam.rotation_degrees = Vector3(-90, 0, 0)   # верх кадра — север (-Z)
	cam.current = true
	for i in 12: await process_frame
	var im := root.get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.save_png(OUT)
	print("map ", im.get_size(), " -> ", OUT, "  bounds ", [X0, Z0, X1, Z1])
	quit()
