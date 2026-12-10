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

## Отступы безопасной зоны (вырез камеры, закруглённые углы) в координатах интерфейса:
## x — слева, y — справа.
static func safe_insets(vp: Viewport) -> Vector2:
	var win := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	if win.x <= 0.0 or safe.size.x <= 0:
		return Vector2.ZERO
	var k := vp.get_visible_rect().size.x / win.x
	var left := maxf(0.0, safe.position.x) * k
	var right := maxf(0.0, win.x - float(safe.end.x)) * k
	return Vector2(minf(left, 120.0), minf(right, 120.0))

var _mode := ""
var _t := 0.0

const INK := Color(0.05, 0.05, 0.07, 0.85)

func _process(d: float) -> void:
	_t += d
	var m := "car" if GameInput.in_car else ("near" if GameInput.near_car else "foot")
	if m != _mode:
		_mode = m
		_layout()
	if _mode == "near":
		queue_redraw()        # кнопка «Сесть» мягко пульсирует

func _layout() -> void:
	var s := get_viewport_rect().size
	var inset := safe_insets(get_viewport())
	var rx := s.x - inset.y
	_joy_center = Vector2(190 + inset.x, s.y - 190)
	if _joy_finger < 0:
		_joy_pos = _joy_center
	if GameInput.in_car:
		# за рулём: справа педали (газ — под большим пальцем), выше ручник, сигнал; «Выйти» — сверху
		_buttons = {
			"gas": {"pos": Vector2(rx - 105, s.y - 150), "size": Vector2(104, 170), "label": "ГАЗ", "col": Color(0.35, 0.85, 0.45)},
			"brake": {"pos": Vector2(rx - 245, s.y - 120), "size": Vector2(112, 112), "label": "ТОРМОЗ", "col": Color(1.0, 0.38, 0.32)},
			"hand": {"pos": Vector2(rx - 105, s.y - 320), "r": 50.0, "label": "Ручник", "col": Color(1.0, 0.78, 0.25)},
			"horn": {"pos": Vector2(rx - 235, s.y - 275), "r": 44.0, "label": "Сигнал", "col": Color(0.45, 0.7, 1.0)},
			"exit": {"pos": Vector2(rx - 80, 150), "r": 44.0, "label": "Выйти", "col": Color(1, 1, 1)},
		}
		queue_redraw()
		return
	_buttons = {
		"jump": {"pos": Vector2(rx - 140, s.y - 150), "r": 72.0, "label": "Прыжок"},
		"run": {"pos": Vector2(rx - 300, s.y - 105), "r": 54.0, "label": "Бег"},
		"wave": {"pos": Vector2(rx - 120, s.y - 330), "r": 48.0, "label": "Привет"},
		"dance": {"pos": Vector2(rx - 240, s.y - 290), "r": 48.0, "label": "Танец"},
	}
	if GameInput.near_car:
		_buttons["car"] = {"pos": Vector2(rx - 385, s.y - 215), "r": 60.0, "label": "Сесть", "col": Color(0.35, 0.85, 0.45)}
	queue_redraw()

func _hit(b: Dictionary, p: Vector2) -> bool:
	if b.has("size"):
		var r := Rect2(b.pos - b.size * 0.5, b.size).grow(14.0)
		return r.has_point(p)
	return p.distance_to(b.pos) <= b.r * 1.15

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_down(event.index, event.position)
		else:
			_touch_up(event.index)
	elif event is InputEventScreenDrag:
		_touch_move(event.index, event.position)

func _touch_down(i: int, p: Vector2) -> void:
	if Minimap.open or Minimap.radar_rect.has_point(p):
		return   # касание карты/радара — не джойстик и не поворот камеры
	for name in _buttons:
		var b: Dictionary = _buttons[name]
		if _hit(b, p):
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
		match _button_fingers[i]:
			"hand": GameInput.handbrake = false
			"gas": GameInput.gas = false
			"brake": GameInput.brake_pedal = false
		_button_fingers.erase(i)
		queue_redraw()

