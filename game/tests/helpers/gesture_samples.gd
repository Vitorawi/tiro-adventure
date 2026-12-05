extends RefCounted
## Traços de exemplo (px, y para baixo) de cada gesto dos truques, para os testes e as capturas. Uso: `load(...).call("strokes", "up")`.


static func strokes(gesture: String, center: Vector2 = Vector2.ZERO) -> Array:
	var out: Array = []
	match gesture:
		"up":
			out.append(_line(Vector2(0, 60), Vector2(0, -60), 10))
		"down":
			out.append(_line(Vector2(0, -60), Vector2(0, 60), 10))
		"hook":
			var pts := _line(Vector2(-30, -60), Vector2(-30, 20), 8)
			pts.append(Vector2(-25, 40))
			pts.append(Vector2(-5, 52))
			pts.append(Vector2(20, 54))
			pts.append(Vector2(45, 48))
			pts.append(Vector2(62, 40))
			out.append(pts)
		"cw", "ccw":
			var circle := PackedVector2Array()
			var a := -2.3
			while a <= 3.2:
				circle.append(Vector2(cos(a) * (1.0 if gesture == "cw" else -1.0), sin(a)) * 50.0)
				a += 0.3
			out.append(circle)
		"double_up":
			out.append(_line(Vector2(-20, 40), Vector2(-20, -20), 6))
			out.append(_line(Vector2(20, 40), Vector2(20, -20), 6))
		"zigzag":
			var pts := PackedVector2Array()
			var corners := [Vector2(-80, 30), Vector2(-40, -30), Vector2(0, 30), Vector2(40, -30), Vector2(80, 30)]
			for i in range(corners.size() - 1):
				pts.append_array(_line(corners[i], corners[i + 1], 6))
			out.append(pts)
	for stroke: PackedVector2Array in out:
		for i in stroke.size():
			stroke[i] += center
	return out


static func _line(from: Vector2, to: Vector2, count: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in count + 1:
		pts.append(from.lerp(to, float(i) / float(count)))
	return pts
