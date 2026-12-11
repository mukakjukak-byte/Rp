extends SceneTree
## Замер нагрузки: godot -s tools/perf_probe.gd -- [tag]
## Для каждой точки: вызовы отрисовки, объекты, треугольники, время кадра (CPU-рендер — только для сравнения).
var VIEWS := {
	"spawn": [Vector3(162, 1.8, 158), Vector3(162, 3, 120)],
	"spawn_back": [Vector3(162, 1.8, 150), Vector3(162, 3, 200)],
	"avenue": [Vector3(14, 2.5, 162), Vector3(150, 4, 162)],
	"mainstreet": [Vector3(162, 2.5, 318), Vector3(162, 5, 200)],
	"downtown": [Vector3(60, 2.5, 210), Vector3(200, 16, 190)],
	"towers": [Vector3(166, 2.5, 216), Vector3(138, 18, 186)],
	"beach": [Vector3(314, 3, 120), Vector3(340, 1, 162)],
	"car_high": [Vector3(100, 6, 300), Vector3(200, 0, 150)],
	"overview": [Vector3(-60, 150, 420), Vector3(160, 0, 160)],
}
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)
func _info(k) -> int:
	return RenderingServer.get_rendering_info(k)
func _go():
	var tag: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	var w = load("res://scenes/world.tscn").instantiate()
	w.set("_q_warmup", 1e9)
	root.add_child(w)
	for i in 30: await process_frame
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.far = w.rig.camera.far if w.rig else 900.0; cam.fov = 70; cam.current = true
	var tot := [0, 0, 0, 0.0]
	for v in VIEWS:
		cam.global_position = VIEWS[v][0]
		cam.look_at(VIEWS[v][1])
		for i in 6: await process_frame
		var t0 := Time.get_ticks_usec()
		for i in 10: await process_frame
		var ms := (Time.get_ticks_usec() - t0) / 10000.0
		var dc := _info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var ob := _info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		var pr := _info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var vp := root.get_viewport()
		var vis_t := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		var sh_t := vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		var vis_d := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var sh_d := vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		print("%s %-12s dc %5d (vis %d sh %d)  obj %5d  tris %8d (vis %d sh %d)  %.1f ms" % [tag, v, dc, vis_d, sh_d, ob, pr, vis_t, sh_t, ms])
		tot[0] += dc; tot[1] += ob; tot[2] += pr; tot[3] += ms
		if OS.get_environment("PERF_SHOT") != "":
			root.get_viewport().get_texture().get_image().save_png(OS.get_environment("PERF_SHOT") + "/" + v + ".png")
	var n := VIEWS.size()
	print("%s CPU: process %.2f ms, physics %.2f ms, объектов в памяти %d, физ. тел %d" % [tag,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)])
	print("%s AVG dc %d  obj %d  tris %d  %.1f ms  | VRAM tex %.0f MB, buf %.0f MB" % [tag, tot[0] / n, tot[1] / n, tot[2] / n, tot[3] / n,
		_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, _info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0])
	quit()
