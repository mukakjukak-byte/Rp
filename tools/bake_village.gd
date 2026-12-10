extends SceneTree
## Запекание деревни на острове (scripts/world/village.gd) в готовую сцену assets/village/village.scn:
## в игре не нужно строить ~100 тыс. треугольников скриптом при каждом запуске.
## Запуск: godot --headless -s tools/bake_village.gd
const OUT := "res://assets/village/village.scn"

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var v := Village.new()
	v.name = "Village"
	v.build(CityGround.BRIDGE_Z)
	print("построено за %d мс" % (Time.get_ticks_msec() - t0))
	for n in v.find_children("*", "", true, false):
		n.owner = v
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/village"))
	var ps := PackedScene.new()
	ps.pack(v)
	var err := ResourceSaver.save(ps, OUT, ResourceSaver.FLAG_COMPRESS)
	print("сохранено: %s (%s)" % [OUT, error_string(err)])
	v.free()
	quit()
