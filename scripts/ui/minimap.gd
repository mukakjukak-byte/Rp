class_name Minimap
extends Control
## Радар как в CRMP: круглая карта в углу, крутится вместе с камерой, в центре стрелка игрока,
## на краю — буква «С» (север) и метки мест. Нажатие на радар (или клавиша M) — карта во весь экран
## с подписями районов; нажатие по карте — закрыть.
## Картинка мира — assets/map/map.png (tools/bake_map.gd), границы — BOUNDS (те же, что в инструменте).

const MAP := preload("res://assets/map/map.png")
const BOUNDS := Rect2(-140.0, -130.0, 1150.0, 575.0)   # x0, z0, ширина, высота в метрах
const RADAR_R := 92.0        # радиус радара на экране, px
const RANGE_FOOT := 85.0     # сколько метров до края радара пешком
const RANGE_CAR := 150.0     # и за рулём
const WATER := Color(0.06, 0.6, 0.86)
const GRASS := Color(0.51, 0.73, 0.36)   # поле за краем картинки карты
const INK := Color(0.08, 0.06, 0.12)

static var radar_rect := Rect2()   # чтобы касание радара не крутило камеру и не включало джойстик
static var open := false           # полная карта открыта (касания по экрану — только ей)

var player: Player
var rig: CameraRig
var hq_pos := Vector3(1e9, 0, 0)   # интерьер ОПГ: пока игрок внутри, радар показывает дверь базы
var hq_door := Vector3.ZERO
# метки: [позиция, цвет, буква, подпись]
var blips: Array = []
var labels: Array = []             # районы: [центр, название, радиус, (где писать на большой карте)]

