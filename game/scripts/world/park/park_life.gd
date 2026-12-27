class_name ParkLife
extends Node2D
## A Praça viva: monta o que `data/park_life.json` descreve (gerado por tools/build_park.py) e dá o compasso de tudo:
## vento, ipê, pétalas, fonte, portão, plantas e paisagem. É filha do mundo da sala, então as peças em pé entram na
## mesma ordem de quem está na frente. Parada e escondida ela não gasta nada; o que está fora da tela também não.

const ART := "res://assets/sprites/areas/park/praca/"
const MASKS := "res://assets/sprites/areas/park/praca_dados/"
const TREE := Vector2(-392, -86)  # pé do ipê na planta
const RAYS := [[-930, 1120, 74, 0.2], [-800, 1180, 120, 1.7], [-640, 1150, 60, 3.1], [-520, 1210, 96, 4.4]]
## [desenho, nome, ação, lugar na planta, altura do balão, onde fica a luz, tamanho dela]
const CALLOUTS := [
	["drop", "Fonte", "", Vector2.ZERO, 116.0, Vector2.ZERO, 250.0],
	["paw", "Passear", "place:walk", Vector2(580, 872), 98.0, Vector2(580, 905), 150.0],
	["pine", "Trilha", "place:trail", Vector2(-1120, -440), 165.0, Vector2(-1085, -470), 190.0],
]
const BUTTERFLIES := [[-590, 540, Color("ff9f3d")], [-330, 640, Color("8fb4ff")], [-690, 720, Color("ffd65a")]]

static var _noise: Texture2D

var atlas: Texture2D
var atlas_size := Vector2.ONE
var wind := ParkWind.new()
var ipe := ParkIpe.new()
var fountain := ParkFountain.new()
var close_up := FountainCloseUp.new()
## Bolinha macia e anel, usados pela água e pelas sombrinhas.
var dot := _round_texture([0.0, 0.45, 1.0], [1.0, 0.85, 0.0])
var ring := _round_texture([0.0, 0.62, 0.8, 1.0], [0.0, 0.0, 1.0, 0.0])

var _regions: Dictionary = {}
var _room: RoomView
var _valley := ParkValley.new()
var _petals := ParkPetals.new()
var _gate := ParkGate.new()
var _pieces: Array[ParkPiece] = []
var _butterflies: ParkLayer
var _callouts: Array[ParkCallout] = []
var _next_brush := 0.0


## Lugar da planta (x e z no chão, y para cima) em coordenadas da sala.
static func to_room(spot: Vector3) -> Vector2:
	return Vector2(((spot.x - spot.z) * 0.7071 + 1200.0) * 0.5, (2950.0 + (spot.x + spot.z) * 0.4082 - spot.y * 0.8165) * 0.5)


static func to_floor(at: Vector2) -> Vector2:
	var across := (at.x * 2.0 - 1200.0) / 0.7071
	var down := (at.y * 2.0 - 2950.0) / 0.4082
	return Vector2(across + down, down - across) * 0.5


## Quadradinho de lado 1 com a origem no meio, para os desenhos repetidos.
static func unit_quad() -> ArrayMesh:
	return make_mesh(PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]),
		PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), PackedInt32Array([0, 1, 2, 0, 2, 3]),
		PackedColorArray(), PackedFloat32Array(), Rect2(-0.5, -0.5, 1, 1))


## Malha 2D; `extra` são quatro números por ponto (CUSTOM0). `area` = até onde ela chega depois de o shader mexer.
static func make_mesh(spots: PackedVector2Array, uvs: PackedVector2Array, order: PackedInt32Array, colors: PackedColorArray, extra: PackedFloat32Array, area: Rect2) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = order
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	var format := 0
	if not extra.is_empty():
		arrays[Mesh.ARRAY_CUSTOM0] = extra
		format = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
	mesh.custom_aabb = AABB(Vector3(area.position.x, area.position.y, 0), Vector3(area.size.x, area.size.y, 0))
	return mesh


