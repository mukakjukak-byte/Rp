extends SceneTree
## Запекание библиотеки анимаций персонажа (CharAnims + ИК) в файл: на телефоне не нужно считать
## ИК при запуске. Перезапускать после каждого изменения scripts/character/char_anims.gd / char_ik.gd.
## godot --headless -s tools/bake_anims.gd
func _init():
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _go():
	var m: Node3D = load(CharacterModel.MODEL_PATH).instantiate()
	root.add_child(m)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var t0 := Time.get_ticks_msec()
	var lib := CharAnims.new(m, sk).build_library()
	var err := ResourceSaver.save(lib, CharacterModel.ANIMS_PATH, ResourceSaver.FLAG_COMPRESS)
	print("анимаций ", lib.get_animation_list().size(), " за ", Time.get_ticks_msec() - t0, " мс, сохранено: ", error_string(err))
	quit()
