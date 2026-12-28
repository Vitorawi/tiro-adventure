class_name RoomLife
extends Node2D
## O que há de vivo numa sala ("life" no JSON dela): vento, plantas, água, bichinhos. A Praça (`ParkLife`) e o Sítio
## (`FarmLife`) montam cada um o seu; aqui fica o que é igual nos dois. É filha do mundo da sala, então as peças em pé
## entram na mesma ordem de quem está na frente.

const MARKS_EVERY := 0.25  # de quanto em quanto tempo se confere quem já pode ser tocado, em segundos

const MARK_SLIDE := 70.0  # o quanto uma plaquinha desce pelo telhado para não ficar embaixo da faixa
## Botões nos cantos (mundo, rostos, regador, cesto, centralizar): ali o nome precisa de mais folga dos lados.
const MARK_SIDE := 6.0
const MARK_LEFT_BUTTONS := 84.0
const MARK_RIGHT_BUTTONS := 72.0
const MARK_TOP_BUTTONS := 130.0
const MARK_BOTTOM_BUTTONS := 240.0
const MARK_BOTTOM := 120.0  # a barra de abas

static var _noise: Texture2D

var atlas: Texture2D
var atlas_size := Vector2.ONE
var wind := ParkWind.new()
## Bolinha macia e anel, usados pela água, pela luz e pelas sombrinhas.
var dot := _round_texture([0.0, 0.45, 1.0], [1.0, 0.85, 0.0])
var ring := _round_texture([0.0, 0.62, 0.8, 1.0], [0.0, 0.0, 1.0, 0.0])

var _regions: Dictionary = {}
var _room: RoomView
var _marks: Array[PlaceMark] = []
var _marks_left := 0.0


## Vida de uma sala pelo nome que está no JSON dela ("park_life", "farm_life").
static func make(id: String) -> RoomLife:
	return FarmLife.new() if id == "farm_life" else ParkLife.new()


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


## Monta tudo. `ground` é a camada do chão, abaixo de todo mundo.
func setup(_room_view: RoomView, _ground: Node2D, _data: Dictionary) -> void:
	pass


## Toque que não bateu em nada da sala.
func tap(_point: Vector2) -> bool:
	return false


## Plaquinha que a própria vida da sala atende, sem abrir lugar nenhum.
func tap_mark(_point: Vector2) -> bool:
	return false


## Ação do lugar cuja luz no chão foi tocada; "" = nenhum.
func lit_at(_point: Vector2) -> String:
	return ""


# --- Plaquinhas dos lugares que dá para tocar ---

## Uma plaquinha: `{action, art, text, tip: [x, y], light: [x, y, largura]}`, em pontos da sala. A luz vai no `ground`.
func add_mark(data: Dictionary, ground: Node2D) -> PlaceMark:
	var mark := PlaceMark.new()
	mark.name = "Mark_" + str(data.action).get_slice(":", 1)
	mark.setup(data.art, data.text, data.action, Vector2(data.tip[0], data.tip[1]), _marks.size() * 1.2)
	mark.glow = Sprite2D.new()
	mark.glow.texture = dot
	mark.glow.material = wind_material("park_glow")
	mark.glow.position = Vector2(data.light[0], data.light[1])
	mark.glow.scale = Vector2(1.0, 0.577) * float(data.light[2]) / dot.get_width()
	mark.glow.visible = false
	ground.add_child(mark.glow)
	add_child(mark)
	_marks.append(mark)
	return mark


## A plaquinha só fica enquanto o lugar já serve para alguma coisa e ninguém mais fala ali.
func refresh_marks() -> void:
	for mark: PlaceMark in _marks:
		mark.wanted = mark_wanted(mark.action)
		mark.fresh = mark.wanted and _room.is_new_place(mark.action)


func mark_wanted(action: String) -> bool:
	return _room.place_ready(action)


## Um passo de todas. O nome abre quando o lugar está inteiro na vista e o mapa não está afastado.
func advance_marks(step: float) -> void:
	_marks_left -= step
	if _marks_left <= 0.0:
		_marks_left = MARKS_EVERY
		refresh_marks()
	var place := get_global_transform()
	var zoom := place.get_scale().x
	var near := zoom / _room.home_zoom()
	var unit := lerpf(0.54, clampf(near, 0.76, 1.12), smoothstep(0.2, 0.55, near)) / zoom  # com o mapa inteiro à vista elas ficam pequenas
	var top := RoomView.head_room + (PlaceMark.HEIGHT + PlaceMark.LIFT + 5.0) * unit * zoom
	for mark: PlaceMark in _marks:
		var spot := place * mark.home - _room.global_position
		mark.slide = clampf(top - spot.y, 0.0, MARK_SLIDE) / zoom
		spot.y += mark.slide * zoom
		mark.advance(step, wind.time, unit, near > 0.82 and _name_fits(spot, mark.half_open() * unit * zoom, top))


## O nome cabe inteiro na vista, sem encostar nos botões dos cantos. `spot` = bico, em pontos da tela da sala.
func _name_fits(spot: Vector2, half: float, top: float) -> bool:
	if spot.y < top - 1.0 or spot.y > _room.size.y - MARK_BOTTOM:
		return false
	var by_buttons := spot.y < top + MARK_TOP_BUTTONS or spot.y > _room.size.y - MARK_BOTTOM_BUTTONS
	var left := MARK_LEFT_BUTTONS if by_buttons else MARK_SIDE
	var right := MARK_RIGHT_BUTTONS if by_buttons else MARK_SIDE
	return spot.x - half > left and spot.x + half < _room.size.x - right


func mark_of(action: String) -> PlaceMark:
	for mark: PlaceMark in _marks:
		if mark.action == action:
			return mark
	return null


## Ação da plaquinha tocada; "" = nenhuma.
func callout_at(point: Vector2) -> String:
	var mark := mark_at(point)
	if mark == null:
		return ""
	mark.poke()
	return mark.action


func mark_at(point: Vector2) -> PlaceMark:
	for mark: PlaceMark in _marks:
		if mark.touched(point):
			return mark
	return null


func open_gate() -> void:
	pass


## O pedaço da sala que está na tela.
func view() -> Rect2:
	var to_screen := get_global_transform()
	return Rect2(-to_screen.origin / to_screen.get_scale(), _room.size / to_screen.get_scale())
