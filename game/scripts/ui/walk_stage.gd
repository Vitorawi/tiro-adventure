class_name WalkStage
extends Control
## Palco do menu de passeios: a Laís e o Tiro correm na coleira (com o amigo da dupla) com os desenhos da corrida do
## Passear junto, e o lugar escolhido passa em camadas (`Backdrop`). Caminho só do Tiro: ele corre na frente, sozinho.
## Caminho fechado: a cena fica a lápis e o Tiro espera farejando. O `Backdrop` também pinta os cartões da grade.

const DIR := "res://assets/sprites/ui/walks/"
const LEASH := "res://assets/sprites/ui/leash/"
const RUN := LEASH + "course/"
const SPEED := 92.0              # px por segundo que o chão passa no palco
const STRIDE := 62.0             # px de chão em uma passada completa (oito desenhos)
const FEET := 0.92               # altura das patas na cena (0 = topo)
const FEET_LAYERED := 0.865      # nos passeios com o chão da corrida
const LEASH_COLOR := Color("e0362c")
const LEASH_EDGE := Color("5a130f")
const PETALS := 7
const FALLING := {"flower_street": "flores/", "forest_trail": "mata/"}   # o que cai: pasta da corrida

static var _art := {}


## A cena de um passeio num `ColorRect`: monta as camadas e as faz andar. Serve ao palco e aos cartões.
class Backdrop:
	extends RefCounted
	const TALL := 440.0           # altura da cena nos desenhos; as camadas soltas estão na mesma medida
	const FAR := 0.05
	const MIDDLE := 0.3
	const SINGLE_FAR := 0.3       # cena de um desenho só: o que fica atrás do chão
	## Onde começa o chão nas cenas de um desenho só (0 = topo).
	const SPLIT := {"sunset_walk": 0.775, "park_lookout": 0.86, "village_fair": 0.705,
			"creek_walk": 0.71, "bird_clearing": 0.665, "hill_view": 0.705}
	const PARTS: Array[String] = ["layered", "split", "span", "roll", "pencil"]
	static var _shader: Shader

	var paint := ShaderMaterial.new()
	var layered := false
	var _area: Vector2
	var _wide := Vector3.ONE       # largura de cada camada, em px da caixa
	var _roll := Vector3.ZERO

	func _init(area: Vector2, corner: float) -> void:
		if _shader == null:
			_shader = load("res://assets/shaders/walk_scene.gdshader") as Shader
		_area = area
		paint.shader = _shader
		paint.set_shader_parameter("box", area)
		paint.set_shader_parameter("radius", corner)

	func show(id: String, piece: String) -> void:
		var mid := _picture("mid_" + id)
		var ground := _picture("floor_" + id)
		layered = mid != null and ground != null
		var zoom := _area.y / TALL
		_wide = Vector3(1200.0, 1200.0, 1200.0) * zoom
		if layered:
			_wide = Vector3(1200.0, mid.get_width(), ground.get_width()) * zoom
		_roll = Vector3.ZERO
		paint.set_shader_parameter("scene", _picture(piece + "_" + id))
		paint.set_shader_parameter("mid", mid)
		paint.set_shader_parameter("ground", ground)
		paint.set_shader_parameter("layered", 1.0 if layered else 0.0)
		paint.set_shader_parameter("split", float(SPLIT.get(id, 0.7)))
		paint.set_shader_parameter("span", Vector3(_area.x, _area.x, _area.x) / _wide)
		paint.set_shader_parameter("roll", _roll)

	## Guarda a cena de agora como a anterior (para a passagem macia).
	func keep_before() -> void:
		for pair: Array in [["scene", "before"], ["mid", "before_mid"], ["ground", "before_ground"]]:
			paint.set_shader_parameter(pair[1], paint.get_shader_parameter(pair[0]))
		for part in PARTS:
			paint.set_shader_parameter("before_" + part, paint.get_shader_parameter(part))

	## O chão andou `distance` px; o resto passa mais devagar quanto mais longe.
	func advance(distance: float) -> void:
		var parts := Vector3(FAR, MIDDLE, 1.0) if layered else Vector3(SINGLE_FAR, 0.0, 1.0)
		var moved := _roll + parts * distance / _wide
		_roll = Vector3(fposmod(moved.x, 1.0), fposmod(moved.y, 1.0), fposmod(moved.z, 1.0))
		paint.set_shader_parameter("roll", _roll)

	func _picture(file: String) -> Texture2D:
		var path := DIR + file + ".webp"
		return load(path) as Texture2D if ResourceLoader.exists(path) else null


var route := ""
var moving := true
var lais := true
var buddy := ""
var _back: Backdrop
var _fresh: Tween
var _ran := 0.0                   # px corridos: a passada segue o chão
var _clock := 0.0
var _actors: Control
var _pace := 1.0
var _hop := 0.0


static func art(path: String) -> Texture2D:
	if not _art.has(path):
		_art[path] = load(path) if ResourceLoader.exists(path) else null
	return _art[path]


static func release() -> void:
	_art.clear()


## Desenho da corrida do Tiro para `ran` px de chão.
static func dog_frame(ran: float, stride: float = STRIDE) -> Texture2D:
	return art(DogArt.walk_path(DogArt.walk_step("run", ran / stride)))


func _init() -> void:
	name = "WalkStage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(area: Rect2, corner: float) -> void:
	position = area.position
	size = area.size
	_back = Backdrop.new(size, corner)
	var rect := ColorRect.new()
	rect.name = "Scene"
	rect.size = size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = _back.paint
	add_child(rect)
	_actors = Control.new()
	_actors.name = "Walkers"
	_actors.size = size
	_actors.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_actors.draw.connect(_draw_actors)
	add_child(_actors)


