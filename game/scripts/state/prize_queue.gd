class_name PrizeQueue
extends RefCounted
## Prêmios que já são do jogador e esperam o toque (a faixa dourada "Completou!"). Só dados: quem põe e quem paga é o GameState.
## Cada um: {id, kind, npc, title, quest, bone, main, chapter, rewards}
##   id      identidade estável e chave do recibo em `economy.granted` ("quest:week_eggs", "today:w:20812", "chapter:4")
##   kind    "quest" | "today" | "recipe" | "weekly" | "challenge" | "badge" | "daily" | "chapter"
##   npc     quem entrega ("lais", "bloblo", ..., "tiro")
##   title   frase própria quando não é "Completou!" (medalhas: "Três sabores!"; "today" parcial: "Prêmio de ontem!"); senão ""
##   quest   id da missão ("" se não vem de missão)
##   bone    este prêmio leva um ossinho para a trilha (fecha um passo da história)
##   main    id do passo principal fechado; chapter = capítulo dele (0 se não é da história)
##   rewards congelado na hora em que completou (mudar o JSON depois não muda o que já foi ganho)

var list: Array[Dictionary] = []


func reset() -> void:
	list.clear()


func has(id: String) -> bool:
	return _index(id) >= 0


## Cópia do prêmio ({} se não está esperando).
func find(id: String) -> Dictionary:
	var index := _index(id)
	return {} if index < 0 else list[index].duplicate(true)


## false se o id já está na lista (ou a entrada veio sem id).
func add(entry: Dictionary) -> bool:
	var id := str(entry.get("id", ""))
	if id == "" or has(id):
		return false
	list.append(entry.duplicate(true))
	return true


func remove(id: String) -> Dictionary:
	var index := _index(id)
	if index < 0:
		return {}
	var entry := list[index]
	list.remove_at(index)
	return entry


## Ids na ordem em que ficaram prontos; `boxes` inclui as caixinhas de capítulo.
func ids(boxes: bool = false) -> Array[String]:
	var result: Array[String] = []
	for entry: Dictionary in list:
		if boxes or str(entry.get("kind", "")) != "chapter":
			result.append(str(entry.id))
	return result


func to_array() -> Array:
	return list.duplicate(true)


func from_array(data: Variant) -> void:
	list.clear()
	if not data is Array:
		return
	for raw: Variant in data as Array:
		if not raw is Dictionary or str((raw as Dictionary).get("id", "")) == "" or not (raw as Dictionary).get("rewards") is Dictionary:
			continue
		var entry: Dictionary = (raw as Dictionary).duplicate(true)
		entry["chapter"] = int(entry.get("chapter", 0))  # o JSON devolve números como float
		add(entry)


## Soma de todos: {"coins", "items", "collections", "skill_xp", "bones"}.
static func total(entries: Array) -> Dictionary:
	var coins := 0
	var bones := 0
	var items := {}
	var collections: Array = []
	var skill_xp := {}
	for entry: Dictionary in entries:
		var rewards: Dictionary = entry.get("rewards", {})
		coins += int(rewards.get("coins", 0))
		for id: String in rewards.get("items", {}):
			items[id] = int(items.get(id, 0)) + int(rewards["items"][id])
		for id: String in rewards.get("collections", []):
			if id not in collections:
				collections.append(id)
		for id: String in rewards.get("skill_xp", {}):
			skill_xp[id] = int(skill_xp.get(id, 0)) + int(rewards["skill_xp"][id])
		if bool(entry.get("bone", false)):
			bones += 1
	return {"coins": coins, "items": items, "collections": collections, "skill_xp": skill_xp, "bones": bones}


func _index(id: String) -> int:
	for index in list.size():
		if str(list[index].get("id", "")) == id:
			return index
	return -1
