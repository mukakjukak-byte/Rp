extends SceneTree
## Разбор цветов здания: для каждого цвета (текстура в центре треугольника или цвет материала)
## площадь вертикальных/горизонтальных граней и высоты. Нужен для правил перекраски (bake_city.gd).
func _init(): process_frame.connect(_go, CONNECT_ONE_SHOT)
var _img := {}
func _go():
	for k in OS.get_cmdline_user_args()[0].split(","):
		var b: Node3D = load("res://assets/parts/%s.tscn" % k).instantiate()
		root.add_child(b)
		var stat := {}
		for m in b.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var xf := mi.global_transform
			for s in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(s)
				var mat := mi.get_active_material(s) as BaseMaterial3D
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var uv = arr[Mesh.ARRAY_TEX_UV]
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				if idx.is_empty(): idx = PackedInt32Array(range(v.size()))
				for t in idx.size() / 3:
					var a := xf * v[idx[t*3]]; var bb := xf * v[idx[t*3+1]]; var c := xf * v[idx[t*3+2]]
					var cr := (bb - a).cross(c - a); var area := cr.length() * 0.5
					if area < 1e-6: continue
					var n := cr.normalized()
					var col := mat.albedo_color if mat else Color.WHITE
					if mat and mat.albedo_texture and uv != null and not uv.is_empty():
						var q: Vector2 = (uv[idx[t*3]] + uv[idx[t*3+1]] + uv[idx[t*3+2]]) / 3.0
						var im: Image = _img_of(mat.albedo_texture)
						col = im.get_pixel(clampi(int(fposmod(q.x, 1.0) * im.get_width()), 0, im.get_width() - 1), clampi(int(fposmod(q.y, 1.0) * im.get_height()), 0, im.get_height() - 1)) * col
					var key := col.to_html(false).substr(0, 6)
					key = "%x%x%x" % [int(col.r * 15.99), int(col.g * 15.99), int(col.b * 15.99)]
					if not stat.has(key): stat[key] = [0.0, 0.0, INF, -INF]
					var st: Array = stat[key]
					if absf(n.y) < 0.3: st[0] += area
					else: st[1] += area
					st[2] = minf(st[2], minf(a.y, minf(bb.y, c.y))); st[3] = maxf(st[3], maxf(a.y, maxf(bb.y, c.y)))
		var keys := stat.keys()
		keys.sort_custom(func(x, y): return stat[x][0] + stat[x][1] > stat[y][0] + stat[y][1])
		var s := k + ":"
		for kk in keys.slice(0, 8):
			s += "  #%s v%.0f h%.0f y%.1f-%.1f" % [kk, stat[kk][0], stat[kk][1], stat[kk][2], stat[kk][3]]
		print(s)
		b.free()
	quit()
func _img_of(t: Texture2D) -> Image:
	if not _img.has(t):
		var im := t.get_image().duplicate()
		if im.is_compressed(): im.decompress()
		_img[t] = im
	return _img[t]