## Troca o lugar (com uma passagem macia) e quem aparece correndo.
func show_route(id: String, open: bool, with_lais: bool, friend: String) -> void:
	moving = open
	lais = with_lais
	if friend != buddy:
		buddy = friend
		_hop = 1.0
	if id != route:
		var first := route == ""
		_back.keep_before()
		_back.show(id, "scene")
		route = id
		if is_instance_valid(_fresh):
			_fresh.kill()
		if first or Motion.reduced or not is_inside_tree():
			_back.paint.set_shader_parameter("fresh", 1.0)
		else:
			_hop = 1.0
			_back.paint.set_shader_parameter("fresh", 0.0)
			_fresh = create_tween()
			_fresh.tween_method(func(value: float) -> void: _back.paint.set_shader_parameter("fresh", value), 0.0, 1.0, 0.32)
	_back.paint.set_shader_parameter("pencil", 0.0 if open else 1.0)
	_actors.queue_redraw()


func _process(delta: float) -> void:
	if Motion.reduced:
		return
	var step := minf(delta, 0.05)
	_pace = move_toward(_pace, 1.0 if moving else 0.0, step * 4.0)
	_clock += step
	_hop = maxf(0.0, _hop - step * 2.6)
	_ran += step * SPEED * _pace
	_back.advance(step * SPEED * _pace)
	_actors.queue_redraw()


## `foot` = onde a pata encosta; `anchor` = esse ponto dentro do desenho (0 a 1).
func _figure(texture: Texture2D, foot: Vector2, tall: float, anchor: Vector2, lift: float = 0.0) -> Rect2:
	if texture == null:
		return Rect2(foot, Vector2.ZERO)
	var drawn := Vector2(tall * texture.get_width() / texture.get_height(), tall)
	_actors.draw_set_transform(foot, 0.0, Vector2(1.0, 0.24))
	_actors.draw_circle(Vector2.ZERO, tall * 0.4 * (1.0 - lift / 40.0), Color(0.16, 0.12, 0.05, 0.24))
	_actors.draw_set_transform(Vector2.ZERO)
	var rect := Rect2(foot - Vector2(0, lift) - drawn * anchor, drawn)
	_actors.draw_texture_rect(texture, rect, false)
	return rect


func _draw_actors() -> void:
	var foot_y := size.y * (FEET_LAYERED if _back.layered else FEET)
	var middle := size.x * 0.5 + (32.0 if lais and moving else 0.0)  # a Laís não passa por trás dos selos
	var up := sin(_hop * PI) * 13.0
	if not moving:
		_figure(art(DogArt.walk_path("tiro_sniff_%d" % (int(_clock / (0.12 if DogArt.walk_data().is_empty() else 0.6)) % 2))), Vector2(middle, foot_y), 50.0, Vector2(0.5, 0.98))
		return
	if FALLING.has(route):
		_draw_petals(FALLING[route])
	var beat := _ran / STRIDE
	var dog_anchor := Vector2(162.0 / 306.0, 229.0 / 248.0)  # pontos do pé, da mão e da coleira: data/leash_course_art.json
	if not lais:
		_figure(dog_frame(_ran), Vector2(middle, foot_y), 66.0, dog_anchor, up)
		return
	if buddy != "":
		_figure(art(RUN + "friend_%s_run_%d.png" % [buddy, int(beat * 4.0 + 1.3) % 4]), Vector2(middle - 98.0, foot_y), 50.0, Vector2(0.53, 0.98), up)
	var index := int(beat * 8.0) % 8
	var girl := _figure(art(RUN + "lais_run_%d.png" % index), Vector2(middle - 38.0, foot_y), 92.0, Vector2(0.5, 0.985))
	var dog := _figure(dog_frame(_ran), Vector2(middle + 38.0, foot_y), 62.0, dog_anchor, up)
	var hand := girl.position + girl.size * Vector2(0.852, 0.455)
	var collar := dog.position + dog.size * _collar_at()
	var line := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		line.append(hand.lerp(collar, t) + Vector2(0, sin(t * PI) * (8.0 + sin(beat * TAU) * 1.6)))
	_actors.draw_polyline(line, LEASH_EDGE, 3.4, true)
	_actors.draw_polyline(line, LEASH_COLOR, 2.0, true)


## Onde fica a argola da coleira no desenho de agora (0 a 1).
func _collar_at() -> Vector2:
	var info := DogArt.walk_info(DogArt.walk_step("run", _ran / STRIDE))
	if info.is_empty():
		return Vector2(0.72, 0.588)
	return Vector2(float(info.collar[0]) / float(info.size[0]), float(info.collar[1]) / float(info.size[1]))


## Pétalas da Rua das Flores e folhas da Trilha: caem de lado, como na corrida, e somem antes da beira.
func _draw_petals(folder: String) -> void:
	for i in PETALS:
		var life := fposmod(_clock * (0.16 + 0.02 * (i % 3)) + i * 0.37, 1.0)
		var at := Vector2(fposmod(i * 97.0 - life * 190.0, size.x), 8.0 + life * (size.y - 26.0))
		var edge := minf(minf(at.x, size.x - at.x) / 24.0, minf(life, 1.0 - life) * 8.0)
		var petal := art(RUN + folder + "petal_%d.png" % (i % 5))
		if petal == null or edge <= 0.0:
			continue
		_actors.draw_set_transform(at, _clock * 1.4 + i, Vector2.ONE * 0.3)
		_actors.draw_texture(petal, -petal.get_size() / 2.0, Color(1, 1, 1, clampf(edge, 0.0, 1.0)))
	_actors.draw_set_transform(Vector2.ZERO)
