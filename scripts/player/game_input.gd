class_name GameInput
extends RefCounted
## Общий ввод: сенсорное управление и клавиатура/мышь пишут сюда.

static var touch_move := Vector2.ZERO   # джойстик, x — вправо, y — вперёд (-1..1)
static var look_delta := Vector2.ZERO    # накопленный сдвиг камеры (пиксели)
static var jump_requested := false
static var run_toggle := false           # кнопка «Бег» на телефоне
static var wave_requested := false
static var dance_requested := false
# машина
static var interact_requested := false   # сесть / выйти (F, кнопка «Сесть»/«Выйти»)
static var handbrake := false            # кнопка «Ручник» удерживается
static var gas := false                  # педаль «Газ» на экране
static var brake_pedal := false          # педаль «Тормоз» на экране
static var horn_requested := false
static var in_car := false               # сейчас за рулём (меняет кнопки на экране)
static var near_car := false             # рядом машина — показать кнопку «Сесть»

static func consume_look() -> Vector2:
	var d := look_delta
	look_delta = Vector2.ZERO
	return d

static func setup_actions() -> void:
	var map := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "run": [KEY_SHIFT], "wave": [KEY_G], "dance": [KEY_H],
		"interact": [KEY_F], "horn": [KEY_Q],
	}
	for action in map:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
