class_name QuestArt
extends RefCounted
## Desenhos e nomes dos pedidos (tela de Missões, faixa e caixinha). A tabela é `data/quest_art.json`
## (`Database.quest_art`): `icons` troca o ícone pequeno de hoje por um desenho grande, `goals` dá o desenho de um
## objetivo por "tipo:chave" (vale o começo mais comprido).

const DIR := "res://assets/sprites/ui/"
## O Tiro não está no npcs.json.
const TIRO_LOOK := {"tag": "Hoje", "tint": ["#fff3cd", "#ffd57c"], "level": "#ffc23d", "dx": 0.0}
const DEFAULT_TINT := ["#fff3cd", "#ffd57c"]
const DEFAULT_LEVEL := "#ffc23d"
const GENERIC := "xp"  # ícone de reserva do jogo

static var _cache: Dictionary = {}  # arquivo -> Texture2D


static func goal(data: Dictionary) -> Texture2D:
	return _goal(data)[0]


## Nenhum desenho próprio: caiu no ícone genérico do jogo (o teste não deixa nos primeiros capítulos).
static func is_generic(data: Dictionary) -> bool:
	return bool(_goal(data)[1])


static func _goal(data: Dictionary) -> Array:
	if str(data.get("art", "")) != "":   # o próprio objetivo diz o desenho dele
		return [_named(str(data.art)), false]
	if data.has("req"):  # pedido do crescer posto no lugar de "Virar Dentinhos" (`QuestBoard`)
		return [GrowthUi.step_art(data.req), false]
	var type := str(data.get("type", "stat"))
	var key := str(data.get("key", ""))
	var full := type if key == "" else type + ":" + key
	var table: Dictionary = Database.quest_art.get("goals", {})
	var found := str(table.get(full, ""))
	if found == "":
		var longest := ""
		for name: String in table:
			if full.begins_with(name) and name.length() > longest.length():
				longest = name
		if longest != "":
			found = str(table[longest])
	if found != "":
		return [_named(found), false]
	if Database.items.has(key) or Database.collections.has(key):
		return [item(key), false]
	var small := ProgressionUi.goal_icon(data)
	var file := _file(small)
	return [_swap(small, file), file == GENERIC]


static func item(id: String) -> Texture2D:
	var texture := Database.item_icon(id)
	return _swap(texture, _file(texture))


static func icon(file: String) -> Texture2D:
	if file == "@tiro":
		return HomeUi.head_texture()
	var swapped := str(Database.quest_art.get("icons", {}).get(file, ""))
	if swapped != "":
		return _named(swapped)
	return _load(UiKit.ICON_DIR + file + ".png")


static func person(npc: String) -> Texture2D:
	var art := _load(DIR + "missions/person_%s.png" % npc)
	return art if art != null else ProgressionUi.npc_portrait(npc)


static func face(npc: String) -> Texture2D:
	if npc == "tiro":
		return tiro_bust()
	var art := _load(DIR + "missions/face_%s.png" % npc)
	return art if art != null else ProgressionUi.npc_portrait(npc)


## O Tiro de frente até o peito, na fase de agora: o alto da pose sentada, com a mesma folga em toda fase.
static func tiro_bust() -> Texture2D:
	var path := DogArt.front()
	var key := "bust:" + path
	if not _cache.has(key):
		var whole := _load(path)
		var image := whole.get_image()
		if image.is_compressed():
			image.decompress()
		var used := image.get_used_rect()
		var pad := used.size.x * 0.027
		var wide := used.size.x + pad * 2.0
		var bust := AtlasTexture.new()
		bust.atlas = whole
		bust.region = Rect2(used.position.x - pad, used.position.y - pad, wide, wide * 1.027).intersection(Rect2(Vector2.ZERO, whole.get_size()))
		_cache[key] = bust
	return _cache[key]


static func look(npc: String) -> Dictionary:
	var data: Dictionary = TIRO_LOOK if npc == "tiro" else Database.npcs.get(npc, {}).get("strip", {})
	return {"tag": str(data.get("tag", "")), "tint": data.get("tint", DEFAULT_TINT),
		"level": Color(str(data.get("level", DEFAULT_LEVEL))), "dx": float(data.get("dx", 0.0))}


## Ordem: ossinho, moeda, itens na ordem do JSON, coleção, vara. Tipos demais: os itens viram uma sacola.
static func prizes(rewards: Dictionary, bones: int = 0, limit: int = 4) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if bones > 0:
		result.append(_prize("bone", _named("missions/road_bone"), bones, "%d passo%s" % [bones, "s" if bones > 1 else ""]))
	var coins := int(rewards.get("coins", 0))
	if coins > 0:
		result.append(_prize("coin", icon("coin"), coins, "%d moeda%s" % [coins, "s" if coins > 1 else ""]))
	var things: Array[Dictionary] = []
	var items: Dictionary = rewards.get("items", {})
	for id: String in items:
		var amount := int(items[id])
		things.append(_prize("item", item(id), amount, counted(amount, Database.item_name(id))))
	for id: Variant in rewards.get("collections", []):
		things.append(_prize("collection", icon("item_accessory_set"), 1, counted(1, Database.item_name(str(id)))))
	for id: Variant in rewards.get("rods", []):
		things.append(_prize("rod", item(str(id)), 1, counted(1, Database.item_name(str(id)))))
	if result.size() + things.size() > limit and things.size() > 1:
		var sum := 0
		for entry: Dictionary in things:
			sum += int(entry.amount)
		things = [_prize("bag", icon("tab_bag"), sum, "%d coisas para a Mochila" % sum)]
	result.append_array(things)
	return result


## A caixinha do capítulo não conta o que tem dentro: aparece só ela.
static func box_prize() -> Array[Dictionary]:
	return [_prize("box", _named("missions/gift"), 1, "Uma surpresa!")]


static func prize_words(entries: Array) -> String:
	var names: PackedStringArray = []
	for entry: Dictionary in entries:
		names.append(str(entry.name))
	if names.size() < 2:
		return "" if names.is_empty() else names[0]
	return ", ".join(names.slice(0, names.size() - 1)) + " e " + names[names.size() - 1]


static func _prize(kind: String, art: Texture2D, amount: int, name: String) -> Dictionary:
	return {"kind": kind, "icon": art, "amount": amount, "name": name}


## "2 picolés de banana": o plural vai na primeira palavra.
static func counted(amount: int, name: String) -> String:
	var words := name.to_lower().split(" ")
	if amount > 1:
		var word := words[0]
		if word.ends_with("ão"):
			word = word.trim_suffix("ão") + "ões"
		elif word.ends_with("r") or word.ends_with("z"):
			word += "es"
		elif word.ends_with("l"):
			word = word.trim_suffix("l") + "is"
		elif not word.ends_with("s"):
			word += "s"
		words[0] = word
	return "%d %s" % [amount, " ".join(words)]


static func _file(texture: Texture2D) -> String:
	return "" if texture == null else texture.resource_path.get_file().get_basename()


static func _swap(texture: Texture2D, file: String) -> Texture2D:
	var swapped := str(Database.quest_art.get("icons", {}).get(file, "")) if file != "" else ""
	return texture if swapped == "" else _named(swapped)


## Caminho da tabela ("missions/bath"); "@tiro" é o rosto de agora e "@trick:sit", ele fazendo o truque (não entram na guarda).
static func _named(path: String) -> Texture2D:
	if path.begins_with("@trick:"):
		return DogArt.trick_icon(path.trim_prefix("@trick:"))
	return HomeUi.head_texture() if path == "@tiro" else _load(DIR + path + ".png")


static func _load(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _cache[path]
