class_name DogPoses
extends RefCounted
## As poses do cachorro para uma cena de `data/dog_scenes.json`: guarda as imagens, desenha no chão certo e no tamanho
## certo, e troca tudo sozinho quando ele cresce. É o jeito padrão de pôr o cachorro dos joguinhos numa tela nova:
## `var _dog := DogPoses.new("run")` e, no `_draw`, `_dog.draw(self, "back_0", pé, zoom)`.

## Truque -> poses dele (os outros têm o próprio nome) e a última que ele segura, quando não é a 7.
const CLIPS := {"lie_down": "down"}
const LAST := {"lie_down": 5}

var scene := ""
var _body := ""
var _table: Dictionary = {}
var _textures: Dictionary = {}


func _init(scene_id: String) -> void:
	scene = scene_id


func table() -> Dictionary:
	if _body != DogArt.game_body():
		_body = DogArt.game_body()
		_table = {}
		_textures = {}
		DogArt.dress(scene, _table)
	return _table


## Pose `i` (0 a 7) de um truque: `sit`, `paw`, `lie_down`, `talk`, `roll`, `jump` ou `spin`.
static func trick(id: String, i: int) -> String:
	if id == "sit" and i < 2:
		return "jump_0"   # em pé, para dar para ver que ele sentou
	return "%s_%d" % [CLIPS.get(id, id), mini(i, trick_last(id))]


static func trick_last(id: String) -> int:
	return int(LAST.get(id, 7))


func names() -> Array:
	return table().keys()


func paths() -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in table().values():
		if not out.has(str(entry.file)):
			out.append(str(entry.file))
	return out


func file(pose: String) -> String:
	return str(table()[pose].file)


func texture(pose: String) -> Texture2D:
	var path := file(pose)
	if not _textures.has(path):
		_textures[path] = load(path)
	return _textures[path]


## Traz um desenho que ainda falta. Falso = estão todos.
func warm() -> bool:
	for pose: String in table():
		if not _textures.has(str(_table[pose].file)):
			texture(pose)
			return true
	return false


func release() -> void:
	_textures.clear()


## Retângulo da pose com o pé na origem.
func box(pose: String, zoom: float = 1.0) -> Rect2:
	var entry: Dictionary = table()[pose]
	var k := float(entry.k) * zoom
	return Rect2(Vector2(-float(entry.foot[0]), -float(entry.foot[1])) * k, Vector2(float(entry.size[0]), float(entry.size[1])) * k)


## Um ponto da pose (`mouth`, `head`...) medido a partir do pé.
func point(pose: String, key: String, zoom: float = 1.0) -> Vector2:
	var entry: Dictionary = table()[pose]
	var at: Array = entry.get(key, entry.foot)
	return Vector2(float(at[0]) - float(entry.foot[0]), float(at[1]) - float(entry.foot[1])) * float(entry.k) * zoom


## Desenha com o pé em `foot`, sempre no feitio do desenho: nunca esticado nem achatado (movimento é trocar de pose). Devolve a transformação, para prender coisas nele: `xf * point(pose, "mouth", zoom)`.
func draw(canvas: CanvasItem, pose: String, foot: Vector2, zoom: float = 1.0, flip: bool = false, tilt: float = 0.0, alpha: float = 1.0) -> Transform2D:
	var xf := Transform2D(tilt, Vector2(-1.0 if flip else 1.0, 1.0), 0.0, foot)
	canvas.draw_set_transform_matrix(xf)
	canvas.draw_texture_rect(texture(pose), box(pose, zoom), false, Color(1, 1, 1, alpha))
	canvas.draw_set_transform(Vector2.ZERO)
	return xf


## Põe a pose num TextureRect (STRETCH_SCALE) com o pé na origem do pai.
func put(rect: TextureRect, pose: String, zoom: float = 1.0) -> void:
	var at := box(pose, zoom)
	rect.texture = texture(pose)
	rect.size = at.size
	rect.position = at.position
