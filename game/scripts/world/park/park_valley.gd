class_name ParkValley
extends Node2D
## O chão e a paisagem da Praça: os pedaços do fundo, a sombra da copa, os matinhos, a fumaça das chaminés, a névoa da
## cachoeira e os bandos que cruzam o vale. Tudo o que se move aqui é conta de shader: o script só acerta o relógio.

const SHADE := Rect2(270, 1195, 500, 360)
const GRID := 12.5  # lado de cada quadradinho da malha do vale, em unidades de sala
const SMOKE := [[Vector2(-880, 1815), 0.8], [Vector2(-555, 1776), 0.8], [Vector2(-626, -845), 1.5]]
const FALL := Vector2(705, 1405)
## [quantos, altura, tamanho, velocidade, demora]
const FLOCKS := [[5, 2250.0, 15.0, 46.0, 0.0], [3, 1600.0, 19.0, 58.0, 0.55], [4, 2560.0, 12.0, -38.0, 0.3]]
const RIVER := [
	749.9, 733.0, 734.3, 729.0, 727.7, 759.0, 811.2, 680.8, 697.7, 781.2, 886.9, 952.1, 1017.3, 1043.4, 1064.2, 1092.9, 1100.8,
	1099.5, 1066.9, 1047.3, 1031.6, 1027.7, 1057.7, 1077.3, 1096.9, 1117.7, 1117.7, 1124.2, 1150.3, 1142.5, 1133.4, 1133.4, 1125.6,
	1096.9, 1083.8, 1034.3, 970.3, 928.6, 885.6, 866.0, 824.3, 779.9, 760.3, 760.3, 760.3, 658.6, 640.4, 641.7, 641.7, 624.7,
]

## Nós que só precisam andar quando o vale está à vista.
var _clocks: Array[ShaderMaterial] = []


func setup(life: ParkLife, data: Dictionary) -> void:
	var map: Texture2D = load(ParkLife.MASKS + "vale_mapa.png")
	for back: Array in data.backs:
		var piece := Rect2(back[1], back[2], back[3], back[4])
		var drawing: Texture2D = load(ParkLife.ART + "fundo_%s.webp" % back[0])
		if back[0] in ["vale", "direita", "beira"]:  # os que têm céu ou água; o chão parado vem em ladrilhos
			var paint := life.wind_material("park_valley")
			paint.set_shader_parameter(&"piece", Vector4(piece.position.x, piece.position.y, piece.size.x, piece.size.y))
			paint.set_shader_parameter(&"map_mask", map)
			paint.set_shader_parameter(&"river", PackedFloat32Array(RIVER))
			paint.set_shader_parameter(&"sky", back[0] == "vale")
			if back[0] == "vale":
				paint.set_shader_parameter(&"clouds", load(ParkLife.ART + "nuvens.webp"))
				paint.set_shader_parameter(&"clear_sky", load(ParkLife.MASKS + "ceu.png"))
			var alive := MeshInstance2D.new()
			alive.name = "Vivo_" + str(back[0])
			alive.mesh = _grid(piece.size)
			alive.texture = drawing
			alive.position = piece.position
			alive.material = paint
			add_child(alive)
			continue
		var sprite := Sprite2D.new()
		sprite.texture = drawing
		sprite.centered = false
		sprite.position = piece.position
		sprite.scale = piece.size / drawing.get_size()
		add_child(sprite)
	var shade := Sprite2D.new()
	shade.texture = load(ParkLife.MASKS + "sombra_copa.png")
	shade.centered = false
	shade.position = SHADE.position
	shade.scale = SHADE.size / shade.texture.get_size()
	shade.material = life.wind_material("park_shade")
	add_child(shade)
	_add_smoke()
	_add_flocks()
	_add_tufts(life, data.tufts)


## Um retângulo em quadradinhos: o shader do vale faz as contas do vento nos cantos deles, e não em cada pixel.
func _grid(size: Vector2) -> ArrayMesh:
	var across := ceili(size.x / GRID)
	var down := ceili(size.y / GRID)
	var spots := PackedVector2Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	for y: int in down + 1:
		for x: int in across + 1:
			var uv := Vector2(float(x) / across, float(y) / down)
			uvs.append(uv)
			spots.append(uv * size)
			if x < across and y < down:
				var at := y * (across + 1) + x
				order.append_array([at, at + 1, at + across + 2, at, at + across + 2, at + across + 1])
	return ParkLife.make_mesh(spots, uvs, order, PackedColorArray(), PackedFloat32Array(), Rect2(Vector2.ZERO, size))


func tick(clock: float) -> void:
	for material_used: ShaderMaterial in _clocks:
		material_used.set_shader_parameter(&"clock", clock)


func _clocked(shader: String) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://assets/shaders/%s.gdshader" % shader)
	_clocks.append(paint)
	return paint


