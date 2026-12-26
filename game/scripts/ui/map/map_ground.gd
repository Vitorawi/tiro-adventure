class_name MapGround
extends Node2D
## A paisagem do mapa: terreno, sol, brilhos do rio, sombras das nuvens, passarinhos e nuvens do céu.

const SKIP: Array[Vector2] = [Vector2(542, 658), Vector2(512, 903), Vector2(466, 1160), Vector2(545, 1480)]  # debaixo das pontes

var time := 0.0
var view := Rect2(0, 0, 360, 780)  # o que a tela mostra, na medida da folha
var top := 0.0                     # onde a paisagem começa (tela alta ou arrasto)
var _river: MapArt.Trail


func _ready() -> void:
	_river = MapArt.river()
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var land := MapArt.tex("terreno")
	var k := land.get_width() / MapArt.GROUND.x
	draw_texture_rect_region(land, view, Rect2((view.position - Vector2(0.0, top)) * k, view.size * k))
	_sun(Vector2(48.0, 50.0 + top * 0.7))
	_shine()
	for i in 2:
		var u := fposmod(time * 0.016 + i * 0.5, 1.0)
		MapArt.glow(self, Vector2(-120.0 + u * 600.0, top + 250.0 + i * 270.0), Vector2(105, 34), Color(0.16, 0.24, 0.12, 0.17))
	for i in 3:
		_bird(i)
	for i in 3:
		var u := fposmod(time * (0.007 + i * 0.002) + 0.13 + i * 0.37, 1.0)
		MapArt.stamp(self, "nuvem_%d" % (i * 2), Vector2(-90.0 + u * 540.0, top * 0.7 + 58.0 + i * 13.0), 62.0 + i * 16.0, Color(1, 1, 1, 0.82))


func _sun(at: Vector2) -> void:
	var grow := 1.0 + 0.06 * sin(time * 0.9)
	MapArt.glow(self, at, Vector2.ONE * 92.0 * grow, Color(1.0, 0.81, 0.47, 0.5))
	MapArt.glow(self, at, Vector2.ONE * 50.0 * grow, Color(1.0, 0.93, 0.67, 0.6))


func _shine() -> void:
	for i in 30:
		var u := fposmod(time * 0.035 + MapArt.seeded(i), 1.0)
		var at := _river.at(u * _river.total)
		var ahead := _river.at(u * _river.total + 5.0)
		var way := (ahead - at).normalized() if ahead.distance_to(at) > 0.1 else Vector2.RIGHT
		at += way.orthogonal() * (MapArt.seeded(i + 30) - 0.5) * 15.0
		var light := pow(maxf(0.0, sin(time * 2.1 + i * 2.4)), 2.0) * 0.85
		if light < 0.03 or _under_bridge(at):
			continue
		at.y += top
		draw_line(at - way * 2.5, at + way * 2.5, Color(0.913, 0.984, 1.0, light), 1.1, true)


func _under_bridge(at: Vector2) -> bool:
	for bridge: Vector2 in SKIP:
		if at.distance_to(bridge * MapArt.UNIT) < 23.0:
			return true
	return false


func _bird(i: int) -> void:
	var u := fposmod(time * 0.04, 1.0)
	var at := Vector2(-30.0 + u * 440.0 - i * 13.0, top + 104.0 - u * 34.0 + absf(i - 1.0) * 7.0)
	var wing := sin(time * 9.0 + i * 1.3) * 3.0
	draw_polyline(PackedVector2Array([at + Vector2(-5.0, -wing), at + Vector2(-2.4, -1.4 - wing * 0.3), at,
		at + Vector2(2.4, -1.4 - wing * 0.3), at + Vector2(5.0, -wing)]), Color("5b3b52"), 1.3, true)
