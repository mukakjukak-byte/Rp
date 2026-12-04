class_name TouchControls
extends Control
## Мультитач: плавающий джойстик слева, обзор свайпом справа, кнопки.

const JOY_RADIUS := 95.0
const KNOB_RADIUS := 42.0

var _joy_finger := -1
var _joy_center := Vector2.ZERO
var _joy_pos := Vector2.ZERO
var _look_fingers := {}       # index -> последняя позиция
var _button_fingers := {}     # index -> имя кнопки
var _buttons := {}            # имя -> {pos, r, label}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	var s := get_viewport_rect().size
	_joy_center = Vector2(190, s.y - 190)
	if _joy_finger < 0:
		_joy_pos = _joy_center
	_buttons = {
		"jump": {"pos": Vector2(s.x - 140, s.y - 150), "r": 72.0, "label": "Прыжок"},
		"run": {"pos": Vector2(s.x - 300, s.y - 105), "r": 54.0, "label": "Бег"},
		"wave": {"pos": Vector2(s.x - 120, s.y - 330), "r": 48.0, "label": "Привет"},
		"dance": {"pos": Vector2(s.x - 240, s.y - 290), "r": 48.0, "label": "Танец"},
	}
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_down(event.index, event.position)
		else:
			_touch_up(event.index)
	elif event is InputEventScreenDrag:
		_touch_move(event.index, event.position)

func _touch_down(i: int, p: Vector2) -> void:
	for name in _buttons:
		var b: Dictionary = _buttons[name]
		if p.distance_to(b.pos) <= b.r * 1.15:
			_button_fingers[i] = name
			_press(name)
			queue_redraw()
			return
	var s := get_viewport_rect().size
	if p.x < s.x * 0.42 and p.y > s.y * 0.3 and _joy_finger < 0:
		_joy_finger = i
		_joy_center = p
		_joy_pos = p
		_update_joy()
	else:
		_look_fingers[i] = p

func _touch_move(i: int, p: Vector2) -> void:
	if i == _joy_finger:
		_joy_pos = p
		_update_joy()
	elif _look_fingers.has(i):
		GameInput.look_delta += p - _look_fingers[i]
		_look_fingers[i] = p

func _touch_up(i: int) -> void:
	if i == _joy_finger:
		_joy_finger = -1
		GameInput.touch_move = Vector2.ZERO
		_layout()
	_look_fingers.erase(i)
	if _button_fingers.has(i):
		_button_fingers.erase(i)
		queue_redraw()

func _press(name: String) -> void:
	match name:
		"jump": GameInput.jump_requested = true
		"run": GameInput.run_toggle = not GameInput.run_toggle
		"wave": GameInput.wave_requested = true
		"dance": GameInput.dance_requested = true

func _update_joy() -> void:
	var d := _joy_pos - _joy_center
	if d.length() > JOY_RADIUS:
		d = d.normalized() * JOY_RADIUS
		_joy_pos = _joy_center + d
	var v := d / JOY_RADIUS
	if v.length() < 0.12:
		v = Vector2.ZERO
	GameInput.touch_move = Vector2(v.x, -v.y)
	queue_redraw()

func _draw() -> void:
	draw_circle(_joy_center, JOY_RADIUS, Color(1, 1, 1, 0.16))
	draw_arc(_joy_center, JOY_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.45), 3.0, true)
	draw_circle(_joy_pos, KNOB_RADIUS, Color(1, 1, 1, 0.55))
	var font := ThemeDB.fallback_font
	for name in _buttons:
		var b: Dictionary = _buttons[name]
		var active: bool = name in _button_fingers.values() or (name == "run" and GameInput.run_toggle)
		var col := Color(1.0, 0.78, 0.25, 0.75) if active else Color(1, 1, 1, 0.22)
		draw_circle(b.pos, b.r, col)
		draw_arc(b.pos, b.r, 0, TAU, 40, Color(1, 1, 1, 0.6), 3.0, true)
		var fs := 22 if b.r > 60 else 18
		var w := font.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, b.pos + Vector2(-w * 0.5, fs * 0.35), b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.1, 0.15, 0.9))
