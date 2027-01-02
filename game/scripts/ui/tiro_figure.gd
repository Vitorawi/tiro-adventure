class_name TiroFigure
extends Node2D
## O Tiro ilustrado dos truques (poses dos joguinhos, pelo `DogArt`; chapéus em `ui/trick/play`) com a fantasia presa na cabeça
## (ponto `hat` da pose) ou, a bandana, no pescoço (ponto `neck`).
## A origem do nó é o chão entre as patas; `unit` = pixels de tela por unidade (1 u = 1 px a 360 de largura).
## Usado pelo jogo (`TrickGameStage`) e pelos menus (`TrickGameUi`). Sem regra nenhuma: só desenha `pose` e `hat`.
## O cachorro nunca é esticado nem achatado: movimento é trocar de pose.

## Parado: todo clipe começa e termina neste desenho, por isso nada salta na emenda.
const REST := "wag_0"
## Os clipes quadro a quadro: quantos desenhos e quantos por segundo.
const CLIPS := {"wag": [14, 12.0], "look": [13, 16.0], "bliss": [14, 20.0], "sitdown": [13, 28.0], "give": [16, 24.0],
		"lie": [16, 24.0], "belly": [13, 17.0], "turn": [25, 34.0], "bark": [16, 26.0], "hop": [15, 24.0]}
## Truque -> clipe.
const TRICKS := {"sit": "sitdown", "lie_down": "lie", "paw": "give", "roll": "belly", "spin": "turn", "talk": "bark", "jump": "hop"}

static var _art: Dictionary = {}
static var _art_body := ""   # de qual corpo é a tabela
static var _textures: Dictionary = {}

var pose := REST
var hat := "none"
var unit := 1.0
var _body: Sprite2D
var _hat: Sprite2D


static func art() -> Dictionary:
	if _art.is_empty() or _art_body != DogArt.game_body():
		_art_body = DogArt.game_body()
		_textures.clear()
		_art = JSON.parse_string(FileAccess.get_file_as_string("res://data/trick_play_art.json"))
		DogArt.dress("trick", _art.images)
	return _art


static func info(id: String) -> Dictionary:
	return art().images.get(id, {})


## Os desenhos do clipe, na ordem. Sentar começa se levantando (o mesmo clipe de trás para a frente).
static func clip(id: String) -> Array[String]:
	var list: Array[String] = []
	var count := int(CLIPS[id][0])
	if id == "sitdown":
		for i in range(count - 1, 0, -3):
			list.append("sitdown_%d" % i)
	for i in count:
		list.append("%s_%d" % [id, i])
	return list


static func path_of(id: String) -> String:
	var file := str(info(id).get("file", id))
	return file if file.begins_with("res://") else str(art().dir) + file + ".png"


static func texture(id: String) -> Texture2D:
	if not _textures.has(id):
		var path := path_of(id)
		_textures[id] = load(path) if ResourceLoader.exists(path) else null
	return _textures[id]


## Solta as imagens guardadas (a tela chama ao fechar: são grandes).
static func release() -> void:
	_textures.clear()


func _init(start_pose := REST, start_hat := "none", start_unit := 1.0) -> void:
	pose = start_pose
	hat = start_hat
	unit = start_unit
	_body = _sprite("Body")
	_hat = _sprite("Hat")
	refresh()


func _sprite(node_name: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(sprite)
	return sprite


func set_pose(id: String) -> void:
	if id != pose:
		pose = id
		refresh()


func set_hat(id: String) -> void:
	if id != hat:
		hat = id
		refresh()


## Ponto (na coordenada do pai) de uma âncora do quadro atual: "mouth", "hat" (alto da cabeça).
func point(anchor: String) -> Vector2:
	var data := info(pose)
	var at: Variant = data.get(anchor, data.foot)
	var pixel := Vector2(float(at.x), float(at.y)) if at is Dictionary else Vector2(float(at[0]), float(at[1]))
	return transform * ((pixel - Vector2(float(data.foot[0]), float(data.foot[1]))) * _scale())


func _scale() -> float:
	return unit / float(art().px_per_unit) * float(info(pose).get("k", 1.0))


## Refaz quadro, chapéu e escala (chame depois de mexer em `unit`).
func refresh() -> void:
	var data := info(pose)
	if data.is_empty():
		return
	var foot := Vector2(float(data.foot[0]), float(data.foot[1]))
	_body.texture = texture(pose)
	_body.offset = -foot
	_body.scale = Vector2.ONE * _scale()
	var id := "hat_" + hat
	var piece := info(id)
	var spot: Dictionary = data.get("neck" if bool(piece.get("neck", false)) else "hat", {"hide": true})
	if bool(spot.get("back", false)):
		id += "_back"   # de costas: só o nó
		piece = info(id)
	_hat.visible = not piece.is_empty() and not bool(spot.get("hide", false))
	if not _hat.visible:
		return
	_hat.texture = texture(id)
	_hat.offset = -Vector2(float(piece.base[0]), float(piece.base[1]))
	_hat.position = (Vector2(float(spot.x), float(spot.y)) - foot) * _scale()
	_hat.rotation = deg_to_rad(float(spot.angle))
	_hat.scale = Vector2.ONE * float(piece.width_u) * unit / float(piece.size[0]) * float(spot.get("scale", 1.0))
	if spot.has("squash"):
		_hat.scale *= Vector2(float(spot.squash[0]), float(spot.squash[1]))
