class_name WalkDiaryBook
extends NotebookBook
## O livro do Diário de passeios: o mesmo do Caderno do Tiro (virar a folha, abrir a capa), com as folhas dos passeios.
## Também guarda o que já foi visto aqui: achado novo ganha cor na frente da pessoa e deixa a flor no cartão até lá.

const LEGEND := "legend"
const OPENED := "diary:open"


func _init() -> void:
	super()
	name = "DiaryBook"
	titles = ["Diário", "de passeios"]


func _new_page(view: Dictionary) -> NotebookPage:
	return WalkDiaryPage.new(view, tall)


## A folha deste passeio (ou a do lendário) como ela está agora.
static func view_of(id: String) -> Dictionary:
	if id == LEGEND:
		var data: Dictionary = Database.walks.legendary
		var closed := GameState.requirement_error(data.get("requirements", {}))
		var owned: Array = (data.get("collections", []) as Array).filter(func(piece: String) -> bool: return GameState.progress.collection.has(piece))
		return {"t": "legend", "id": id, "reason": closed, "fresh": fresh_finds(id),
			"seal": "%s|%s|%s|%d" % [closed, owned, GameState.walk_state.pity.get("legendary", 0), GameState.progress.stat("walk")]}
	var reason := WalkBox.lock_reason(id)
	return {"t": "walk", "id": id, "reason": reason, "fresh": fresh_finds(id),
		"seal": "%s|%s|%d|%s" % [reason, WalkDiaryPage.count(id), GameState.progress.stat("walk:" + id), GameState.walk_state.pity.get(id, 0)]}


static func _owned(id: String) -> Array[String]:
	var result: Array[String] = []
	if id == LEGEND:
		for piece: String in Database.walks.legendary.get("collections", []):
			if GameState.progress.collection.has(piece):
				result.append(piece)
		return result
	for entry in WalkDiaryPage.finds(id):
		if entry.have:
			result.append(str(entry.id))
	return result


## Achados que a pessoa ainda não viu coloridos no diário.
static func fresh_finds(id: String) -> Array[String]:
	return _owned(id).filter(func(item: String) -> bool: return not GameState.progress.seen.has("diary:" + item))


## Há achado novo para ver? Quem nunca abriu o diário não recebe flores do que já tinha.
static func any_new() -> bool:
	return GameState.progress.seen.has(OPENED) and WalkBox.routes().any(func(id: String) -> bool: return not fresh_finds(id).is_empty())


static func mark_finds(ids: Array[String]) -> void:
	var keys: Array[String] = []
	for id in ids:
		for item in fresh_finds(id):
			keys.append("diary:" + item)
	if not GameState.progress.seen.has(OPENED):
		keys.append(OPENED)
	if not keys.is_empty():
		GameState.mark_seen(keys)
