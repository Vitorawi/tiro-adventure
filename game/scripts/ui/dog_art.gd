class_name DogArt
extends RefCounted
## Onde mora cada desenho do cachorro. Só este script lê `data/dogs.json`; as telas perguntam aqui, nunca escrevem o caminho.
## Três estilos, por corpo (`puppy`, `young`, `adult`): "home" (principal, detalhado: tela do Tiro, avatar, fotos, crescer),
## "map" (pequeno, das salas e do mapa) e "game" (joguinhos). Cachorro novo = uma entrada em `dogs` com as mesmas chaves.
## Não depende de autoload.

const PATH := "res://data/dogs.json"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


## Ficha do cachorro que está no jogo.
static func dog() -> Dictionary:
	return data().dogs[str(data().active)]


static func body(id: String) -> Dictionary:
	return dog().bodies[id]


static func has_body(id: String) -> bool:
	return dog().bodies.has(id)


## Um campo do estilo principal: "sheets", "reference", "clips", "portrait", "front", "growth", "growth_pencil".
static func home(id: String, key: String) -> String:
	return str(body(id).home.get(key, ""))


## O desenho principal parado, de corpo inteiro.
static func still(id: String) -> Texture2D:
	var reference := home(id, "reference")
	return load(reference if reference != "" else home(id, "clips") + "idle_breathe/frame_00.png")


## Esta imagem é do cachorro ilustrado (sem o material de pelagem do pixel)?
static func is_illustrated(path: String) -> bool:
	for entry: Dictionary in dog().bodies.values():
		var sheets := str(entry.home.get("sheets", ""))
		if sheets != "" and path.begins_with(sheets):
			return true
	return false


## Dados dos desenhos das salas: "pet_data" (quadro a quadro) e "figure_data" (por peças).
static func map_path(key: String) -> String:
	return str(dog().map[key])


## Cachorrinho do mapa e do caminho do quintal: 0 a 2 parado, 3 em diante correndo.
static func mini(frame: int) -> String:
	return str(dog().map.mini) % posmod(frame, mini_frames())


static func mini_frames() -> int:
	return int(dog().map.mini_frames)


## Arquivos que a ficha cita e não existem (para o teste de conteúdo).
static func problems() -> Array[String]:
	var out: Array[String] = []
	for name: String in data().dogs:
		_check(data().dogs[name], name, out)
	return out


static func _check(value: Variant, where: String, out: Array[String]) -> void:
	if value is Dictionary:
		for key: Variant in value:
			_check(value[key], where + "." + str(key), out)
	elif value is String and (value as String).begins_with("res://"):
		var path := value as String
		if path.contains("%d"):
			path = path % 0
		var there := DirAccess.dir_exists_absolute(path) if path.ends_with("/") else (FileAccess.file_exists(path) or ResourceLoader.exists(path))
		if not there:
			out.append(where + ": falta " + path)