static func _round_texture(offsets: Array, alphas: Array) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(offsets)
	var colors := PackedColorArray()
	for alpha: float in alphas:
		colors.append(Color(1, 1, 1, alpha))
	gradient.colors = colors
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func region(id: String) -> Rect2:
	return _regions[id]


## Material de um shader que usa o vento; o relógio e as rajadas chegam sozinhos.
func wind_material(shader: String) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = load("res://assets/shaders/%s.gdshader" % shader)
	if made.shader.get_shader_uniform_list().any(func(one: Dictionary) -> bool: return one.name == "noise_map"):
		made.set_shader_parameter(&"noise_map", noise_texture())
	wind.follow(made)
	return made


## Pontos sorteados (sempre os mesmos) que o `soft_noise` dos shaders lê no lugar de contas.
static func noise_texture() -> Texture2D:
	if _noise == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var dots := PackedByteArray()
		dots.resize(64 * 64)
		for index: int in dots.size():
			dots[index] = rng.randi() % 256
		_noise = ImageTexture.create_from_image(Image.create_from_data(64, 64, false, Image.FORMAT_L8, dots))
	return _noise


## `ground` é a camada do chão, abaixo de todo mundo.
func setup(room: RoomView, ground: Node2D, data: Dictionary) -> void:
	_room = room
	name = "ParkLife"
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	atlas = load(ART + "vivo.png")
	atlas_size = Vector2(data.atlas_size[0], data.atlas_size[1])
	for id: String in data.atlas:
		var box: Array = data.atlas[id]
		_regions[id] = Rect2(box[0], box[1], box[2], box[3])
	_valley.setup(self, data)
	ground.add_child(_valley)
	_add_pieces(data)
	ipe.position = to_room(Vector3(TREE.x, 0, TREE.y))
	ipe.setup(self)
	add_child(ipe)
	fountain.position = to_room(Vector3.ZERO)
	fountain.setup(self)
	add_child(fountain)
	close_up.setup(room, fountain)
	add_child(close_up)
	_gate.setup(self)
	add_child(_gate)
	_petals.setup(self)
	ground.add_child(_petals)
	_petals.air.z_index = 4
	add_child(_petals.air)
	_butterflies = ParkLayer.make(_draw_butterflies, "Butterflies")
	_butterflies.z_index = 4
	add_child(_butterflies)
	_add_rays()
	_add_callouts(ground)
	Events.state_changed.connect(_refresh_callouts)
	_refresh_callouts()
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _on_visibility_changed() -> void:
	set_process(is_visible_in_tree())
	if not is_visible_in_tree():
		close_up.leave()


func _add_pieces(data: Dictionary) -> void:
	var plants := wind_material("park_plant")
	for wall: Array in data.walls:
		_add_piece(plants, region(wall[0]), Vector2(float(wall[1]) + float(wall[3]) * 0.5, wall[5]),
			Rect2(-float(wall[3]) * 0.5, float(wall[2]) - float(wall[5]), wall[3], wall[4]), 1.0, 0.0, false, false)
	for one: Array in data.pieces:
		var whole := region(one[0])
		var source := Rect2(whole.position.x + whole.size.x * float(one[7]), whole.position.y, whole.size.x * (float(one[8]) - float(one[7])), whole.size.y)
		var hangs := int(one[13]) != 0
		var top := float(one[4]) if hangs else float(one[4]) - float(one[6])
		_add_piece(plants, source, Vector2(one[1], one[2]), Rect2(one[3], top, one[5], one[6]), one[10], one[11], hangs, int(one[9]) != 0)


func _add_piece(paint: ShaderMaterial, source: Rect2, at: Vector2, target: Rect2, light: float, sway: float, hangs: bool, flip: bool) -> void:
	var piece := ParkPiece.new()
	piece.position = at
	piece.material = paint
	piece.setup(atlas, source, target, light, sway, hangs, flip)
	add_child(piece)
	_pieces.append(piece)


