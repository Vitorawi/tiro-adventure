class_name BuyInfo
extends RefCounted
## O que o balão de compra (`BuyBalloon`) mostra de cada construção ou ampliação: nome, frase curta, o que se ganha, o
## que custa, o que falta e para onde o "Ir" leva. Só consulta: quem cobra é o `GameState`.
## Frases em `data/buy.json`; preço, material e requisito continuam em `progression.json`.

const MAX_GAINS := 3


## {id, name, say, state: "ready" | "missing" | "locked" | "owned", reason, verb, cost, needs, gains}.
## `needs`: [{kind: "coins" | "item", id, icon, have, need, done}], moeda primeiro; `gains`: no formato da plaquinha do balão.
static func of(id: String) -> Dictionary:
	var data: Dictionary = Database.progression.upgrades.get(id, {})
	var cost := int(data.get("cost", 0))
	var needs: Array[Dictionary] = []
	if cost > 0:
		needs.append(_need("coins", "", QuestArt.icon("coin"), GameState.coins, cost))
	for item: String in data.get("materials", {}):
		needs.append(_need("item", item, QuestArt.item(item), GameState.inventory.count(item), int(data.materials[item])))
	var state := "ready"
	var reason := GameState.requirement_error(data.get("requirements", {}))
	if GameState.has_upgrade(id):
		state = "owned"
	elif reason != "":
		state = "locked"
	elif needs.any(func(need: Dictionary) -> bool: return not need.done):
		state = "missing"
	else:
		reason = GameState.upgrade_error(id)
		if reason != "":
			state = "locked"
	return {"id": id, "name": str(data.get("name", "")), "say": say(id), "state": state, "reason": reason,
		"verb": str(data.get("verb", "Construir" if data.has("materials") else "Comprar")), "cost": cost, "needs": needs, "gains": gains(id)}


static func _need(kind: String, id: String, icon: Texture2D, have: int, need: int) -> Dictionary:
	return {"kind": kind, "id": id, "icon": icon, "have": mini(have, need), "need": need, "done": have >= need}


## Frase curta; construção sem frase própria usa a descrição.
static func say(id: String) -> String:
	var own := str(Database.buy.get("upgrades", {}).get(id, {}).get("say", ""))
	return own if own != "" else str(Database.progression.upgrades.get(id, {}).get("description", ""))


## O que falta, em uma frase: "Faltam 34 moedas", "Falta 1 tábua".
static func missing_text(need: Dictionary) -> String:
	var left := int(need.need) - int(need.have)
	if need.kind == "coins":
		return "Falta 1 moeda" if left == 1 else "Faltam %d moedas" % left
	return ("Falta %s" if left == 1 else "Faltam %s") % QuestArt.counted(left, Database.item_name(str(need.id)))


## Para onde o "Ir" leva: a origem do que falta ou, trancado, o primeiro passo que abre.
static func way(id: String, need: Dictionary) -> Dictionary:
	var help := TaskHelp.describe("upgrade", id)
	if need.get("kind", "") == "coins":
		help = TaskHelp.describe("coins", "", int(need.need))
	elif need.get("kind", "") == "item":
		help = TaskHelp.describe("item", str(need.id), int(need.need))
	var target: Dictionary = help.get("next_target", help.get("target", {}))
	return target if not target.is_empty() and str(target.get("place", "")) != "buy:" + id else {"screen": "tasks"}


## A construção à vista no mapa a que uma ampliação pertence (a própria, se não for ampliação).
static func base_of(id: String) -> String:
	for depot: String in Database.progression.storage:
		var data: Dictionary = Database.progression.storage[depot]
		if id in data.get("levels", []):
			return str(data.building)
	for station: String in Database.stations:
		var data: Dictionary = Database.stations[station]
		if data.get("slot_upgrades", {}).has(id) or data.get("capacity_upgrades", {}).has(id):
			return str(data.get("upgrade", station))
	return "stall" if id in ["stall_2", "stall_3"] else id


## A plaquinha dourada: quanto espaço passa a caber, o que passa a sair dali ou o bônus.
static func gains(id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var own: Dictionary = Database.buy.get("upgrades", {}).get(id, {}).get("gain", {})
	for item: String in own.get("items", []):
		result.append(_gain(QuestArt.item(item), "", Database.item_name(item)))
	if own.has("icon"):
		result.append(_gain(QuestArt.icon(str(own.icon)), str(own.get("text", "")), ""))
	if not result.is_empty():
		return result
	var space := GameState.storage_upgrade_preview(id)
	if not space.is_empty():
		var icon := str(Database.progression.upgrades[id].get("icon", ""))
		return [_gain(QuestArt.icon(icon), "%d → %d" % [int(space.from), int(space.to)], "")]
	for station: String in Database.stations:
		var data: Dictionary = Database.stations[station]
		if data.get("slot_upgrades", {}).has(id):
			var slots := GameState.station_slots(station)
			return [_gain(QuestArt.icon(str(Database.progression.upgrades[id].icon)), "%d → %d" % [slots, slots + int(data.slot_upgrades[id])], "")]
		if data.get("capacity_upgrades", {}).has(id):
			var room := GameState.animal_capacity(station)
			return [_gain(QuestArt.icon(str(Database.progression.upgrades[id].icon)), "%d → %d" % [room, room + int(data.capacity_upgrades[id])], "")]
		if id == station or str(data.get("upgrade", "")) == id:
			return _made_at(station)
	return result


## Os primeiros produtos diferentes de uma estação.
static func _made_at(station: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen: Array[String] = []
	for recipe: String in Database.recipes:
		var data: Dictionary = Database.recipes[recipe]
		var output := Database.recipe_output(data)
		if str(data.get("station", "")) != station or data.get("hidden", false) or output in seen or output == "":
			continue
		seen.append(output)
		result.append(_gain(QuestArt.item(output), "", Database.item_name(output)))
		if result.size() == MAX_GAINS:
			break
	return result


static func _gain(icon: Texture2D, label: String, name: String) -> Dictionary:
	return {"kind": "gain", "icon": icon, "amount": 1, "name": name, "label": label}
