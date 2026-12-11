extends SceneTree
## Атлас госзданий: hospital, police_station, usb_hq (по 2048) и три виллы (по 1024) — одна текстура 4096
## и один общий материал (assets/parts/materials/hq_atlas.tres). UV моделей переносятся в свою клетку.
## Запуск после tools/hq/build.gd и tools/villa/build.gd: godot --headless -s tools/hq_atlas.gd
## Повторный запуск безопасен: уже перенесённые здания пропускаются.
const ATLAS := "res://assets/textures/hq_atlas.png"
const MAT := "res://assets/parts/materials/hq_atlas.tres"
const N := 4096
## имя -> [x, y, размер] клетки в пикселях
const CELLS := {
	"hospital": [0, 0, 2048], "police_station": [2048, 0, 2048], "usb_hq": [0, 2048, 2048],
	"villa_1": [2048, 2048, 1024], "villa_2": [3072, 2048, 1024], "villa_3": [2048, 3072, 1024],
}
const PAD := 0.004   # клетка чуть «внутрь»: мип-мапы соседей не протекают на край

func _init() -> void:
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	img.fill(Color(0.5, 0.5, 0.5))
	for k in CELLS:
		var c: Array = CELLS[k]
		var src := Image.load_from_file(ProjectSettings.globalize_path("res://assets/models/city/%s.png" % k))
		src.convert(Image.FORMAT_RGB8)
		if src.get_width() != c[2]:
			src.resize(c[2], c[2], Image.INTERPOLATE_LANCZOS)
		img.blit_rect(src, Rect2i(0, 0, c[2], c[2]), Vector2i(c[0], c[1]))
	img.save_png(ATLAS)
	print("атлас сохранён")
	quit()
