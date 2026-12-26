class_name MapSea
extends Node2D
## O mar de nuvens do começo do jogo: cobre o que a história ainda não apresentou. Dá para empurrar com o dedo.

const HIDDEN: Array[String] = ["village", "nature", "park"]
const HOLD := 2.4  # quanto as nuvens ficam afastadas

var time := 0.0
var clock := 0.0
var top := 0.0
var pushed := -9.0
var push_at := Vector2.ZERO
var _ghosts: Ghosts


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ghosts = Ghosts.new()
	_ghosts.show_behind_parent = true
	add_child(_ghosts)


## Tocaram nas nuvens: elas se afastam do dedo.
func push(at: Vector2) -> void:
	push_at = at
	pushed = clock


## As nuvens cobrem este ponto da folha?
func covers(at: Vector2) -> bool:
	return visible and at.y - top > 90.0 and at.y - top < 440.0 and not (at.x > 176.0 and at.y - top > 396.0)


func _draw() -> void:
	_ghosts.position.y = top
	MapArt.glow(self, Vector2(180.0, top + 285.0), Vector2(330, 250), Color(0.98, 0.95, 0.97, 0.5))
	var push_time := clock - pushed
	var open := MapArt.leave(MapArt.part(push_time, 0.0, 0.4)) * (1.0 - MapArt.travel(MapArt.part(push_time, HOLD - 0.8, HOLD))) if push_time < HOLD else 0.0
	for i in 36:
		var row := i / 4
		var at := Vector2(-10.0 + (i % 4) * 122.0 + (58.0 if row % 2 == 1 else 0.0) + (MapArt.seeded(i) - 0.5) * 26.0,
			196.0 - 58.0 + row * 29.0 + (MapArt.seeded(i + 50.0) - 0.5) * 14.0)
		if (at.x > 170.0 and at.y > 372.0) or at.y > 440.0:
			continue
		at.y += top
		if open > 0.0:
			var away := at - push_at
			at += away.normalized() * maxf(0.0, 120.0 - away.length()) * 0.75 * open
		var phase := MapArt.seeded(i + 21.0) * 6.0
		at += Vector2(sin(time * 0.5 + phase) * 6.0, cos(time * 0.6 + phase) * 2.5)
		MapArt.stamp(self, "nuvem_%d" % int(MapArt.seeded(i + 7.0) * 5.0), at, 132.0 + MapArt.seeded(i + 90.0) * 50.0, Color(1, 1, 1, 0.97))
	if push_time < HOLD and push_time >= 0.0:
		var grow := MapArt.spring(MapArt.part(push_time, 0.05, 0.4)) * (1.0 - MapArt.part(push_time, HOLD - 0.25, HOLD))
		var middle := Vector2(clampf(push_at.x, 100.0, 260.0), clampf(push_at.y, top + 170.0, top + 400.0))
		draw_set_transform(middle, 0.0, Vector2.ONE * maxf(grow, 0.001))
		MapArt.stretch(self, "balao", Rect2(-94.0, -33.0, 188.0, 66.0), 72.0)
		MapArt.write(self, "Continue a história", Vector2(0.0, -10.5), 16)
		MapArt.write(self, "para chegar lá", Vector2(0.0, 9.5), 16)
		draw_set_transform(Vector2.ZERO)


## Os lugares que ainda são só sombra lá embaixo.
class Ghosts extends Node2D:
	func _ready() -> void:
		var paint := ShaderMaterial.new()
		paint.shader = load("res://assets/shaders/map_pale.gdshader")
		paint.set_shader_parameter("pale", 1.0)
		material = paint
		modulate.a = 0.8

	func _draw() -> void:
		for id: String in HIDDEN:
			var box := MapArt.size_of(id)
			draw_texture_rect(MapArt.tex("lugar_" + id), Rect2(MapArt.base(id) - Vector2(box.x / 2.0, box.y + (14.0 if id == "village" else 0.0)), box), false)
