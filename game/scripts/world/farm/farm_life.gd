class_name FarmLife
extends RoomLife
## O Sítio vivo: monta o que `data/farm_life.json` descreve (gerado por tools/build_farm.py) e dá o compasso de tudo:
## vento, capim, rio, plantas, bichinhos. É filha do mundo da sala, então as peças em pé entram na mesma ordem de quem
## está na frente. Parada e escondida ela não gasta nada; o que está fora da tela também não.

const ART := "res://assets/sprites/areas/farm/sitio/"
const BRUSH_EVERY := 0.14  # de quanto em quanto tempo quem anda mexe no capim, em segundos
const BRUSH := 30.0
const SHARP := 2.8  # pontos do atlas por unidade da sala

var valley := FarmValley.new()
var land := FarmLand.new()
var critters := FarmCritters.new()
var plants: ShaderMaterial
## Desenho -> pé, em unidades da sala, contado do canto de cima; e, nos que têm rabo solto, onde ele prende.
var poses: Dictionary = {}
var tails: Dictionary = {}
## Onde o Tiro está, na planta; longe de tudo quando ele não está no Sítio.
var dog_spot := Vector2(1e6, 1e6)

var _pieces: Array[ParkPiece] = []
var _owned: Dictionary = {}  # id do objeto da sala -> nós que só existem com ele
var _shown: Dictionary = {}
var _stale := false
var _next_brush := 0.0


## Lugar da planta (x e z no chão, y para cima) em coordenadas da sala.
static func to_room(spot: Vector3) -> Vector2:
	return Vector2(((spot.x - spot.z) * 0.7071 + 1900.0) * 0.5, (1750.0 + (spot.x + spot.z) * 0.40825 - spot.y * 0.8165) * 0.5)


## O contrário: um ponto do chão da sala na planta (x, z).
static func to_plan(point: Vector2) -> Vector2:
	var across := (point.x * 2.0 - 1900.0) * 1.41421
	var down := (point.y * 2.0 - 1750.0) / 0.40825
	return Vector2(down + across, down - across) * 0.5


## Um desenho com pé, no tamanho dele. Os desenhos olham para a esquerda (`side` 1); `turn` gira contra o relógio.
func draw_pose(canvas: CanvasItem, art: String, at: Vector2, side: float, stretch: Vector2, turn: float, color := Color.WHITE) -> void:
	var foot: Array = poses[art]
	var source := region(art)
	canvas.draw_set_transform(at, -turn, Vector2(side * stretch.x, stretch.y))
	canvas.draw_texture_rect_region(atlas, Rect2(-Vector2(foot[0], foot[1]), source.size / SHARP), source, color)


func setup(room: RoomView, ground: Node2D, data: Dictionary) -> void:
	_room = room
	name = "FarmLife"
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	atlas = load(data.atlas)
	atlas_size = Vector2(data.atlas_size[0], data.atlas_size[1])
	for id: String in data.parts:
		var box: Array = data.parts[id]
		_regions[id] = Rect2(box[0], box[1], box[2], box[3])
	poses = data.poses
	tails = data.tails
	plants = wind_material("park_plant")
	valley.setup(self, data.valley)
	ground.add_child(valley)
	land.setup(self, data)
	ground.add_child(land)
	land.add_field(valley.make_field(data.valley.field))
	for one: Array in data.pieces:
		_add_piece(one)
	critters.setup(self, data)
	add_child(critters)
	land.front.z_index = 3
	add_child(land.front)
	valley.front.z_index = 4
	add_child(valley.front)
	Events.state_changed.connect(func() -> void: _stale = true)
	_refresh_owned()
	_stale = true  # o que cada um tem só fica certo depois que a sala termina de montar
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _on_visibility_changed() -> void:
	set_process(is_visible_in_tree())


## `one` = [desenho, x, y, esquerda, topo, largura, altura, espelhado, vento, giro, dono].
func _add_piece(one: Array) -> void:
	var piece := ParkPiece.new()
	var tall := float(one[6])
	piece.position = Vector2(one[1], one[2])
	piece.material = plants
	piece.setup(atlas, region(one[0]), Rect2(one[3], one[4], one[5], tall), 1.0, minf(tall * 0.055 * float(one[8]), 9.0), false, int(one[7]) != 0)
	piece.rotation = float(one[9])
	add_owned(str(one[10]), piece)
	add_child(piece)
	_pieces.append(piece)


# --- O que cada um tem ---

## O nó só aparece junto com o objeto da sala `id` ("" = sempre).
func add_owned(id: String, node: CanvasItem) -> void:
	if id == "":
		return
	if not _owned.has(id):
		_owned[id] = []
	_owned[id].append(node)


func owns(id: String) -> bool:
	return id == "" or bool(_shown.get(id, false))


func _refresh_owned() -> void:
	var changed := false
	for id: String in _owned:
		var now := _room.has_object(id)
		if now != _shown.get(id, null):
			_shown[id] = now
			changed = true
			for node: CanvasItem in _owned[id]:
				node.visible = now
	if changed:
		land.refresh_shades()
	critters.herd.refresh()


# --- O compasso ---

func _process(delta: float) -> void:
	var perf := PerfRecorder.begin()
	if _stale:
		_stale = false
		_refresh_owned()
	var step := minf(delta, 0.05)
	var seen := view()
	wind.from_x = seen.position.x * 2.0 - 1200.0
	wind.advance(step)
	var place := get_global_transform()
	wind.paint(Vector3(place.origin.x, place.origin.y, place.get_scale().x))
	valley.advance(seen)
	land.tick(step)
	var dog := _room.dog_node()
	dog_spot = to_plan(dog.position) if dog != null else Vector2(1e6, 1e6)
	critters.advance(step, seen)
	advance_marks(step)
	if dog != null and dog.mover.active():
		_next_brush -= step
		if _next_brush <= 0.0:
			_next_brush = BRUSH_EVERY
			_brush(dog.position)
	PerfRecorder.end("farm_life.process", perf)


## Alguém passou: o capim abre em volta das patas e as plantas perto balançam.
func _brush(at: Vector2) -> void:
	land.poke(at, 0.55)
	for piece: ParkPiece in _pieces:
		if piece.tilt > 0.5 and not piece.is_shaking() and ((piece.position - at) * Vector2(1.0, 1.7)).length() < BRUSH:
			piece.shake(0.6)


# --- O dedo ---

## Toque que não bateu em nada da sala: tudo responde. Quem se mexe reage, planta balança, água faz anel, capim abre.
func tap(point: Vector2) -> bool:
	if critters.tap(point):
		return true
	var hit: ParkPiece
	for piece: ParkPiece in _pieces:
		if piece.tilt > 0.5 and piece.visible and piece.touched(point) and (hit == null or piece.position.y > hit.position.y):
			hit = piece
	if hit != null:
		hit.shake(1.0)
		Haptics.tap()
		return true
	if land.is_water(point):
		land.ripple(point, 1.0)
		Haptics.tap()
		return true
	land.poke(point, 1.5)
	return false
