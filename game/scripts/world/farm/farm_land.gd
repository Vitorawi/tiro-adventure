class_name FarmLand
extends Node2D
## O chão do Sítio: a pintura com a grama e a terra por cima, o rio que corta tudo, as sombras das construções e o capim.
## Tudo aqui é desenhado de uma vez só e fica abaixo de quem anda (só o capim da beirinha passa na frente).

const CELL := 25.0  # lado dos quadradinhos do chão: as contas largas são feitas nos cantos deles
const GROUNDS := {"g": "farm_grass", "m": "farm_ground"}  # letra do quadradinho -> efeito
const WATER_DROP := 8.0  # quanto a água fica abaixo da beirada, em unidades da sala
const COLUMNS := 6
const SOFT := 0.9  # largura da borda que some aos poucos
const BLADES := [0.0, 0.35, 0.7, 1.0]  # alturas do tufo: a ponta anda mais que o pé
const POKE_LIFE := 2.6

## Só o capim que nasce na frente das coisas; a `FarmLife` põe por cima de quem anda.
var front := Node2D.new()
var ripples: Array[Vector4] = [Vector4(0, 0, 9, 0), Vector4(0, 0, 9, 0), Vector4(0, 0, 9, 0)]
var pokes: Array[Vector4] = [Vector4(0, 0, 9, 0), Vector4(0, 0, 9, 0), Vector4(0, 0, 9, 0)]
var water := ParkLayer.new()  # o que nada: entre a água e o barranco

var _river: Array[Vector2] = []  # meio do rio, de cima para baixo
var _shore: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]  # as duas beiradas
var _tufts: ShaderMaterial
var _flow: ShaderMaterial
var _shades: ParkLayer
var _shade_list: Array = []
var _life: FarmLife
var _next_poke := 0
var _next_ripple := 0


func setup(life: FarmLife, data: Dictionary) -> void:
	_life = life
	name = "FarmLand"
	_add_ground(Rect2(data.field[0], data.field[1], data.field[2] - data.field[0], data.field[3] - data.field[1]), data)
	_add_river(data.river)
	_shade_list = data.shades
	_shades = ParkLayer.make(_draw_shades, "Shades")
	add_child(_shades)
	_add_tufts(data.bands)


## O campo da frente entra por cima do chão, do rio e das sombras, e por baixo do capim.
func add_field(field: Node2D) -> void:
	_shades.add_sibling(field)


# --- Chão ---

## O chão em quadradinhos, em duas partes: onde só tem grama usa o efeito mais leve, e o que passa por baixo do rio nem
## se desenha (`ground` em data/farm_life.json diz qual é qual).
func _add_ground(field: Rect2, data: Dictionary) -> void:
	var rows: Array = data.ground
	var columns := str(rows[0]).length()
	var spots := PackedVector2Array()
	var uvs := PackedVector2Array()
	for row: int in rows.size() + 1:
		for column: int in columns + 1:
			var spot := Vector2(minf(column * CELL, field.size.x), minf(row * CELL, field.size.y))
			spots.append(field.position + spot)
			uvs.append(spot / field.size)
	for kind: String in GROUNDS:
		var order := PackedInt32Array()
		for row: int in rows.size():
			for column: int in columns:
				if rows[row][column] == kind:
					var at := row * (columns + 1) + column
					order.append_array([at, at + 1, at + columns + 2, at, at + columns + 2, at + columns + 1])
		var ground := MeshInstance2D.new()
		ground.name = "Ground_" + kind
		ground.mesh = RoomLife.make_mesh(spots, uvs, order, PackedColorArray(), PackedFloat32Array(), field)
		ground.texture = load(FarmLife.ART + "chao.webp")
		var paint := _life.wind_material(GROUNDS[kind])
		paint.set_shader_parameter(&"grass", load(FarmLife.ART + "grama.webp"))
		paint.set_shader_parameter(&"earth", load(FarmLife.ART + "terra.webp"))
		paint.set_shader_parameter(&"lawn", Vector4(data.lawn[0], data.lawn[1], data.lawn[2], data.lawn[3]))
		ground.material = paint
		add_child(ground)


# --- Rio ---

