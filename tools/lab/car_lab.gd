extends SceneTree
## Полигон машин: godot --headless --audio-driver Dummy --fixed-fps 60 -s tools/lab/car_lab.gd -- [модель] [тесты ABHCFDEG]
## Полигон для машины: ровное поле, бордюр, стена, уклон. Печатает метрики.
var car: Car
var drv := Node3D.new()
var cars := ["cars_Ferrari.tscn", "cars_Land_Rover.tscn", "cars_Ford.tscn"]

func _box(pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = size
	cs.shape = bs; b.add_child(cs)
	b.position = pos; b.rotation = rot
	root.add_child(b)

func _init():
	if OS.get_environment("LAB_TICKS") != "":
		Engine.physics_ticks_per_second = int(OS.get_environment("LAB_TICKS"))   # проверка физики на слабом телефоне
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func _spawn(f: String, pos: Vector3, yaw := 0.0) -> void:
	if car: car.queue_free()
	car = load("res://assets/vehicles/" + f).instantiate()
	root.add_child(car)
	car.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	for i in 40: await physics_frame
	car.enter(drv)

func _fwd() -> Vector3: return car.global_transform.basis.z
func _kmh() -> float: return car.linear_velocity.dot(_fwd()) * 3.6

func _run(frames: int, thr: float, st: float, hb := false) -> void:
	for i in frames:
		car.throttle = thr; car.steer_in = st; car.handbrake = hb
		await physics_frame

func _go():
	root.add_child(drv)
	_box(Vector3(0, -0.5, 0), Vector3(4000, 1, 4000))                    # поле
	_box(Vector3(0, 0.075, 600), Vector3(40, 0.15, 0.4))                 # бордюр 15 см поперёк дороги x=0
	_box(Vector3(-600, 2, 0), Vector3(1, 4, 60))                         # стена
	_box(Vector3(600, 0, 0), Vector3(60, 1, 200), Vector3(0, 0, deg_to_rad(15)))  # уклон 15° вверх по +x? 
	var only := OS.get_cmdline_user_args()
	var tests: String = only[1] if only.size() > 1 else "ABHCFDEG"
	for f in cars:
		if only.size() > 0 and not f.contains(only[0]): continue
		print("=== ", f, " mass ", 0)
		if "A" in tests:
			# A: разгон
			await _spawn(f, Vector3(0, 1, -1500))
			var t100 := -1.0
			for i in 60 * 25:
				car.throttle = 1.0; car.steer_in = 0.0
				await physics_frame
				if t100 < 0 and _kmh() >= 100: t100 = i / 60.0
			print("A разгон 0-100: %.1f c, макс за 25 c: %.0f км/ч, передача %d" % [t100, _kmh(), car.gear])
			# B: торможение с текущей скорости
			var v0 := _kmh(); var p0 := car.global_position; var tb := 0
			while _kmh() > 1.0 and tb < 60 * 15:
				car.throttle = -1.0; car.steer_in = 0.0; tb += 1
				await physics_frame
			print("B торможение с %.0f: путь %.1f м, %.1f c" % [v0, (car.global_position - p0).length(), tb / 60.0])
		if "H" in tests:
			# H: накат
			await _spawn(f, Vector3(0, 1, -1500))
			await _run(60 * 6, 1.0, 0.0)
			var v0 := _kmh()
			await _run(60 * 5, 0.0, 0.0)
			print("H накат 5 c: %.0f -> %.0f км/ч" % [v0, _kmh()])
		if "C" in tests:
			# C: поворот на 30 и 80 км/ч, полный руль
			for target in [30.0, 60.0, 90.0]:
				await _spawn(f, Vector3(-200, 1, -1200))
				for _i in 60 * 30:
					if _kmh() >= target: break
					car.throttle = 1.0; car.steer_in = 0.0
					await physics_frame
				var pts := []
				var minup := 1.0
				var maxslip := 0.0
				for i in 60 * 4:
					car.throttle = 0.35; car.steer_in = 1.0
					await physics_frame
					pts.append(car.global_position)
					minup = minf(minup, car.global_transform.basis.y.y)
					var v := car.linear_velocity
					if v.length() > 2: maxslip = maxf(maxslip, rad_to_deg(acos(clampf(v.normalized().dot(_fwd()), -1, 1))))
				# радиус по 3 точкам
				var a: Vector3 = pts[60]; var b: Vector3 = pts[120]; var c: Vector3 = pts[180]
				var ab := a.distance_to(b); var bc := b.distance_to(c); var ca := c.distance_to(a)
				var area := absf((b - a).cross(c - a).y) * 0.5
				var R := ab * bc * ca / maxf(4.0 * area, 0.001)
				print("C поворот с %.0f км/ч: радиус %.1f м, скорость в конце %.0f, мин. up %.2f, макс. занос %.0f°, отклонение по высоте %.2f" % [target, R, _kmh(), minup, maxslip, car.global_position.y])
		if "F" in tests:
			# F: ручник на 50
			await _spawn(f, Vector3(-200, 1, -1200))
			for _i in 60 * 30:
				if _kmh() >= 50: break
				car.throttle = 1.0; car.steer_in = 0.0
				await physics_frame
			var y0 := car.global_rotation.y
			var minup2 := 1.0
			for i in 60 * 2:
				car.throttle = 0.0; car.steer_in = 1.0; car.handbrake = true
				await physics_frame
				minup2 = minf(minup2, car.global_transform.basis.y.y)
			car.handbrake = false
			print("F ручник с 50: разворот %.0f°, скорость %.0f, мин. up %.2f" % [rad_to_deg(wrapf(car.global_rotation.y - y0, -PI, PI)), _kmh(), minup2])
		if "D" in tests:
			# D: бордюр 15 см на 15 и 40 км/ч
			for target in [8.0, 25.0, 50.0]:
				await _spawn(f, Vector3(0, 1, 594))
				var maxy := 0.0
				var passed := false
				var minup3 := 1.0
				for i in 60 * 6:
					car.throttle = 1.0 if _kmh() < target else 0.12; car.steer_in = 0.0
					await physics_frame
					maxy = maxf(maxy, car.linear_velocity.y)
					minup3 = minf(minup3, car.global_transform.basis.y.y)
					if car.global_position.z > 610: passed = true
				print("D бордюр 15 см на %.0f км/ч: проехал %s, вверх %.1f м/с, мин. up %.2f" % [target, passed, maxy, minup3])
		if "E" in tests:
			# E: стена на 60 км/ч
			await _spawn(f, Vector3(-555, 1, 0), -PI / 2)
			for _i in 60 * 30:
				if _kmh() >= 60: break
				car.throttle = 1.0; car.steer_in = 0.0
				await physics_frame
			var minup4 := 1.0
			var maxh := 0.0
			var reb := 0.0
			for i in 60 * 4:
				car.throttle = 1.0 if i < 30 else 0.0; car.steer_in = 0.0
				await physics_frame
				minup4 = minf(minup4, car.global_transform.basis.y.y)
				maxh = maxf(maxh, car.global_position.y)
				reb = minf(reb, _kmh())
			print("E стена на 60: отскок %.0f км/ч, мин. up %.2f, макс. высота %.2f, x %.1f, ang %s" % [reb, minup4, maxh, car.global_position.x, car.angular_velocity.snapped(Vector3(0.01,0.01,0.01))])
			# E2: задний ход от стены
			var x0 := car.global_position.x
			await _run(60 * 3, -1.0, 0.0)
			print("E2 назад от стены 3 c: сдвиг %.1f м, скорость %.0f" % [car.global_position.x - x0, _kmh()])
		if "G" in tests:
			# G: уклон 15°
			await _spawn(f, Vector3(520, 1, 0), PI / 2)
			var maxx := 0.0
			for i in 60 * 10:
				car.throttle = 1.0; car.steer_in = 0.0
				await physics_frame
				maxx = maxf(maxx, car.global_position.x)
			print("G уклон 15°: x макс %.0f (начало склона ~571), скорость %.0f, y %.1f" % [maxx, _kmh(), car.global_position.y])
	quit()
