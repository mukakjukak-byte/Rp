extends SceneTree
## Снимки образца участка в игровом мире (свет, тени, обводка как в игре).
## godot --rendering-driver opengl3 --resolution 1280x800 -s tools/police/show.gd -- <outdir>
const ORIGIN := Vector3(-46, 0, 128)
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
func _go():
	var out := OS.get_cmdline_user_args()[0]
	var w = load("res://scenes/world.tscn").instantiate(); w.set("_q_warmup", 1e9); root.add_child(w)
	for i in 10: await physics_frame
	var holder := Node3D.new()
	root.add_child(holder)
	holder.transform = Transform3D(Basis(Vector3.UP, PI / 2), ORIGIN)
	var m: Node3D = load("res://assets/parts/police_station.tscn").instantiate()
	m.position.y = 0.05
	holder.add_child(m)
	# площадка из плитки под участком
	var pave := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(26, 0.1, 20)
	pave.mesh = bm
	var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.78, 0.75, 0.72)
	pave.material_override = pm
	pave.position = Vector3(1.5, 0.0, 2.5)
	holder.add_child(pave)
	Toon.convert_tree(holder)
	# персонаж у входа — для масштаба
	for p in w.find_children("*", "CharacterBody3D", true, false):
		(p as Node3D).global_position = holder.transform * Vector3(-1.2, 0.4, 8.2)
		(p as Node3D).global_rotation = Vector3(0, PI / 2 + PI, 0)
		break
	for i in 30: await physics_frame
	var cam := Camera3D.new(); root.add_child(cam); cam.far = 2000; cam.fov = 55; cam.current = true
	var views := {
		"1_front34": [Vector3(-14, 4.5, 19), Vector3(0.5, 3.8, 0)],
		"2_front": [Vector3(0, 3.0, 24), Vector3(0, 4.2, 0)],
		"3_right34": [Vector3(19, 5, 15), Vector3(2, 3.5, 0)],
		"4_back34": [Vector3(-16, 7, -17), Vector3(1, 3.5, 0)],
		"5_entrance": [Vector3(-3.5, 1.7, 11.5), Vector3(0, 2.6, 4)],
		"6_top": [Vector3(-20, 22, 22), Vector3(1, 2, 0)],
	}
	for k in views:
		var v: Array = views[k]
		cam.look_at_from_position(holder.transform * v[0], holder.transform * v[1])
		for f in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png(out + "/" + k + ".png")
	quit()
