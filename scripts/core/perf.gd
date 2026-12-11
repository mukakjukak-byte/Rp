class_name Perf
## Класс устройства для настроек графики: 0 — слабый телефон, 1 — средний, 2 — ПК.
## MC_MOBILE=1 — эмуляция телефона на ПК, MC_TIER=0/1/2 — принудительный класс (замеры tools/perf_probe.gd).

## Слабые видеочипы (подстрока в названии, нижний регистр). Adreno сравнивается по номеру — см. _weak_gpu.
const WEAK_GPU := ["mali-4", "mali-t", "mali-g31", "mali-g51", "mali-g52", "mali-g57 mc1", "powervr", "ge8", "img "]

static var _tier := -1

static func mobile() -> bool:
	return OS.has_feature("mobile") or OS.get_environment("MC_MOBILE") != "" or OS.get_environment("MC_TIER") in ["0", "1"]

static func tier() -> int:
	if _tier >= 0:
		return _tier
	var env := OS.get_environment("MC_TIER")
	if env != "":
		_tier = clampi(int(env), 0, 2)
	elif not mobile():
		_tier = 2
	else:
		var ram_gb: float = OS.get_memory_info().get("physical", 0) / 1073741824.0
		var weak := _weak_gpu(RenderingServer.get_video_adapter_name()) \
			or (ram_gb > 0.5 and ram_gb < 3.6) or OS.get_processor_count() <= 4
		_tier = 0 if weak else 1
	print("Perf: класс %d, GPU «%s», ядер %d" % [_tier, RenderingServer.get_video_adapter_name(), OS.get_processor_count()])
	return _tier

static func _weak_gpu(name: String) -> bool:
	var g := name.to_lower()
	for w in WEAK_GPU:
		if g.contains(w):
			return true
	if g.contains("adreno"):
		var re := RegEx.create_from_string("(\\d{3})")
		var m := re.search(g)
		if m:
			var n := int(m.get_string(1))
			return n < 600 or (n >= 600 and n <= 613)   # Adreno 3xx-5xx и 610/612/613 — бюджетные
	return false