## Raios de sol entre as copas da trilha.
func _add_rays() -> void:
	var spots := PackedVector2Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	var colors := PackedColorArray()
	for index: int in RAYS.size():
		var ray: Array = RAYS[index]
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			var x: float = ray[0] + corner.x * ray[2] if corner.y == 0.0 else ray[0] + 330.0 + corner.x * ray[2] * 1.7
			spots.append(Vector2((x + 1200.0) * 0.5, (2950.0 - (ray[1] - corner.y * 640.0)) * 0.5))
			uvs.append(corner)
			colors.append(Color(float(ray[3]) / TAU, 0, 0))
		order.append_array([index * 4, index * 4 + 1, index * 4 + 2, index * 4, index * 4 + 2, index * 4 + 3])
	var node := MeshInstance2D.new()
	node.mesh = make_mesh(spots, uvs, order, colors, PackedFloat32Array(), Rect2(80, 850, 600, 400))
	node.texture = dot
	node.material = wind_material("park_ray")
	node.z_index = 4
	add_child(node)


func _add_callouts(ground: Node2D) -> void:
	var paint := wind_material("park_glow")
	for index: int in CALLOUTS.size():
		var one: Array = CALLOUTS[index]
		var callout := ParkCallout.new()
		callout.name = "Callout_" + one[0]
		callout.setup(one[0], one[1], one[2], index * 1.2)
		var under: Vector2 = one[3]
		callout.position = to_room(Vector3(under.x, 0, under.y)) - Vector2(0, one[4])
		add_child(callout)
		_callouts.append(callout)
		var light: Vector2 = one[5]
		var glow := Sprite2D.new()
		glow.texture = dot
		glow.material = paint
		glow.position = to_room(Vector3(light.x, 0, light.y))
		glow.scale = Vector2(1.0, 0.577) * float(one[6]) / dot.get_width()
		ground.add_child(glow)
		callout.glow = glow


## O balão só fica enquanto o lugar já serve para alguma coisa e ninguém mais fala ali.
func _refresh_callouts() -> void:
	for callout: ParkCallout in _callouts:
		if callout.action == "place:trail":
			callout.visible = GameState.walk_lock_error("forest_trail") == ""
		elif callout.action == "place:walk":
			callout.visible = GameState.walk_state.current.is_empty() and GameState.walk_state.pending_return.is_empty()
		callout.glow.visible = callout.visible


## O balãozinho da fonte: ele ganha de quem estiver passando na frente, como os outros dois.
func tap_fountain_sign(point: Vector2) -> bool:
	return _callouts[0].touched(point) and _tap_fountain(Vector2(0, -90))


func _tap_fountain(on_fountain: Vector2) -> bool:
	if not fountain.tap(on_fountain):
		return false
	close_up.touched()
	return true


## Ação do balãozinho tocado; "" = nenhum.
func callout_at(point: Vector2) -> String:
	for callout: ParkCallout in _callouts:
		if callout.action != "" and callout.touched(point):
			return callout.action
	return ""


## Ação do lugar cuja luz no chão foi tocada; "" = nenhum.
func lit_at(point: Vector2) -> String:
	for callout: ParkCallout in _callouts:
		if callout.action != "" and callout.lit(point):
			return callout.action
	return ""


# --- A cada quadro ---

## O pedaço da sala que está na tela.
func view() -> Rect2:
	var to_screen := get_global_transform()
	return Rect2(-to_screen.origin / to_screen.get_scale(), _room.size / to_screen.get_scale())


