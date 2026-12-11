class_name Speedometer
extends Control
## Мультяшный спидометр (в стиле игры: толстая чёрная обводка, яркие цвета).
## Шкала 0-220 км/ч, стрелка с пружинкой, дуга оборотов (зелёная -> жёлтая -> красная),
## крупная цифра скорости и передача. Появляется, когда садимся в машину.

const R := 88.0
const MAX_KMH := 220.0
const A0 := deg_to_rad(140.0)      # начало шкалы (слева внизу)
const SWEEP := deg_to_rad(260.0)
const INK := Color(0.05, 0.05, 0.07)

var car: Car
var _shown := 0.0
var _needle := 0.0
var _needle_v := 0.0
var _rpm := 0.0
var _font: Font

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	var want := 1.0 if car != null else 0.0
	_shown = move_toward(_shown, want, delta * 4.0)
	if car:
		# стрелка — на пружинке: чуть перелетает и дрожит, как настоящая
		var target := clampf(car.speed_kmh / MAX_KMH, 0.0, 1.0)
		_needle_v += (target - _needle) * 120.0 * delta
		_needle_v *= exp(-14.0 * delta)
		_needle += _needle_v * delta
		_rpm = lerpf(_rpm, car.rpm, minf(1.0, 10.0 * delta))
	visible = _shown > 0.01
	queue_redraw()

func _ang(t: float) -> float:
	return A0 + SWEEP * t

func _draw() -> void:
	if _shown <= 0.01:
		return
	var vs := get_viewport_rect().size
	var e := ease(_shown, -2.0)
	var c := Vector2(vs.x * 0.5, vs.y - R - 22.0 + (1.0 - e) * 240.0)   # выезжает снизу
	# корпус: тень, чёрная обводка, тёмно-синий циферблат
	draw_circle(c + Vector2(0, 7), R + 12, Color(0, 0, 0, 0.25))
	draw_circle(c, R + 12, INK)
	draw_circle(c, R + 6, Color(0.98, 0.83, 0.28))           # жёлтый ободок
	draw_circle(c, R, Color(0.11, 0.15, 0.30))
	draw_circle(c + Vector2(0, -R * 0.35), R * 0.62, Color(0.15, 0.20, 0.38))   # блик стекла
	# дуга оборотов внутри шкалы
	var rk := clampf((_rpm - Car.IDLE_RPM) / (Car.RED_RPM - Car.IDLE_RPM), 0.0, 1.0)
	draw_arc(c, R - 14, _ang(0.0), _ang(1.0), 64, Color(1, 1, 1, 0.08), 9.0, true)
	var segs := 28
	for i in segs:
		var t0 := float(i) / segs
		if t0 > rk: break
		var t1 := minf(float(i + 1) / segs, rk)
		var col := Color(0.35, 0.9, 0.45).lerp(Color(1.0, 0.85, 0.2), clampf(t0 * 1.6, 0, 1))
		if t0 > 0.8: col = Color(1.0, 0.3, 0.25)
		draw_arc(c, R - 14, _ang(t0), _ang(t1), 6, col, 9.0, true)
	# красная зона скорости
	# красная зона — от максимальной скорости этой машины
	var red_from := (car.vmax * 3.6 * 0.92 if car else 180.0) / MAX_KMH
	draw_arc(c, R - 3, _ang(minf(red_from, 0.98)), _ang(1.0), 24, Color(0.95, 0.25, 0.22), 6.0, true)
	# риски и цифры
	for k in range(0, 221, 10):
		var t := k / MAX_KMH
		var a := _ang(t)
		var dir := Vector2(cos(a), sin(a))
		var major := k % 40 == 0
		draw_line(c + dir * (R - (24.0 if major else 30.0)) , c + dir * (R - 34.0 if not major else R - 40.0), Color(1, 1, 1, 0.9 if major else 0.5), 3.0 if major else 2.0, true)
		if major:
			var txt := str(k)
			var fs := 13
			var w := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var p := c + dir * (R - 50.0) + Vector2(-w * 0.5, fs * 0.35)
			draw_string_outline(_font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, INK)
			draw_string(_font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	# стрелка: оранжевая с чёрной обводкой
	var na := _ang(clampf(_needle, -0.02, 1.03))
	var nd := Vector2(cos(na), sin(na))
	var nn := Vector2(-nd.y, nd.x)
	var tip := c + nd * (R - 20.0)
	var base_l := c - nd * 14.0 + nn * 7.0
	var base_r := c - nd * 14.0 - nn * 7.0
	draw_colored_polygon(PackedVector2Array([tip + nd * 3.0, base_l + nn * 3.0 - nd * 3.0, base_r - nn * 3.0 - nd * 3.0]), INK)
	draw_colored_polygon(PackedVector2Array([tip, base_l, base_r]), Color(1.0, 0.45, 0.15))
	draw_circle(c, 13, INK)
	draw_circle(c, 9, Color(0.98, 0.83, 0.28))
	# цифровая скорость и передача
	var sp := str(int(round(car.speed_kmh))) if car else "0"
	var fs2 := 34
	var w2 := _font.get_string_size(sp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
	var p2 := c + Vector2(-w2 * 0.5, R * 0.62)
	draw_string_outline(_font, p2, sp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, 8, INK)
	draw_string(_font, p2, sp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color.WHITE)
	var unit := "км/ч"
	var w3 := _font.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string(_font, c + Vector2(-w3 * 0.5, R * 0.62 + 18), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.7))
	# передача — плашка справа
	var g := "N"
	if car:
		g = "R" if car.gear < 0 else (str(car.gear) if car.speed_kmh > 1.0 or absf(car.throttle) > 0.05 else "N")
	var gp := c + Vector2(R + 34, 18)
	draw_circle(gp, 27, INK)
	draw_circle(gp, 22, Color(1.0, 0.3, 0.25) if g == "R" else Color(0.98, 0.83, 0.28))
	var w4 := _font.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	draw_string(_font, gp + Vector2(-w4 * 0.5, 9), g, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
	if car and car.handbrake:
		var hp := c + Vector2(-R - 34, 18)
		draw_circle(hp, 27, INK)
		draw_circle(hp, 22, Color(1.0, 0.3, 0.25))
		var w5 := _font.get_string_size("P", HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		draw_string(_font, hp + Vector2(-w5 * 0.5, 9), "P", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
