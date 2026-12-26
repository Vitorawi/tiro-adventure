class_name MapTop
extends Node2D
## O que passa por cima dos lugares: o Tirinho andando na estrada, a poeira, as borboletas e a festa de um lugar que abre.

const DOG := 49.0
const BUTTERFLIES: Array[Vector3] = [Vector3(185, 545, 0.0), Vector3(150, 300, 2.2)]

var clock := 0.0
var time := 0.0
var top := 0.0
var places_open := 1
var dog_at := Vector2.ZERO
var dog_left := false
var walking := false
var walked := 0.0
var born := 1.0
var _dust: Array[Vector3] = []     # x, y, nascimento
var _sparks: Array[Dictionary] = []
var _last_dust := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func puff(at: Vector2) -> void:
	if clock - _last_dust > 0.07:
		_last_dust = clock
		_dust.append(Vector3(at.x, at.y, clock))


## Brilhos que saem do lugar que acabou de abrir.
func party(at: Vector2) -> void:
	for i in 26:
		var way := randf() * TAU
		_sparks.append({"at": at, "way": Vector2(cos(way), sin(way)) * randf_range(60.0, 155.0) + Vector2(0, -60), "t": clock,
			"life": randf_range(0.7, 1.4), "kind": i % 3, "size": randf_range(3.0, 6.0)})


func _draw() -> void:
	_dust = _dust.filter(func(speck: Vector3) -> bool: return clock - speck.z < 0.45)
	for speck: Vector3 in _dust:
		var u := (clock - speck.z) / 0.45
		MapArt.stamp(self, "nuvem_6", Vector2(speck.x, speck.y + top - u * 5.0), 8.0 + u * 10.0, Color(1.0, 0.95, 0.86, 0.7 * (1.0 - u)))
	_dog()
	for i in BUTTERFLIES.size():
		if i == 0 or places_open >= 3:
			_butterfly(BUTTERFLIES[i], i)
	_sparks = _sparks.filter(func(spark: Dictionary) -> bool: return clock - float(spark.t) < float(spark.life))
	for spark: Dictionary in _sparks:
		var age: float = clock - float(spark.t)
		var at: Vector2 = spark.at + spark.way * age + Vector2(0.0, 120.0 * age * age + top)
		var fade := 1.0 - age / float(spark.life)
		if int(spark.kind) == 0:
			_star(at, float(spark.size) * 1.3, Color(1.0, 0.82, 0.235, fade))
		else:
			MapArt.glow(self, at, Vector2.ONE * float(spark.size) * (1.6 if int(spark.kind) == 1 else 1.1), Color(1.0, 0.97, 0.8, fade))


func _dog() -> void:
	if born <= 0.0:
		return
	var frame := 3 + int(walked / 6.4) % 6 if walking else 2
	if not walking and fposmod(time, 5.2) > 3.7:
		frame = int(time * 7.0) % 2
	var at := dog_at + Vector2(0.0, top + 3.0)
	MapArt.shadow(self, at + Vector2(0.0, -2.0), Vector2(17, 6), 0.34)
	var art := MapArt.tex("tirinho_%d" % frame)
	var box := Vector2(DOG, DOG * art.get_height() / art.get_width())
	draw_set_transform(at, 0.0, Vector2((-1.0 if dog_left else 1.0) * born, born * (1.0 if walking else 1.0 + 0.012 * sin(time * 2.6))))
	draw_texture_rect(art, Rect2(-box.x / 2.0, -box.y + 2.5, box.x, box.y), false)
	draw_set_transform(Vector2.ZERO)


func _butterfly(home: Vector3, i: int) -> void:
	var turn := time * 0.55 + home.z
	var at := Vector2(home.x + sin(turn) * 46.0 + sin(turn * 2.7) * 11.0, home.y + top + cos(turn * 1.3) * 24.0)
	draw_set_transform(at, 0.25 * sin(turn * 2.0), Vector2(0.35 + 0.65 * absf(sin(time * 11.0 + i)), 1.0))
	draw_texture_rect(MapArt.tex("borboleta"), Rect2(-7.0, -6.2, 14.0, 12.4), false)
	draw_set_transform(Vector2.ZERO)


func _star(at: Vector2, radius: float, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var turn := -PI / 2.0 + i * PI / 5.0
		points.append(at + Vector2(cos(turn), sin(turn)) * (radius if i % 2 == 0 else radius * 0.48))
	draw_colored_polygon(points, tint)
