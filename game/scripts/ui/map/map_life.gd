class_name MapLife
extends Node2D
## O que se mexe em cada lugar do mapa: fumaça, moinho, fonte, pétalas e quedas d'água. O ponto zero é o pé do desenho.

const PETALS: Array[Vector2] = [Vector2(1100, 190), Vector2(1200, 210), Vector2(1400, 240), Vector2(1470, 235), Vector2(1150, 170)]

var id := ""
var time := 0.0
var touched := -9.0  # instante do último toque no lugar


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	match id:
		"house":
			_smoke(614, 58, 0.1, 1.0)
			_smoke(205, 308, 0.5, 0.6)
		"farm":
			_smoke(722, 64, 0.4, 0.85)
			var spin := time * 0.85 + 5.0 * MapArt.leave(MapArt.part(time - touched, 0.0, 1.4))
			draw_set_transform(MapArt.spot(id, 888, 229), spin)
			draw_texture_rect(MapArt.tex("rotor"), Rect2(-29.0, -28.4, 58.0, 56.8), false)
			draw_set_transform(Vector2.ZERO)
		"park":
			_fountain(MapArt.spot(id, 1268, 288))
			for i in PETALS.size():
				var u := fposmod(time * 0.19 + i * 0.23, 1.0)
				draw_circle(MapArt.spot(id, PETALS[i].x, PETALS[i].y) + Vector2(sin(u * 9.0 + i) * 5.0, u * 46.0), 1.7,
					Color(1.0, 0.82, 0.235, sin(PI * u)), true, -1.0, true)
		"nature":
			_fall(280, 662, 272, 738, 9.0, 9)
			_fall(412, 690, 406, 742, 4.0, 4)
		"village":
			_smoke(628, 636, 0.25, 0.8)
			_smoke(921, 604, 0.6, 0.75)
			_smoke(977, 712, 0.9, 0.7)


func _smoke(x: float, y: float, k: float, grow: float) -> void:
	var from := MapArt.spot(id, x, y)
	for i in 3:
		var u := fposmod(time * 0.3 + i / 3.0 + k, 1.0)
		var wide := lerpf(5.0, 17.0, u) * grow
		var at := from + Vector2(sin(u * 5.0 + k * 9.0) * 3.0 * u + 7.0 * u, -25.0 * u * grow - 0.35 * wide)
		MapArt.stamp(self, "nuvem_%d" % (5 + (i + int(k * 10.0)) % 3), at, wide, Color(1, 1, 1, sin(PI * u) * 0.85))


func _fountain(at: Vector2) -> void:
	for i in 16:
		var u := fposmod(time * 1.15 + i / 16.0, 1.0)
		var drop := at + Vector2(cos(i / 16.0 * 5.0 * TAU) * 11.0 * u, -26.0 * u * (1.0 - u) * 1.5 + 14.0 * u)
		draw_circle(drop, 1.25, Color(0.75, 0.918, 1.0, 1.0 - u * 0.4) if i % 2 == 0 else Color(1, 1, 1, 1.0 - u * 0.4), true, -1.0, true)


func _fall(x0: float, y0: float, x1: float, y1: float, wide: float, count: int) -> void:
	var from := MapArt.spot(id, x0, y0)
	var to := MapArt.spot(id, x1, y1)
	for i in count:
		var u := fposmod(time * 1.25 + MapArt.seeded(i + x0), 1.0)
		var at := from.lerp(to, u) + Vector2((MapArt.seeded(i + x0 + 40.0) - 0.5) * wide, 0.0)
		draw_line(at, at + Vector2(-0.3, 4.5), Color(1, 1, 1, sin(PI * u) * 0.8), 0.9, true)
	for i in 5:
		var u := fposmod(time * 0.9 + i * 0.2, 1.0)
		draw_circle(to + Vector2((i - 2.0) * wide * 0.28, 1.5 - sin(PI * u) * 1.8), 1.0 + sin(PI * u) * 0.8, Color(1, 1, 1, 0.75 * sin(PI * u)), true, -1.0, true)