func _press(name: String) -> void:
	match name:
		"jump": GameInput.jump_requested = true
		"run": GameInput.run_toggle = not GameInput.run_toggle
		"wave": GameInput.wave_requested = true
		"dance": GameInput.dance_requested = true
		"car", "exit": GameInput.interact_requested = true
		"hand": GameInput.handbrake = true
		"gas": GameInput.gas = true
		"brake": GameInput.brake_pedal = true
		"horn": GameInput.horn_requested = true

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
	# джойстик: тёмная подложка с обводкой, светлая «шайба»
	draw_circle(_joy_center, JOY_RADIUS, Color(0.05, 0.07, 0.12, 0.22))
	draw_arc(_joy_center, JOY_RADIUS, 0, TAU, 56, Color(1, 1, 1, 0.5), 3.0, true)
	if GameInput.in_car:   # за рулём джойстик — это руль: стрелки влево/вправо
		for sd in [-1.0, 1.0]:
			var c := _joy_center + Vector2(sd * (JOY_RADIUS - 22.0), 0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(sd * 10, 0), c + Vector2(-sd * 6, -10), c + Vector2(-sd * 6, 10)]), Color(1, 1, 1, 0.55))
	draw_circle(_joy_pos + Vector2(0, 3), KNOB_RADIUS, Color(0, 0, 0, 0.2))
	draw_circle(_joy_pos, KNOB_RADIUS, Color(1, 1, 1, 0.6))
	draw_arc(_joy_pos, KNOB_RADIUS, 0, TAU, 40, INK, 3.0, true)
	var font := ThemeDB.fallback_font
	var held := _button_fingers.values()
	for name in _buttons:
		var b: Dictionary = _buttons[name]
		var active: bool = name in held or (name == "run" and GameInput.run_toggle)
		var base: Color = b.get("col", Color(1, 1, 1))
		var fill := Color(base, 0.88) if active else Color(base.darkened(0.15), 0.42)
		var pos: Vector2 = b.pos
		var press := 3.0 if active else 0.0           # нажатая кнопка «проседает»
		var pulse := 1.0
		if name == "car":
			pulse = 1.0 + 0.06 * sin(_t * 5.0)
		var fs := 22
		if b.has("size"):
			var sz: Vector2 = b.size
			var r := Rect2(pos - sz * 0.5 + Vector2(0, press), sz)
			_round_rect(Rect2(r.position + Vector2(0, 5 - press), r.size), 22.0, Color(0, 0, 0, 0.22))
			var sb := StyleBoxFlat.new()
			sb.bg_color = fill
			sb.set_corner_radius_all(24)
			sb.set_border_width_all(3)
			sb.border_color = INK
			sb.anti_aliasing = true
			draw_style_box(sb, r.grow(3.0))
			# рифлёные полоски педали
			for k in 4:
				var y := r.position.y + r.size.y * (0.18 + 0.13 * k)
				draw_line(Vector2(r.position.x + 18, y), Vector2(r.end.x - 18, y), Color(0, 0, 0, 0.18), 4.0, true)
			fs = 20 if name == "gas" else 17
			pos += Vector2(0, r.size.y * 0.32 + press)
		else:
			var rr: float = b.r * pulse
			pos += Vector2(0, press)
			draw_circle(pos + Vector2(0, 5 - press), rr, Color(0, 0, 0, 0.22))
			draw_circle(pos, rr, fill)
			draw_arc(pos, rr + 1.5, 0, TAU, 48, INK, 3.0, true)
			draw_arc(pos + Vector2(0, -rr * 0.25), rr * 0.7, PI * 1.15, PI * 1.85, 16, Color(1, 1, 1, 0.35), 3.0, true)
			fs = 22 if rr > 60 else 18
		var w := font.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tp := pos + Vector2(-w * 0.5, fs * 0.35)
		draw_string_outline(font, tp, b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, INK)
		draw_string(font, tp, b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

func _round_rect(r: Rect2, rad: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	draw_style_box(sb, r)