## Cada linha de `rows` é um corte do rio: meio (x, z), para onde corre (x, z) e meia largura, nas unidades da planta.
## A água fica mais baixa que o chão: do lado de cima da tela aparece o barranco, e do lado de baixo a beirada tapa ela.
func _add_river(rows: Array) -> void:
	var spots := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	var bank := {"spots": PackedVector2Array(), "uvs": PackedVector2Array(), "colors": PackedColorArray(), "order": PackedInt32Array()}
	var path := 0.0
	var last := Vector2.INF
	var edges := _shore
	for row: Array in rows:
		var middle := Vector2(row[0], row[1])
		var across := Vector2(row[3], -row[2]) * float(row[4])
		edges[0].append(FarmLife.to_room(Vector3(middle.x - across.x, 0, middle.y - across.y)))
		edges[1].append(FarmLife.to_room(Vector3(middle.x + across.x, 0, middle.y + across.y)))
		_river.append(FarmLife.to_room(Vector3(middle.x, 0, middle.y)) + Vector2(0, WATER_DROP))
	var stride := COLUMNS + 3
	for index: int in rows.size():
		var row: Array = rows[index]
		var middle := Vector2(row[0], row[1])
		if last != Vector2.INF:
			path += middle.distance_to(last)
		last = middle
		var wide := clampf(float(row[4]) / 400.0, 0.0, 1.0)
		var line := edges[1][index] - edges[0][index]
		var ends: Array[Vector2] = []
		var sides: Array[float] = []
		var outs: Array[Vector2] = []
		for side: int in 2:
			var edge := edges[side][index]
			var run := (edges[side][mini(index + 1, rows.size() - 1)] - edges[side][maxi(index - 1, 0)]).normalized()
			var out := Vector2(run.y, -run.x)
			if out.dot(line) * (1.0 if side == 1 else -1.0) < 0.0:
				out = -out
			outs.append(out)
			if out.y < 0.0:  # beirada de cima: a terra do barranco aparece e a água começa embaixo dela
				ends.append(edge + Vector2(0, WATER_DROP))
				sides.append(1.0)
			else:  # beirada de baixo: o chão tapa um pedaço da água
				ends.append(edge)
				sides.append(1.0 - 2.0 * WATER_DROP * out.y / maxf(absf(line.dot(out)), 1.0))
			_add_bank(bank, index, side, edge, out, path)
		var base := index * stride
		spots.append(ends[0] + outs[0] * SOFT)
		uvs.append(Vector2(path, -sides[0]))
		colors.append(Color(wide, 0, 0, 0))
		for column: int in COLUMNS + 1:
			var part := float(column) / COLUMNS
			spots.append(ends[0].lerp(ends[1], part))
			uvs.append(Vector2(path, lerpf(-sides[0], sides[1], part)))
			colors.append(Color(wide, 0, 0, 1))
		spots.append(ends[1] + outs[1] * SOFT)
		uvs.append(Vector2(path, sides[1]))
		colors.append(Color(wide, 0, 0, 0))
		if index > 0:
			for column: int in stride - 1:
				var at := base + column
				order.append_array([at - stride, at - stride + 1, at + 1, at - stride, at + 1, at])
	var area := Rect2(-400, -200, 2700, 3100)
	var river := MeshInstance2D.new()
	river.name = "River"
	river.mesh = RoomLife.make_mesh(spots, uvs, order, colors, PackedFloat32Array(), area)
	_flow = _life.wind_material("farm_river")
	_flow.set_shader_parameter(&"net", load(FarmLife.ART + "agua_malha.png"))
	river.material = _flow
	add_child(river)
	add_child(water)
	var shore := MeshInstance2D.new()
	shore.name = "Bank"
	shore.mesh = RoomLife.make_mesh(bank.spots, bank.uvs, bank.order, bank.colors, PackedFloat32Array(), area)
	shore.material = ShaderMaterial.new()
	(shore.material as ShaderMaterial).shader = load("res://assets/shaders/farm_bank.gdshader")
	(shore.material as ShaderMaterial).set_shader_parameter(&"earth", load(FarmLife.ART + "terra.webp"))
	add_child(shore)


