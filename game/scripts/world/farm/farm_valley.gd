class_name FarmValley
extends Node2D
## O que há em volta do Sítio: o grande vale atrás (pintura que respira, moinho que gira, bandos e fumaça na vila), o campo
## da frente, perto de quem olha, e o galho do alto, que corre mais do que o chão. Longe da vista, não gasta nada.

const HIGH_SKY := 460.0  # céu liso acima da pintura: de longe, a serra fica abaixo da faixa do alto
const GRID := 20.0  # lado dos quadradinhos da malha do vale, em unidades da sala
const MIDDLE := 990.0  # a câmera parada aqui deixa tudo no lugar da pintura
const CLOSE := 0.10  # quanto o galho da frente corre a mais que a câmera
const SMOKE := [Vector2(1034, -944), Vector2(500, -915), Vector2(1108, -925), Vector2(2014, -905)]
## Bandos que cruzam o vale: [quantos, altura, tamanho, velocidade, atraso].
const FLOCKS := [[6, -1130.0, 9.0, 21.0, 0.0], [4, -1010.0, 7.0, 16.0, 900.0], [5, -760.0, 11.0, -27.0, 400.0]]
const FEATHERS := Color(0.27, 0.20, 0.32, 0.85)

## O galho da frente: a `FarmLife` põe por cima de quem anda.
var front := Node2D.new()

var _life: FarmLife
var _paints: Array[ShaderMaterial] = []
var _sky := ParkLayer.new()
var _mill := Sprite2D.new()
var _plants: Array[Sprite2D] = []
var _homes: Array[Vector3] = []  # lugar de cada planta e quanto ela corre
var _box := Rect2()
var _bend: ShaderMaterial  # plantas da frente


func setup(life: FarmLife, data: Dictionary) -> void:
	_life = life
	name = "FarmValley"
	_box = Rect2(data.box[0], data.box[1], data.box[2], data.box[3])
	for index: int in data.tiles.size():
		var strip: Array = data.tiles[index]
		var valley := MeshInstance2D.new()
		valley.name = "Valley%d" % index
		valley.mesh = _grid(_box.size, float(index) / data.tiles.size(), float(index + 1) / data.tiles.size())
		valley.position = _box.position
		valley.texture = load(FarmLife.ART + "vale_%d.webp" % index)
		var paint := life.wind_material("farm_valley")
		paint.set_shader_parameter(&"piece", Vector4(_box.position.x, _box.position.y, _box.size.x, _box.size.y))
		paint.set_shader_parameter(&"strip", Vector2(strip[0], strip[1]))
		paint.set_shader_parameter(&"sun", Vector2(data.sun[0], data.sun[1]))
		paint.set_shader_parameter(&"map_mask", load(FarmLife.ART + "vale_mapa.png"))
		paint.set_shader_parameter(&"clear_sky", load(FarmLife.ART + "vale_ceu.png"))
		paint.set_shader_parameter(&"clouds", load(FarmLife.ART + "vale_nuvens.webp"))
		valley.material = paint
		_paints.append(paint)
		add_child(valley)
	_add_high_sky(data.high_sky)
	var sheet: Texture2D = load(FarmLife.ART + "frente.webp")
	_mill.texture = _cut(sheet, data.front_parts.pas)
	_mill.scale = Vector2.ONE * float(data.mill[2]) / _mill.texture.get_width()
	_mill.name = "FarMill"
	add_child(_mill)
	_homes.append(Vector3(data.mill[0], data.mill[1], 0))
	_sky = ParkLayer.make(_draw_sky, "Sky")
	add_child(_sky)
	front.name = "FrontPlants"
	_bend = life.wind_material("farm_front")
	for one: Array in data.front:
		var plant := Sprite2D.new()
		plant.texture = _cut(sheet, data.front_parts[one[0]])
		plant.centered = false
		var size := plant.texture.get_size()
		plant.scale = Vector2.ONE * float(one[3]) / size.x
		plant.offset = Vector2(-size.x * 0.5, 0.0)
		plant.flip_h = int(one[4]) != 0
		plant.material = _bend
		front.add_child(plant)
		_plants.append(plant)
		_homes.append(Vector3(one[1], one[2], one[5]))


## A pintura do campo da frente (o `FarmLand` diz em que camada ela entra).
func make_field(data: Dictionary) -> Node2D:
	var field := Node2D.new()
	field.name = "FrontField"
	var size := Vector2(data.box[2], data.box[3])
	for index: int in data.tiles.size():
		var strip: Array = data.tiles[index]
		var part := MeshInstance2D.new()
		part.mesh = _grid(size, float(index) / data.tiles.size(), float(index + 1) / data.tiles.size())
		part.position = Vector2(data.box[0], data.box[1])
		part.texture = load(FarmLife.ART + "campo_%d.webp" % index)
		var paint := _life.wind_material("farm_field")
		paint.set_shader_parameter(&"piece", Vector4(data.box[0], data.box[1], size.x, size.y))
		paint.set_shader_parameter(&"strip", Vector2(strip[0], strip[1]))
		paint.set_shader_parameter(&"map_mask", load(FarmLife.ART + "campo_mapa.png"))
		paint.set_shader_parameter(&"grass", load(FarmLife.ART + "grama.webp"))
		part.material = paint
		field.add_child(part)
	return field


