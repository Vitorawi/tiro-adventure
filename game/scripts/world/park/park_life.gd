class_name ParkLife
extends RoomLife
## A Praça viva: monta o que `data/park_life.json` descreve (gerado por tools/build_park.py) e dá o compasso de tudo:
## vento, ipê, pétalas, fonte, portão, plantas e paisagem. É filha do mundo da sala, então as peças em pé entram na
## mesma ordem de quem está na frente. Parada e escondida ela não gasta nada; o que está fora da tela também não.

const ART := "res://assets/sprites/areas/park/praca/"
const MASKS := "res://assets/sprites/areas/park/praca_dados/"
const TREE := Vector2(-392, -86)  # pé do ipê na planta
const RAYS := [[-930, 1120, 74, 0.2], [-800, 1180, 120, 1.7], [-640, 1150, 60, 3.1], [-520, 1210, 96, 4.4]]
## [desenho, nome, ação, lugar na planta, altura da plaquinha, onde fica a luz, tamanho dela]
const CALLOUTS := [
	["horta/drop", "Fonte", "fountain", Vector2.ZERO, 116.0, Vector2.ZERO, 250.0],
	["missions/leash", "Passear", "place:walk", Vector2(580, 872), 98.0, Vector2(580, 905), 150.0],
	["notebook/item_bosque", "Trilha", "place:trail", Vector2(-1120, -440), 165.0, Vector2(-1085, -470), 190.0],
]
const BUTTERFLIES := [[-590, 540, Color("ff9f3d")], [-330, 640, Color("8fb4ff")], [-690, 720, Color("ffd65a")]]

var ipe := ParkIpe.new()
var fountain := ParkFountain.new()
var close_up := FountainCloseUp.new()

var _valley := ParkValley.new()
var _petals := ParkPetals.new()
var _gate := ParkGate.new()
var _pieces: Array[ParkPiece] = []
var _butterflies: ParkLayer
var _next_brush := 0.0


## Lugar da planta (x e z no chão, y para cima) em coordenadas da sala.
static func to_room(spot: Vector3) -> Vector2:
	return Vector2(((spot.x - spot.z) * 0.7071 + 1200.0) * 0.5, (2950.0 + (spot.x + spot.z) * 0.4082 - spot.y * 0.8165) * 0.5)


static func to_floor(at: Vector2) -> Vector2:
	var across := (at.x * 2.0 - 1200.0) / 0.7071
	var down := (at.y * 2.0 - 2950.0) / 0.4082
	return Vector2(across + down, down - across) * 0.5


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
	Events.state_changed.connect(refresh_marks)
	refresh_marks()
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
	for one: Array in CALLOUTS:
		var tip := to_room(Vector3(one[3].x, 0, one[3].y)) - Vector2(0, one[4])
		var light := to_room(Vector3(one[5].x, 0, one[5].y))
		add_mark({"action": one[2], "art": "res://assets/sprites/ui/%s.png" % one[0], "text": one[1], "tip": [tip.x, tip.y], "light": [light.x, light.y, one[6]]}, ground)


func mark_wanted(action: String) -> bool:
	match action:
		"fountain":
			return true
		"place:trail":
			return GameState.walk_lock_error("forest_trail") == ""
		"place:walk":
			return GameState.walk_state.current.is_empty() and GameState.walk_state.pending_return.is_empty()
	return super(action)


## A plaquinha da fonte: ela ganha de quem estiver passando na frente, como as outras duas.
func tap_mark(point: Vector2) -> bool:
	return mark_of("fountain").touched(point) and _tap_fountain(Vector2(0, -90))


func _tap_fountain(on_fountain: Vector2) -> bool:
	if not fountain.tap(on_fountain):
		return false
	close_up.touched()
	return true


## A fonte não abre lugar nenhum da sala: quem responde é o `tap_mark`.
func callout_at(point: Vector2) -> String:
	var action := super(point)
	return "" if action == "fountain" else action


## Ação do lugar cuja luz no chão foi tocada; "" = nenhum.
func lit_at(point: Vector2) -> String:
	for mark: PlaceMark in _marks:
		if mark.action != "fountain" and mark.lit(point):
			return mark.action
	return ""


# --- A cada quadro ---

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
	advance_marks(step)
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
	if mark_of("fountain").lit(point):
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