## Uma fatia do barranco: quatro alturas (borda macia, topo, pé, borda macia). Só tem altura do lado de cima da tela.
func _add_bank(bank: Dictionary, index: int, side: int, edge: Vector2, out: Vector2, path: float) -> void:
	var tall := WATER_DROP * smoothstep(0.02, -0.12, out.y)
	var solid := 1.0 if tall > 0.0 else 0.0
	for step: Array in [[-SOFT, 0.0, 0.0], [0.0, 0.0, solid], [tall, 1.0, solid], [tall + SOFT, 1.0, 0.0]]:
		bank.spots.append(edge + Vector2(0, step[0]))
		bank.uvs.append(Vector2(path, step[1]))
		bank.colors.append(Color(1, 1, 1, step[2]))
	if index == 0:
		return
	var at: int = (index * 2 + side) * 4
	for step: int in 3:
		var one := at + step
		bank.order.append_array([one - 8, one - 7, one + 1, one - 8, one + 1, one])


## Lugar na água, de 0 (onde o rio nasce) a 1 (onde ele some na frente); `lane` vai de uma beirada (-1) à outra (1).
func on_river(part: float, lane := 0.0) -> Vector2:
	var at := clampf(part, 0.0, 1.0) * (_river.size() - 1)
	var index := mini(int(at), _river.size() - 2)
	var middle := _river[index].lerp(_river[index + 1], at - index)
	var edge := (_shore[1][index] - _shore[0][index]) * 0.5
	return middle + edge * lane


func is_water(point: Vector2) -> bool:
	for index: int in range(1, _river.size()):
		var piece := PackedVector2Array([_shore[0][index - 1], _shore[1][index - 1], _shore[1][index], _shore[0][index]])
		if RoomView.point_in_polygon(point, piece):
			return true
	return false


# --- Sombras e capim ---

func refresh_shades() -> void:
	_shades.queue_redraw()


## A sombra de cada construção só existe quando ela existe.
func _draw_shades(layer: ParkLayer) -> void:
	for one: Array in _shade_list:
		if _life.owns(one[0]):
			layer.draw_texture_rect_region(_life.atlas, Rect2(one[2], one[3], one[4], one[5]), _life.region(one[1]))


func _add_tufts(bands: Array) -> void:
	var numbers := FileAccess.get_file_as_bytes("res://data/farm_grass.bin").to_float32_array()
	_tufts = _life.wind_material("farm_tuft")
	var blade := _blade_mesh()
	front.name = "FrontGrass"
	for band: Array in bands:
		var crowd := MultiMesh.new()
		crowd.transform_format = MultiMesh.TRANSFORM_2D
		crowd.use_colors = true
		crowd.use_custom_data = true
		crowd.mesh = blade
		crowd.instance_count = int(band[2])
		crowd.buffer = numbers.slice(int(band[1]) * 16, (int(band[1]) + int(band[2])) * 16)
		var node := MultiMeshInstance2D.new()
		node.multimesh = crowd
		node.texture = _life.atlas
		node.material = _tufts
		(front if band[0] == "front" else self).add_child(node)


## Quadradinho de 0 a 1 com algumas linhas no meio, para o tufo entortar em vez de tombar reto.
func _blade_mesh() -> ArrayMesh:
	var spots := PackedVector2Array()
	var order := PackedInt32Array()
	for index: int in BLADES.size():
		spots.append(Vector2(0, BLADES[index]))
		spots.append(Vector2(1, BLADES[index]))
		if index > 0:
			var at := index * 2
			order.append_array([at - 2, at - 1, at + 1, at - 2, at + 1, at])
	return RoomLife.make_mesh(spots, spots, order, PackedColorArray(), PackedFloat32Array(), Rect2(-0.5, -0.2, 2, 1.4))


## Alguém encostou no capim: ele abre em volta e volta sozinho.
func poke(at: Vector2, strength: float) -> void:
	pokes[_next_poke] = Vector4(at.x, at.y, 0, strength)
	_next_poke = (_next_poke + 1) % pokes.size()


func ripple(at: Vector2, strength: float) -> void:
	ripples[_next_ripple] = Vector4(at.x, at.y, 0, strength)
	_next_ripple = (_next_ripple + 1) % ripples.size()


func tick(delta: float) -> void:
	for list: Array in [pokes, ripples]:
		for index: int in list.size():
			list[index].z = minf(list[index].z + delta, POKE_LIFE * 2.0)
	_tufts.set_shader_parameter(&"pokes", PackedVector4Array(pokes))
	_flow.set_shader_parameter(&"pokes", PackedVector4Array(ripples))