## Continua o alto do céu para cima, escurecendo aos poucos, e se desfaz dentro da pintura.
func _add_high_sky(tones: Array) -> void:
	var spots := PackedVector2Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	var last := tones.size() - 1
	var levels := [[-HIGH_SKY, Color(0.74, 0.74, 0.90, 1.0)], [0.0, Color.WHITE], [120.0, Color(1, 1, 1, 0)]]
	for level: int in levels.size():
		for index: int in tones.size():
			var tone: Array = tones[index]
			spots.append(Vector2(_box.position.x - 90.0 + (_box.size.x + 180.0) * index / last, _box.position.y + float(levels[level][0])))
			colors.append(Color(tone[0], tone[1], tone[2]) * (levels[level][1] as Color))
			if level > 0 and index > 0:
				var at := level * tones.size() + index
				order.append_array([at - tones.size() - 1, at - tones.size(), at, at - tones.size() - 1, at, at - 1])
	var sky := MeshInstance2D.new()
	sky.name = "HighSky"
	sky.mesh = RoomLife.make_mesh(spots, spots, order, colors, PackedFloat32Array(), Rect2(spots[0], spots[-1] - spots[0]))
	add_child(sky)


func _cut(sheet: Texture2D, box: Array) -> AtlasTexture:
	var made := AtlasTexture.new()
	made.atlas = sheet
	made.region = Rect2(box[0], box[1], box[2], box[3])
	return made


## A malha de uma faixa da pintura, de `from` a `to` da largura.
func _grid(size: Vector2, from: float, to: float) -> ArrayMesh:
	var across := ceili(size.x * (to - from) / GRID)
	var down := ceili(size.y / GRID)
	var spots := PackedVector2Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	for y: int in down + 1:
		for x: int in across + 1:
			var uv := Vector2(lerpf(from, to, float(x) / across), float(y) / down)
			uvs.append(uv)
			spots.append(uv * size)
			if x < across and y < down:
				var at := y * (across + 1) + x
				order.append_array([at, at + 1, at + across + 2, at, at + across + 2, at + across + 1])
	return RoomLife.make_mesh(spots, uvs, order, PackedColorArray(), PackedFloat32Array(), Rect2(size.x * from - 90.0, 0, size.x * (to - from) + 180.0, size.y))


## O quanto um ponto do vale acompanha a câmera (a mesma conta de farm_valley.gdshader).
func _follow(y: float, eye: float) -> float:
	return eye * 0.085 * smoothstep(-60.0, -1040.0, y)


func advance(seen: Rect2) -> void:
	var eye := seen.get_center().x - MIDDLE
	visible = seen.position.y < _box.end.y
	if visible:
		for paint: ShaderMaterial in _paints:
			paint.set_shader_parameter(&"eye", eye)
		_mill.position = Vector2(_homes[0].x + _follow(_homes[0].y, eye), _homes[0].y)
		_mill.rotation = _life.wind.time * 0.42
		_sky.queue_redraw()
	var near := smoothstep(1000.0, 1450.0, seen.size.y)  # de perto as plantas da frente saem da vista
	_bend.set_shader_parameter(&"near", near)
	for index: int in _plants.size():
		var home := _homes[index + 1]
		_plants[index].visible = near > 0.0 and absf(home.y - seen.get_center().y) < seen.size.y * 0.5 + 520.0
		_plants[index].position = Vector2(home.x - eye * CLOSE * home.z, home.y)


func _draw_sky(layer: ParkLayer) -> void:
	var time := _life.wind.time
	var seen := _life.view()
	var eye := seen.get_center().x - MIDDLE
	for chimney: Vector2 in SMOKE:
		var from := chimney + Vector2(_follow(chimney.y, eye), 0)
		if not seen.grow(80.0).has_point(from):
			continue
		for index: int in 6:
			var age := fposmod(time * 0.06 + index / 6.0 + chimney.x * 0.01, 1.0)
			var at := from + Vector2(age * age * 34.0 + sin(time * 0.6 + index) * 2.0 * age, -age * 62.0)
			var wide := 3.0 + age * 13.0
			layer.draw_texture_rect(_life.dot, Rect2(at - Vector2(wide, wide), Vector2(wide, wide) * 2.0), false, Color(1.0, 0.93, 0.88, 0.40 * smoothstep(0.0, 0.15, age) * (1.0 - age)))
	for flock: Array in FLOCKS:
		var speed: float = flock[3]
		var way := fposmod(time * absf(speed) + float(flock[4]), _box.size.x + 700.0) - 350.0
		var lead := Vector2(_box.position.x + (way if speed > 0.0 else _box.size.x - way), float(flock[1]) + 22.0 * sin(time * 0.11 + speed))
		lead.x += _follow(lead.y, eye)
		if not seen.grow(200.0).has_point(lead):
			continue
		for index: int in int(flock[0]):
			var rank := ceili(index / 2.0) * (1.0 if index % 2 else -1.0)
			var size: float = flock[2] * (0.88 + index % 3 * 0.1)
			var at := lead + Vector2(-absf(rank) * size * 2.2 * signf(speed), rank * size * 1.1 + sin(time * 0.9 + index) * 2.0)
			var beat := sin(time * 6.0 + index * 0.7) * (1.0 if fposmod(time * 0.35 + index * 0.13, 1.0) < 0.72 else 0.15)
			var tip := -size * (0.12 + 0.55 * beat)
			layer.draw_polyline(PackedVector2Array([at + Vector2(-size, tip), at + Vector2(-size * 0.45, tip * 0.55 - size * 0.10), at, at + Vector2(size * 0.45, tip * 0.55 - size * 0.10), at + Vector2(size, tip)]), FEATHERS, size * 0.17, true)