func _add_crowd(crowd: MultiMesh, shader: String, area: Rect2) -> void:
	var node := MultiMeshInstance2D.new()
	node.multimesh = crowd
	node.material = _clocked(shader)
	add_child(node)
	# o lugar de cada um é calculado no shader: sem esta caixa o motor acha que não há nada na tela
	RenderingServer.canvas_item_set_custom_rect(node.get_canvas_item(), true, area)


func _add_smoke() -> void:
	var puffs: Array[Array] = []  # lugar, tamanho, fase, vida, deriva, subida, força
	for chimney: Array in SMOKE:
		var big: float = chimney[1]
		for index: int in 9:
			puffs.append([chimney[0], 40.0 * big, index / 9.0, 9.0 + index, 58.0 * big, 210.0 * big, 0.34])
	for index: int in 12:
		var side := index % 4 - 1.5
		puffs.append([FALL + Vector2(side * 34.0, 6.0 + (index % 3) * 8.0), 46.0, index / 12.0, 3.2 + (index % 3) * 0.5, side * 26.0, 62.0, 0.42])
	var crowd := MultiMesh.new()
	crowd.mesh = ParkLife.unit_quad()
	crowd.use_colors = true
	crowd.use_custom_data = true
	crowd.instance_count = puffs.size()
	for index: int in puffs.size():
		var puff: Array = puffs[index]
		var size: float = puff[1]
		var at := Vector2((puff[0].x + 1200.0) * 0.5, (2950.0 - puff[0].y) * 0.5)
		crowd.set_instance_transform_2d(index, Transform2D(Vector2(size, 0), Vector2(0, size), at))
		crowd.set_instance_color(index, Color(1, 1, 1, puff[6]))
		crowd.set_instance_custom_data(index, Color(puff[2], puff[3], float(puff[4]) / size * 0.5, float(puff[5]) / size * 0.5))
	_add_crowd(crowd, "park_puff", Rect2(0, 0, 1200, 2175))


func _add_flocks() -> void:
	var wing := ParkLife.make_mesh(
		PackedVector2Array([Vector2(-1, 1), Vector2(-0.18, 0.1), Vector2(0, -0.32), Vector2(0.18, 0.1), Vector2(1, 1)]),
		PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]),
		PackedInt32Array([0, 1, 2, 2, 3, 4, 1, 3, 2]), PackedColorArray(), PackedFloat32Array(), Rect2(-1, -1, 2, 2))
	var crowd := MultiMesh.new()
	crowd.mesh = wing
	crowd.use_colors = true
	crowd.use_custom_data = true
	crowd.instance_count = 12
	var place := 0
	for flock: Array in FLOCKS:
		for index: int in int(flock[0]):
			var rank := ceili(index / 2.0) * (1.0 if index % 2 else -1.0)
			var size: float = flock[2]
			crowd.set_instance_transform_2d(place, Transform2D.IDENTITY)
			crowd.set_instance_color(place, Color(flock[4], float(flock[3]) / 200.0 + 0.5, 0.0))
			crowd.set_instance_custom_data(place, Color(-absf(rank) * size * 2.4, float(flock[1]) - rank * size * 1.5, size * (0.88 + index % 3 * 0.1), index * 0.7))
			place += 1
	_add_crowd(crowd, "park_flock", Rect2(0, 0, 1200, 1000))


## Todos os matinhos do chão num desenho só.
func _add_tufts(life: ParkLife, tufts: Array) -> void:
	var spots := PackedVector2Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	var colors := PackedColorArray()
	for index: int in tufts.size():
		var tuft: Array = tufts[index]
		var region := life.region(tuft[0])
		var width := float(tuft[3])
		var height := width * region.size.y / region.size.x
		var reach := 0.0 if tuft[0] in ["musgo", "pedrinhas"] else width * 0.2
		var flip := int(tuft[4]) != 0
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			spots.append(Vector2(float(tuft[1]) + (corner.x - 0.5) * width, float(tuft[2]) + (corner.y - 1.0) * height))
			uvs.append((region.position + Vector2(1.0 - corner.x if flip else corner.x, corner.y) * region.size) / life.atlas_size)
			colors.append(Color(float(tuft[5]), fposmod(index * 0.37, 1.0), reach / 20.0, 1.0 - corner.y))
		order.append_array([index * 4, index * 4 + 1, index * 4 + 2, index * 4, index * 4 + 2, index * 4 + 3])
	var node := MeshInstance2D.new()
	node.mesh = ParkLife.make_mesh(spots, uvs, order, colors, PackedFloat32Array(), Rect2(0, 800, 1200, 1400))
	node.texture = life.atlas
	node.material = life.wind_material("park_tuft")
	add_child(node)