func _process(delta: float) -> void:
	var step := minf(delta, 0.05)
	var perf := PerfRecorder.begin()
	wind.advance(step)
	var place := get_global_transform()
	wind.paint(Vector3(place.origin.x, place.origin.y, place.get_scale().x))
	_valley.tick(wind.time)
	var seen := view()
	var dog := _room.dog_node()
	var dog_at := to_floor(dog.position) if dog and dog.visible else Vector2.INF
	var moving: bool = dog != null and dog.mover.active()
	if seen.intersects(Rect2(fountain.position - Vector2(180, 260), Vector2(360, 330))):
		fountain.advance(step, dog.position - fountain.position if dog else Vector2.INF, moving)
	_gate.advance(step, dog_at)
	ipe.advance(step)
	_petals.advance(step, seen.intersects(Rect2(150, 1150, 640, 560)), seen.intersects(Rect2(100, 950, 500, 400)))
	if moving:
		_next_brush -= step
		if _next_brush <= 0.0:
			_next_brush = 0.16
			_brush(dog.position, dog_at)
	for callout: ParkCallout in _callouts:
		callout.advance(wind.time)
	if seen.intersects(Rect2(200, 1050, 300, 200)):
		_butterflies.queue_redraw()
	PerfRecorder.end("park.process", perf)


## O Tiro passou: as flores perto dele balançam e as pétalas do caminho saltam.
func _brush(at: Vector2, on_floor: Vector2) -> void:
	_petals.scatter(on_floor, 34.0, 70.0, 0.5)
	for piece: ParkPiece in _pieces:
		if piece.tilt > 0.5 and not piece.is_shaking() and ((piece.position - at) * Vector2(1.0, 1.7)).length() < 34.0:
			piece.shake(0.7)


# --- O dedo ---

## Toque que não bateu em nada da sala: a fonte espirra, o ipê solta pétalas, as plantas balançam, as pétalas do chão pulam.
func tap(point: Vector2) -> bool:
	if _tap_fountain(point - fountain.position):
		return true
	for index: int in range(_pieces.size() - 1, -1, -1):
		if _pieces[index].tilt > 0.5 and _pieces[index].position.y > ipe.position.y and _pieces[index].touched(point):
			_pieces[index].shake(1.0)
			return true
	if ipe.touched(point):
		ipe.shake()
		_petals.drop(24)
		Haptics.tap()
		return true
	for piece: ParkPiece in _pieces:
		if piece.tilt > 0.5 and piece.touched(point):
			piece.shake(1.0)
			return true
	# A luz no chão em volta do lugar também abre, depois de tudo que tem desenho próprio.
	if _callouts[0].lit(point):
		return _tap_fountain(Vector2(0, -90))
	_petals.scatter(to_floor(point), 90.0, 90.0, 0.9)
	return false


func open_gate() -> void:
	_gate.open_for(4.0)


func _draw_butterflies(layer: ParkLayer) -> void:
	for index: int in BUTTERFLIES.size():
		var one: Array = BUTTERFLIES[index]
		var phase := index * 2.3
		var turn := wind.time * 0.55 + phase
		var x := float(one[0]) + sin(turn) * 74.0 + sin(turn * 2.7) * 22.0
		var y := float(one[1]) + cos(turn * 1.6) * 34.0 + sin(wind.time * 5.0 + phase) * 5.0
		var lean := 0.5 if cos(turn) > 0.0 else -0.5
		var open := 0.25 + 0.75 * absf(sin(wind.time * 9.0 + phase * 3.0))
		var at := Vector2((x + 1200.0) * 0.5, (2950.0 - y) * 0.5)
		var color: Color = one[2]
		for side: float in [-1.0, 1.0]:
			layer.draw_set_transform_matrix(Transform2D(Vector2(side * open, 0.12 * absf(open)), Vector2(lean * 0.35, 1.0), at))
			for wing: Array in [[Vector2(4.1, -2.6), Vector2(3.9, 4.0)], [Vector2(3.1, 2.7), Vector2(2.8, 2.6)]]:
				layer.draw_texture_rect(dot, Rect2(wing[0] - wing[1] * 1.12, wing[1] * 2.24), false, color.darkened(0.55))
				layer.draw_texture_rect(dot, Rect2(wing[0] - wing[1] * 0.88, wing[1] * 1.76), false, color)
