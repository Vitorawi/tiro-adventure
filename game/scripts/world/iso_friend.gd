class_name IsoFriend
extends Node2D
## Amigo de visita nas salas ilustradas: as quatro poses do passeio (`ui/leash/friend_<id>_*`), com os pés na
## origem e as mesmas funções da `IsoFigure` que a sala usa. Os desenhos olham para a direita.

const ART := "res://assets/sprites/ui/leash/friend_%s_%s.png"
## Altura sentado, em unidades de sala.
const HEIGHTS := {"pipoca": 68.0, "bolota": 62.0, "fred": 76.0, "mel": 76.0, "nuvem": 90.0, "pacoca": 58.0}
const DEFAULT_HEIGHT := 68.0
const FRAME_UNITS := 13.0
const LIFT := 1.5
const ROCK := 1.5  # graus
const SIT_AFTER := 1.2
const BREATH := 0.012
const BREATH_SECONDS := 2.6

var floor_squash := IsoFigure.DEFAULT_SQUASH
var auto_advance := true

var friend_id := ""
var _textures: Dictionary = {}
var _units := DEFAULT_HEIGHT
var _time := 0.0
var _idle := SIT_AFTER
var _walking := false
var _travelled := 0.0
var _posed := ""  # pose pedida ("sit"/"sniff"); "" = andando ou parado
var _art := "sit"
var _sign := 1.0
var _want_sign := 1.0
var _swap := -1.0
var _reaction := ""
var _reaction_time := 0.0
var _raised := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	if auto_advance and is_visible_in_tree():
		advance(delta)


func setup(id: String, seed_value: int = 0) -> void:
	friend_id = id
	_textures.clear()
	for art: String in ["sit", "sniff", "walk_0", "walk_1"]:
		_textures[art] = load(ART % [id, art])
	# Cada amigo respira no seu tempo.
	_time = RandomNumberGenerator.new().randf_range(0.0, BREATH_SECONDS) if seed_value == 0 \
		else fposmod(seed_value * 0.37, BREATH_SECONDS)
	set_height(float(HEIGHTS.get(id, DEFAULT_HEIGHT)))


## Altura do desenho sentado; andar e farejar usam a mesma escala.
func set_height(units: float) -> void:
	_units = units
	queue_redraw()


func height() -> float:
	return _units


func walk(facing: StringName, _heading: Vector2, travelled: float, _ratio: float) -> void:
	_travelled = travelled
	_walking = true
	_posed = ""
	_idle = 0.0
	_face(facing)
	_art = "walk_%d" % (floori(travelled / FRAME_UNITS) % 2)
	queue_redraw()


func stand(facing: StringName) -> void:
	_face(facing)
	if _walking or _posed != "":
		_walking = false
		_posed = ""
		_idle = 0.0
		_art = "walk_0"
	queue_redraw()


## Só há sentado e farejando; qualquer outra pose vira sentado.
func pose(pose_name: String, facing: StringName) -> void:
	_face(facing)
	_walking = false
	_posed = "sniff" if pose_name == "sniff" else "sit"
	_art = _posed
	queue_redraw()


func current_pose() -> String:
	return _posed


func react(kind: String) -> void:
	_reaction = kind
	_reaction_time = 0.0


## Levanta o corpo: a sombra fica no chão (mesma função da `IsoFigure`).
func set_lift(units: float) -> void:
	_raised = units
	queue_redraw()


func head_top() -> Vector2:
	return Vector2(0.0, -UiKit.used_rect(_textures[_art]).size.y * _scale_now() - _lift() - _raised)


func advance(delta: float) -> void:
	if _textures.is_empty():
		return
	_time += delta
	if not _walking and _posed == "":
		_idle += delta
		if _idle >= SIT_AFTER:
			_art = "sit"
	if _swap >= 0.0:
		_swap += delta
		if _swap >= IsoFigure.FLIP_SECONDS * 0.5:
			_sign = _want_sign
		if _swap >= IsoFigure.FLIP_SECONDS:
			_swap = -1.0
	if _reaction != "":
		_reaction_time += delta
		if _reaction_time > _reaction_length():
			_reaction = ""
	queue_redraw()


func _face(facing: StringName) -> void:
	var side := -1.0 if String(facing).ends_with("w") else 1.0
	if side == _want_sign:
		return
	_want_sign = side
	if Motion.reduced:
		_sign = side
	else:
		_swap = 0.0


func _reaction_length() -> float:
	return 0.45 if _reaction == "hop" else 0.55


func _scale_now() -> float:
	return _units / UiKit.used_rect(_textures["sit"]).size.y


## Subidinha do passo e do pulo (unidades).
func _lift() -> float:
	if Motion.reduced:
		return 0.0
	var lift := 0.0
	if _walking:
		lift = sin(PI * fposmod(_travelled / FRAME_UNITS, 1.0)) * LIFT
	if _reaction == "hop":
		lift += sin(PI * _reaction_time / _reaction_length()) * _units * 0.18
	return lift


func _draw() -> void:
	if _textures.is_empty():
		return
	var lift := _lift()
	IsoFigure.draw_shadow(self, Vector2(_units * 0.66, _units * 0.66 * 0.30), _units, lift, _raised)
	var texture: Texture2D = _textures[_art]
	var used := UiKit.used_rect(texture)
	# Os dois quadros do passo dividem a mesma âncora, senão o corpo pula de lado a cada troca.
	if _art.begins_with("walk"):
		used = UiKit.used_rect(_textures["walk_0"]).merge(UiKit.used_rect(_textures["walk_1"]))
	var tall := 1.0
	var width := 1.0
	var angle := 0.0
	var x := 0.0
	if not Motion.reduced:
		if _art == "sit":
			tall = 1.0 + BREATH * sin(TAU * _time / BREATH_SECONDS)
		if _walking:
			angle = sin(PI * _travelled / FRAME_UNITS) * deg_to_rad(ROCK)
		if _reaction == "shake":
			x = sin(_reaction_time * TAU * 8.0) * _units * 0.025 * (1.0 - _reaction_time / _reaction_length())
		elif _reaction == "tilt":
			angle += sin(PI * _reaction_time / _reaction_length()) * deg_to_rad(9.0)
	if _swap >= 0.0:
		var half := IsoFigure.FLIP_SECONDS * 0.5
		width = lerpf(1.0, 0.25, _swap / half) if _swap < half else lerpf(0.25, 1.0, (_swap - half) / half)
	var scaled := _scale_now()
	draw_set_transform(Vector2(x, -lift - _raised), angle * _sign, Vector2(_sign * width * scaled, tall * scaled))
	draw_texture_rect_region(texture, Rect2(Vector2(-used.size.x / 2.0, -used.size.y), used.size), used)