var _radar: TextureRect
var _mat: ShaderMaterial
var _range := RANGE_FOOT
var _center := Vector2.ZERO
var _touch_t := -1.0
var _font: Font

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_radar = TextureRect.new()
	_radar.texture = MAP
	_radar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_radar.stretch_mode = TextureRect.STRETCH_SCALE
	_radar.custom_minimum_size = Vector2(RADAR_R, RADAR_R) * 2.0
	_radar.size = Vector2(RADAR_R, RADAR_R) * 2.0
	_radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radar.show_behind_parent = true   # стрелка, метки и обод — поверх карты
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform vec2 center_uv;
uniform vec2 span;         // половина окна радара в долях карты (x, z)
uniform float yaw;
uniform vec4 water : source_color;
uniform vec4 grass : source_color;
uniform float shore_u;     // берег материка (доля карты по x): за краем карты — поле или море
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float cs = cos(yaw), sn = sin(yaw);
	vec2 d = vec2(p.x * cs + p.y * sn, -p.x * sn + p.y * cs);   // экран -> мир (верх экрана = взгляд камеры)
	vec2 uv = center_uv + d * span;
	vec3 c = texture(TEXTURE, uv).rgb;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		float n = fract(sin(dot(floor(uv * 300.0), vec2(12.9898, 78.233))) * 43758.5453);
		c = uv.x < shore_u ? grass.rgb * (0.94 + 0.08 * n) : water.rgb;
	}
	c = mix(c, c * 0.72, smoothstep(0.55, 1.0, r));             // к краю темнее — объём «линзы»
	COLOR = vec4(c, 1.0 - smoothstep(0.985, 1.0, r));
}
"""
	_mat.shader = sh
	_mat.set_shader_parameter("water", WATER)
	_mat.set_shader_parameter("grass", GRASS)
	_mat.set_shader_parameter("shore_u", (336.0 - BOUNDS.position.x) / BOUNDS.size.x)
	_radar.material = _mat
	add_child(_radar)
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	var inset := TouchControls.safe_insets(get_viewport())
	_center = Vector2(28 + inset.x + RADAR_R, 84 + RADAR_R)
	_radar.position = _center - Vector2(RADAR_R, RADAR_R)
	radar_rect = Rect2(_center - Vector2(RADAR_R, RADAR_R), Vector2(RADAR_R, RADAR_R) * 2.0).grow(10.0)

## Где игрок на карте (внутри базы ОПГ — у её двери).
func _world_pos() -> Vector3:
	if player == null:
		return Vector3.ZERO
	var p := player.global_position
	if p.distance_to(hq_pos) < 150.0:
		return hq_door
	return p

func _uv(p: Vector3) -> Vector2:
	return Vector2((p.x - BOUNDS.position.x) / BOUNDS.size.x, (p.z - BOUNDS.position.y) / BOUNDS.size.y)

## Куда смотрит игрок (или машина) — мировое направление по XZ.
func _facing() -> Vector2:
	if player == null:
		return Vector2(0, -1)
	if player.car:
		var z := player.car.global_transform.basis.z
		return Vector2(z.x, z.z).normalized()
	var y := player.model.rotation.y if player.model else 0.0
	return Vector2(-sin(y), -cos(y))

func _process(delta: float) -> void:
	if player == null:
		return
	var goal := RANGE_CAR if player.car else RANGE_FOOT
	_range = lerpf(_range, goal, 1.0 - exp(-2.0 * delta))
	var yaw := rig.yaw if rig else 0.0
	_mat.set_shader_parameter("center_uv", _uv(_world_pos()))
	_mat.set_shader_parameter("span", Vector2(_range / BOUNDS.size.x, _range / BOUNDS.size.y))
	_mat.set_shader_parameter("yaw", yaw)
	if _touch_t >= 0.0:
		_touch_t += delta
	queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == KEY_M:
		_toggle()

func _input(event: InputEvent) -> void:
	var p := Vector2(-1, -1)
	var pressed := false
	if event is InputEventScreenTouch:
		p = event.position
		pressed = event.pressed
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		p = event.position
		pressed = event.pressed
	else:
		return
	if open:
		if not pressed:
			_toggle()
		get_viewport().set_input_as_handled()
		return
	if radar_rect.has_point(p):
		if pressed:
			_touch_t = 0.0
		elif _touch_t >= 0.0 and _touch_t < 0.6:
			_toggle()
		if not pressed:
			_touch_t = -1.0
		get_viewport().set_input_as_handled()

func _toggle() -> void:
	open = not open
	_radar.visible = not open
	if open:
		GameInput.touch_move = Vector2.ZERO
	queue_redraw()

# ---------------------------------------------------------------- рисование
func _draw() -> void:
	if player == null:
		return
	if open:
		_draw_big()
		return
	var c := _center
	var R := RADAR_R
	var yaw := rig.yaw if rig else 0.0
	var right := Vector2(cos(yaw), -sin(yaw))
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	# обод: тень, тёмная окантовка, светлое кольцо
	draw_circle(c + Vector2(0, 4), R + 7, Color(0, 0, 0, 0.28))
	draw_arc(c, R + 3.5, 0, TAU, 64, INK, 7.0, true)
	draw_arc(c, R + 0.5, 0, TAU, 64, Color(1, 1, 1, 0.9), 2.5, true)
	var scale := R / _range
	var me := _world_pos()
	var to_screen := func(w: Vector3) -> Vector2:
		var rel := Vector2(w.x - me.x, w.z - me.z)
		return Vector2(rel.dot(right), -rel.dot(fwd)) * scale
	# метки мест: за краем — прижаты к ободу
	for b: Array in blips:
		var s: Vector2 = to_screen.call(b[0])
		var edge := s.length() > R - 9.0
		if edge:
			s = s.normalized() * (R - 9.0)
		_blip(c + s, b[1], b[2], 0.8 if edge else 1.0)
	# север
	var n: Vector2 = to_screen.call(me + Vector3(0, 0, -1)).normalized() * (R + 3.5)
	draw_circle(c + n, 11.0, INK)
	draw_circle(c + n, 9.0, Color(0.92, 0.24, 0.22))
	_text(c + n, "С", 13, Color.WHITE)
	# игрок: стрелка по направлению взгляда
	var f := _facing()
	var a := Vector2(f.dot(right), -f.dot(fwd)).normalized()
	_arrow(c, a, 11.0)
	# подпись под радаром: район
	_text(c + Vector2(0, R + 22), _zone_name(me), 15, Color.WHITE, true)

func _arrow(p: Vector2, d: Vector2, s: float) -> void:
	var side := Vector2(-d.y, d.x)
	var pts := PackedVector2Array([p + d * s * 1.25, p - d * s * 0.8 + side * s * 0.95, p - d * s * 0.35, p - d * s * 0.8 - side * s * 0.95])
	var big := PackedVector2Array()
	for q in pts:
		big.append(p + (q - p) * 1.35)
	draw_colored_polygon(big, INK)
	draw_colored_polygon(pts, Color(1.0, 0.95, 0.85))

func _blip(p: Vector2, col: Color, letter: String, k := 1.0) -> void:
	draw_circle(p, 10.5 * k, INK)
	draw_circle(p, 8.5 * k, col)
	if letter != "":
		_text(p, letter, int(12 * k), Color.WHITE)

func _text(p: Vector2, s: String, size: int, col: Color, outline := false) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var pos := p + Vector2(-w.x * 0.5, w.y * 0.32)
	if outline:
		draw_string_outline(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.85))
	draw_string(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _zone_name(p: Vector3) -> String:
	if player and player.global_position.distance_to(hq_pos) < 150.0:
		return "База ОПГ «Северные»"
	var best := ""
	var bd := 1e9
	for l: Array in labels:
		var d: float = Vector2(p.x, p.z).distance_to(Vector2(l[0].x, l[0].z))
		if d < bd and d < l[2]:
			bd = d
			best = l[1]
	return best

## Полная карта: вписана в экран, север вверху, подписи районов, метки и легенда.
func _draw_big() -> void:
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.03, 0.05, 0.1, 0.82))
	var margin := Vector2(40, 70)
	var avail := vs - margin * 2.0
	var k := minf(avail.x / BOUNDS.size.x, avail.y / BOUNDS.size.y)
	var size := BOUNDS.size * k
	var org := (vs - size) * 0.5 + Vector2(0, 16)
	draw_rect(Rect2(org - Vector2(6, 6), size + Vector2(12, 12)), INK)
	draw_texture_rect(MAP, Rect2(org, size), false)
	draw_rect(Rect2(org, size), Color(1, 1, 1, 0.9), false, 2.0)
	var to_map := func(w: Vector3) -> Vector2:
		return org + Vector2(w.x - BOUNDS.position.x, w.z - BOUNDS.position.y) * k
	for l: Array in labels:
		if l[2] > 1000.0:
			continue   # «окрестности» — только подпись под радаром
		var at: Vector3 = l[3] if l.size() > 3 else l[0]
		_text(to_map.call(at), l[1], 26 if l[2] > 150.0 else 19, Color.WHITE, true)
	for b: Array in blips:
		var p: Vector2 = to_map.call(b[0])
		_blip(p, b[1], b[2], 1.15)
		_text(p + Vector2(0, 24), b[3], 15, Color(1, 0.95, 0.7), true)
	var me: Vector2 = to_map.call(_world_pos())
	var t := Time.get_ticks_msec() * 0.004
	draw_arc(me, 16.0 + 4.0 * sin(t), 0, TAU, 32, Color(1, 1, 1, 0.7), 2.0, true)
	_arrow(me, _facing(), 12.0)
	_text(Vector2(vs.x * 0.5, 40), "КАРТА", 30, Color.WHITE, true)
	_text(Vector2(vs.x * 0.5, vs.y - 26), "Нажмите, чтобы закрыть", 17, Color(1, 1, 1, 0.8), true)
	# компас в углу карты
	var cp := org + Vector2(size.x - 34, 34)
	draw_circle(cp, 22, INK)
	draw_circle(cp, 19, Color(0.92, 0.24, 0.22))
	_text(cp, "С", 20, Color.WHITE)
